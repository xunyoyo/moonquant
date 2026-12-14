// Ported from QuantLib v1.44 ql/experimental/models/normalclvmodel.hpp.
// Ported from QuantLib v1.44 ql/experimental/models/normalclvmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
/// Collocates a generalized Black-Scholes distribution on an Ornstein-Uhlenbeck kernel.
pub struct NormalCLVModel {
  priv lazy_state : @observe.LazyObjectBase
  priv nodes : @linear_algebra.QlArray
  priv sigma : Double
  priv bs_process : @equity.GeneralizedBlackScholesProcess
  priv ou_process : @process_core.OrnsteinUhlenbeckProcess
  priv maturity_dates : Array[@time.Date]
  priv maturity_times : Array[Double]
  priv density : @fdm_models.GBSMRNDCalculator
  priv mut mapping : ((Double, Double) -> Double raise)?
}

///|
/// Maturities must be strictly increasing in Black-Scholes process time.
/// If both probability bounds are supplied, `p_max` sets the scaling.
pub fn NormalCLVModel::new(
  bs_process : @equity.GeneralizedBlackScholesProcess,
  ou_process : @process_core.OrnsteinUhlenbeckProcess,
  maturity_dates : ArrayView[@time.Date],
  lagrange_order : Int32,
  p_max~ : Double = @base.null(),
  p_min~ : Double = @base.null(),
) -> Self raise @base.QlError {
  let quadrature = @integrals.GaussHermiteIntegration::new(lagrange_order)
  let nodes = @integrals.QuadratureRule::x(quadrature).scalar_mul(@base.M_SQRT2)
  let sigma = if !@base.is_null(p_max) {
    nodes.back() / @distributions.InverseCumulativeNormal::standard_value(p_max)
  } else if !@base.is_null(p_min) {
    nodes.front() /
    @distributions.InverseCumulativeNormal::standard_value(p_min)
  } else {
    1.0
  }
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Observable::node(bs_process))
  lazy_state.node().register_with(@observe.Observable::node(ou_process))
  let maturity_times = []
  for date in maturity_dates {
    let t = @processes.StochasticProcess1D::time(bs_process, date)
    if maturity_times.last() is Some(previous) {
      @base.ql_require(previous < t, "dates must be sorted")
    }
    maturity_times.push(t)
  }
  {
    lazy_state,
    nodes,
    sigma,
    bs_process,
    ou_process,
    maturity_dates: maturity_dates.to_owned(),
    maturity_times,
    density: @fdm_models.GBSMRNDCalculator::new(bs_process),
    mapping: None,
  }
}

///|
/// Returns the cumulative probability of the underlying at the given strike.
pub fn NormalCLVModel::cdf(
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
pub fn NormalCLVModel::invCDF(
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
fn ou_moments(
  process : @process_core.OrnsteinUhlenbeckProcess,
  t : Double,
) -> (Double, Double) raise @base.QlError {
  let x0 = process.x0()
  let expectation = @processes.StochasticProcess1D::expectation(
    process, 0.0, x0, t,
  )
  let std_dev = @processes.StochasticProcess1D::std_deviation(
    process, 0.0, x0, t,
  )
  (expectation, std_dev)
}

///|
/// Returns the Ornstein-Uhlenbeck collocation points in Gauss-Hermite order.
pub fn NormalCLVModel::collocationPointsX(
  self : Self,
  date : @time.Date,
) -> @linear_algebra.QlArray raise @base.QlError {
  let t = @processes.StochasticProcess1D::time(self.bs_process, date)
  let (expectation, std_dev) = ou_moments(self.ou_process, t)
  self.nodes.scalar_mul(std_dev).scalar_add(expectation)
}

///|
/// Returns the underlying's quantiles paired with the kernel collocation points.
pub fn NormalCLVModel::collocationPointsY(
  self : Self,
  date : @time.Date,
) -> @linear_algebra.QlArray raise {
  let normal = @distributions.CumulativeNormalDistribution::new()
  let points = @linear_algebra.QlArray::new(self.nodes.length())
  for i in 0..<points.length() {
    points[i] = self.invCDF(date, normal.evaluate(self.nodes[i] / self.sigma))
  }
  points
}

///|
/// Returns the current mapping. A previously returned closure retains its calibration.
pub fn NormalCLVModel::g(
  self : Self,
) -> ((Double, Double) -> Double raise) raise {
  @observe.LazyObjectBehavior::calculate(self)
  match self.mapping {
    Some(mapping) => mapping
    None => @base.ql_fail("normal CLV mapping has not been calculated")
  }
}

///|
pub impl @observe.Observable for NormalCLVModel with fn node(self) {
  self.lazy_state.node()
}

///|
pub impl @observe.LazyObjectBehavior for NormalCLVModel with fn base(self) {
  self.lazy_state
}

///|
pub impl @observe.LazyObjectBehavior for NormalCLVModel with fn perform_calculations(
  self,
) raise {
  // QuantLib v1.44 normalclvmodel.hpp:90-92 passes the descending Hermite
  // nodes directly to Lagrange. Preserve its lookup and barycentric order,
  // including NaN when the lookup misses an exact node (K0078).
  let nodes = self.nodes.iter().to_array()
  let lagrange = @interpolations.LagrangeInterpolation::new(nodes, nodes)
  let ordinates = self.maturity_dates.map(date => self.collocationPointsY(date))
  let time_interpolations = Array::makei(nodes.length(), i => {
    let row = ordinates.map(points => points[i])
    @interpolations.LinearInterpolation::new(self.maturity_times, row)
  })
  let process = self.ou_process
  let sigma = self.sigma
  self.mapping = Some(fn(t, x) raise {
    let y = time_interpolations.map(interpolation => {
      interpolation.call(t, allow_extrapolation=true)
    })
    let (expectation, std_dev) = ou_moments(process, t)
    lagrange.value(y, sigma * (x - expectation) / std_dev)
  })
}
