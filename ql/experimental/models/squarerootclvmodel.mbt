// Ported from QuantLib v1.44 ql/experimental/models/squarerootclvmodel.hpp.
// Ported from QuantLib v1.44 ql/experimental/models/squarerootclvmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
/// Collocates a generalized Black-Scholes distribution on a square-root kernel.
pub struct SquareRootCLVModel {
  priv lazy_state : @observe.LazyObjectBase
  priv p_max : Double
  priv p_min : Double
  priv bs_process : @equity.GeneralizedBlackScholesProcess
  priv sqrt_process : @process_core.SquareRootProcess
  priv maturity_dates : Array[@time.Date]
  priv lagrange_order : Int32
  priv density : @fdm_models.GBSMRNDCalculator
  priv mut mapping : ((Double, Double) -> Double raise)?
}

///|
pub fn SquareRootCLVModel::new(
  bs_process : @equity.GeneralizedBlackScholesProcess,
  sqrt_process : @process_core.SquareRootProcess,
  maturity_dates : ArrayView[@time.Date],
  lagrange_order : Int32,
  p_max~ : Double = @base.null(),
  p_min~ : Double = @base.null(),
) -> Self {
  {
    lazy_state: @observe.LazyObjectBase::new(),
    p_max,
    p_min,
    bs_process,
    sqrt_process,
    maturity_dates: maturity_dates.to_owned(),
    lagrange_order,
    density: @fdm_models.GBSMRNDCalculator::new(bs_process),
    mapping: None,
  }
}

///|
/// Returns the cumulative probability of the underlying at the given strike.
pub fn SquareRootCLVModel::cdf(
  self : Self,
  date : @time.Date,
  strike : Double,
) -> Double raise {
  self.density.cdf(
    strike,
    @processes.StochasticProcess1D::time(self.bs_process, date),
  )
}

///|
/// Returns the underlying's quantile at the given probability.
pub fn SquareRootCLVModel::invCDF(
  self : Self,
  date : @time.Date,
  q : Double,
) -> Double raise {
  self.density.invcdf(
    q,
    @processes.StochasticProcess1D::time(self.bs_process, date),
  )
}

///|
fn SquareRootCLVModel::noncentral_chi_square_params(
  self : Self,
  date : @time.Date,
) -> (Double, Double) raise @base.QlError {
  let t = @processes.StochasticProcess1D::time(self.bs_process, date)
  let kappa = self.sqrt_process.a()
  let theta = self.sqrt_process.b()
  let sigma = self.sqrt_process.sigma()
  let decay = @math.exp(-kappa * t)
  let df = 4.0 * theta * kappa / (sigma * sigma)
  let noncentrality = 4.0 *
    kappa *
    decay /
    (sigma * sigma * (1.0 - decay)) *
    @processes.StochasticProcess1D::x0(self.sqrt_process)
  // Reject invalid parameters before the quadrature calls the non-raising weight slot.
  @base.ql_require(
    df > 0.0 && df.is_finite(),
    "degrees of freedom must be positive and finite",
  )
  @base.ql_require(
    noncentrality >= 0.0 && noncentrality.is_finite(),
    "noncentrality must be nonnegative and finite",
  )
  (df, noncentrality)
}

///|
/// Returns the square-root kernel's noncentral chi-square nodes in ascending order.
pub fn SquareRootCLVModel::collocationPointsX(
  self : Self,
  date : @time.Date,
) -> @linear_algebra.QlArray raise @base.QlError {
  let (df, noncentrality) = self.noncentral_chi_square_params(date)
  let points = @integrals.GaussianQuadrature::new(
      self.lagrange_order,
      @experimental_math.GaussNonCentralChiSquaredPolynomial::new(
        df, noncentrality,
      ),
    )
    .x()
    .iter()
    .to_array()
  points.sort()
  let first = points[0]
  let last = points[points.length() - 1]
  let lower = if @base.is_null(self.p_min) {
    0.0
  } else {
    @distributions.noncentral_chi_square_quantile(df, noncentrality, self.p_min)
  }
  let x_min = first.max(lower)
  let upper = if @base.is_null(self.p_max) {
    @base.QL_MAX_REAL
  } else {
    @distributions.noncentral_chi_square_quantile(df, noncentrality, self.p_max)
  }
  let x_max = last.min(upper)
  let offset = x_min - first
  let scale = (x_max - x_min) / (last - first)
  @linear_algebra.QlArray::from_iter(points.iter().map(x => scale * x + offset))
}

///|
/// Returns the underlying's quantiles paired with the kernel collocation points.
pub fn SquareRootCLVModel::collocationPointsY(
  self : Self,
  date : @time.Date,
) -> @linear_algebra.QlArray raise {
  self.collocation_ordinates(date, self.collocationPointsX(date))
}

///|
fn SquareRootCLVModel::collocation_ordinates(
  self : Self,
  date : @time.Date,
  points : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  let (df, noncentrality) = self.noncentral_chi_square_params(date)
  let ordinates = @linear_algebra.QlArray::new(points.length())
  for i in 0..<points.length() {
    let q = @distributions.noncentral_chi_square_cdf(
      df,
      noncentrality,
      points[i],
    )
    ordinates[i] = self.invCDF(date, q)
  }
  ordinates
}

///|
/// Returns the current mapping. Time extrapolation is outside its domain.
pub fn SquareRootCLVModel::g(
  self : Self,
) -> ((Double, Double) -> Double raise) raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.mapping {
    Some(mapping) => mapping
    None => @base.ql_fail("square-root CLV mapping has not been calculated")
  }
}

///|
pub impl @observe.Observable for SquareRootCLVModel with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for SquareRootCLVModel with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for SquareRootCLVModel with fn perform_calculations(
  self,
) raise {
  let dates = self.maturity_dates.copy()
  dates.sort()
  let interpolations : @sorted_map.SortedMap[
    Double,
    @interpolations.LagrangeInterpolation,
  ] = SortedMap([])
  for date in dates {
    let points = self.collocationPointsX(date)
    let ordinates = self.collocation_ordinates(date, points)
    let t = @processes.StochasticProcess1D::time(self.bs_process, date)
    let lagrange = @interpolations.LagrangeInterpolation::new(
      points.iter().to_array(),
      ordinates.iter().to_array(),
    )
    // std::map::insert keeps the first interpolation for a duplicate maturity time.
    ignore(interpolations.get_or_init(t, () => lagrange))
  }
  self.mapping = Some(fn(t, x) raise {
    let message = "extrapolation to large or small t is not allowed"
    let next = interpolations.first_ge(t)
    @base.ql_require(next is Some(_), message)
    let (t1, upper) = next.unwrap()
    if @ql_math.close_enough(t1, t) {
      return upper.call(x, allow_extrapolation=true)
    }
    let previous = interpolations.last_lt(t)
    @base.ql_require(previous is Some(_), message)
    let (t0, lower) = previous.unwrap()
    let y1 = upper.call(x, allow_extrapolation=true)
    let y0 = lower.call(x, allow_extrapolation=true)
    y0 + (y1 - y0) / (t1 - t0) * (t - t0)
  })
}
