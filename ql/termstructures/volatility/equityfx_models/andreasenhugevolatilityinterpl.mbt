// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/andreasenhugevolatilityinterpl.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/andreasenhugevolatilityinterpl.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017, 2018 Klaus Spanderen

///|
/// Interpolation of local volatility between quoted log-moneyness knots.
#derive(Eq)
pub(all) enum InterpolationType {
  PiecewiseConstant
  Linear
  CubicSpline
}

///|
/// Option prices used as calibration targets at each quoted expiry.
#derive(Eq)
pub(all) enum CalibrationType {
  Call
  Put
  CallPut
}

///|
/// European vanilla options paired with their observable Black volatility quotes.
pub type CalibrationSet = Array[(@options.VanillaOption, &@quotes.Quote)]

///|
priv struct AndreasenHugeMesh {
  mesher : &@grid.FdmMesher
  points : Array[Double]
  dx : @grid.TripleBandLinearOp
  dxx : @grid.TripleBandLinearOp
  d2cdk2 : @grid.TripleBandLinearOp
}

///|
fn AndreasenHugeMesh::new(
  min_strike : Double,
  max_strike : Double,
  spot : Double,
  size : Int32,
) -> AndreasenHugeMesh raise {
  let mesher_1d : &@grid.Fdm1dMesher = @grid.Concentrating1dMesher::new(
    @core_math.ln(min_strike / spot),
    @core_math.ln(max_strike / spot),
    size,
    c_point=0.0,
    density=0.025,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(mesher_1d)
  let ones = @linear_algebra.QlArray::new(size, fill=1.0)
  let dx = @grid.FirstDerivativeOp::new(0, mesher).mult(ones)
  let dxx = @grid.SecondDerivativeOp::new(0, mesher).mult(ones)
  let d2cdk2 = dx.mult(-ones).add(dxx)
  { mesher, points: mesher_1d.locations(), dx, dxx, d2cdk2, }
}

///|
priv struct AndreasenHugeCostFunction {
  market_npvs : @linear_algebra.QlArray
  market_vegas : @linear_algebra.QlArray
  log_market_strikes : Array[Double]
  previous_npvs : @linear_algebra.QlArray
  mesh : AndreasenHugeMesh
  dt : Double
  interpolation_type : InterpolationType
}

///|
fn AndreasenHugeCostFunction::diffusion_operator(
  self : AndreasenHugeCostFunction,
  sigmas : @linear_algebra.QlArray,
) -> @grid.TripleBandLinearOp raise @base.QlError {
  let strikes = self.log_market_strikes
  let last = strikes.length() - 1
  // A short optimizer result would leave the source interpolation reading past
  // the sigma array (D0317).
  @base.ql_require(
    last >= 0 && sigmas.length() > last,
    "Andreasen-Huge: missing volatility parameters for the market strikes",
  )
  let values = Array::makei(last + 1, i => sigmas[i])
  let interpolation = match self.interpolation_type {
    CubicSpline => @interpolations.CubicNaturalSpline::new(strikes, values)
    Linear => @interpolations.LinearInterpolation::new(strikes, values)
    PiecewiseConstant => {
      let midpoints = Array::makei(last + 1, i => {
        if i == last {
          strikes[i]
        } else {
          0.5 * (strikes[i] + strikes[i + 1])
        }
      })
      @interpolations.BackwardFlatInterpolation::new(midpoints, values)
    }
  }
  let half_variance = @linear_algebra.QlArray::new(self.mesh.points.length())
  for i, point in self.mesh.points {
    let lower_clamped = if point < strikes[0] { strikes[0] } else { point }
    let strike = if strikes[last] < lower_clamped {
      strikes[last]
    } else {
      lower_clamped
    }
    let vol = interpolation.call(strike, allow_extrapolation=true)
    half_variance[i] = 0.5 * vol * vol
  }
  let operator = @grid.TripleBandLinearOp::new(0, self.mesh.mesher)
  operator.axpyb(
    half_variance,
    self.mesh.dx,
    self.mesh.dxx.mult(-half_variance),
    @linear_algebra.QlArray::new(0),
  )
  operator
}

///|
fn andreasen_huge_implicit_step(
  operator : @grid.TripleBandLinearOp,
  dt : Double,
  rhs : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  operator
  .mult(@linear_algebra.QlArray::new(rhs.length(), fill=dt))
  .solve_splitting(rhs, 1.0)
}

///|
fn AndreasenHugeCostFunction::values(
  self : AndreasenHugeCostFunction,
  sigmas : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let operator = self.diffusion_operator(sigmas)
  let model_npvs = andreasen_huge_implicit_step(
    operator,
    self.dt,
    self.previous_npvs,
  )
  let interpolation = @interpolations.MonotonicCubicNaturalSpline::new(
    self.mesh.points,
    Array::from_iter(model_npvs.iter()),
  )
  let residuals = @linear_algebra.QlArray::new(self.log_market_strikes.length())
  for i, strike in self.log_market_strikes {
    residuals[i] = interpolation.call(strike) - self.market_npvs[i]
  }
  residuals
}

///|
fn AndreasenHugeCostFunction::vega_calibration_error(
  self : AndreasenHugeCostFunction,
  sigmas : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.values(sigmas).div_checked(self.market_vegas)
}

///|
priv struct AndreasenHugeCombinedCostFunction {
  put : AndreasenHugeCostFunction?
  call : AndreasenHugeCostFunction?
}

///|
impl @optimization.CostFunction for AndreasenHugeCombinedCostFunction with fn values(
  self,
  sigmas,
) raise {
  match (self.put, self.call) {
    (Some(put), Some(call)) => {
      let put_values = put.values(sigmas)
      let call_values = call.values(sigmas)
      // Both option types use the same set of strikes at this expiry.
      @linear_algebra.QlArray::from_iter(
        put_values.iter().concat(call_values.iter()),
      )
    }
    (Some(put), None) => put.values(sigmas)
    (None, Some(call)) => call.values(sigmas)
    (None, None) => @base.ql_fail("internal error: cost function not set")
  }
}

///|
priv struct AndreasenHugeStep {
  put_npvs : @linear_algebra.QlArray
  call_npvs : @linear_algebra.QlArray
  sigmas : @linear_algebra.QlArray
  cost_function : AndreasenHugeCostFunction
}

///|
priv struct AndreasenHugeCalibration {
  mesh : AndreasenHugeMesh
  expiry_times : Array[Double]
  steps : Array[AndreasenHugeStep]
  error : (Double, Double, Double)
  price_cache : @sorted_map.SortedMap[Double, AndreasenHugeSlice]
  local_vol_cache : @sorted_map.SortedMap[Double, AndreasenHugeSlice]
}

///|
fn AndreasenHugeCalibration::step(
  self : AndreasenHugeCalibration,
  time : Double,
) -> (AndreasenHugeStep, Double) {
  // Find the first expiry strictly greater than the requested time.
  let index = for lower = 0, upper = self.expiry_times.length(); lower < upper; {
    let middle = lower + (upper - lower) / 2
    if time < self.expiry_times[middle] {
      continue lower, middle
    } else {
      continue middle + 1, upper
    }
  } nobreak {
    lower.min(self.expiry_times.length() - 1)
  }
  let start = if index == 0 { 0.0 } else { self.expiry_times[index - 1] }
  (self.steps[index], time - start)
}

///|
priv struct AndreasenHugeSlice {
  forward : Double
  interpolation : @interpolations.Interpolation
}

///|
fn AndreasenHugeSlice::value(
  self : AndreasenHugeSlice,
  grid_points : Array[Double],
  strike : Double,
) -> Double raise @base.QlError {
  let log_strike = @core_math.ln(strike / self.forward)
  let upper = grid_points[grid_points.length() - 2]
  let bounded = if log_strike < upper { log_strike } else { upper }
  self.interpolation.call(
    if grid_points[1] < bounded {
      bounded
    } else {
      grid_points[1]
    },
  )
}

///|
/// Calibrates and interpolates an Andreasen-Huge local volatility surface.
pub struct AndreasenHugeVolatilityInterpl {
  priv lazy_base : @observe.LazyObjectBase
  priv spot : @observe.Handle[&@quotes.Quote]
  priv risk_free : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend : @observe.Handle[&@yield.YieldTermStructure]
  priv interpolation_type : InterpolationType
  priv calibration_type : CalibrationType
  priv n_grid_points : Int32
  priv minimum_strike : Double
  priv maximum_strike : Double
  priv optimization_method : &@optimization.OptimizationMethod
  priv end_criteria : @optimization.EndCriteria
  priv expiries : Array[@time.Date]
  priv strikes : Array[Double]
  priv calibration_quotes : Array[Array[&@quotes.Quote?]]
  priv calibration_set_size : Int32
  priv mut calibration : AndreasenHugeCalibration?
}

///|
/// Creates a surface from a sparse set of European vanilla volatility quotes.
/// Repeated expiry and strike entries use the last quote for that grid cell.
pub fn AndreasenHugeVolatilityInterpl::new(
  calibration_set : CalibrationSet,
  spot : @observe.Handle[&@quotes.Quote],
  risk_free : @observe.Handle[&@yield.YieldTermStructure],
  dividend : @observe.Handle[&@yield.YieldTermStructure],
  interpolation_type~ : InterpolationType = CubicSpline,
  calibration_type~ : CalibrationType = Call,
  n_grid_points~ : Int32 = 500,
  min_strike~ : Double = @base.null(),
  max_strike~ : Double = @base.null(),
  optimization_method? : &@optimization.OptimizationMethod,
  end_criteria? : @optimization.EndCriteria,
) -> AndreasenHugeVolatilityInterpl raise @base.QlError {
  @base.ql_require(
    n_grid_points > 2 && !calibration_set.is_empty(),
    "undefined grid or calibration set",
  )
  let optimizer : &@optimization.OptimizationMethod = match
    optimization_method {
    Some(optimizer) => optimizer
    None => @optimization.LevenbergMarquardt::new()
  }
  let criteria = match end_criteria {
    Some(criteria) => criteria
    None => @optimization.EndCriteria::new(500, 100, 1.0e-12, 1.0e-10, 1.0e-10)
  }
  let strike_set : @sorted_set.SortedSet[Double] = @sorted_set.SortedSet([])
  let expiry_set : @sorted_set.SortedSet[@time.Date] = @sorted_set.SortedSet([])
  let entries : Array[(@time.Date, Double, &@quotes.Quote)] = Array(
    capacity=calibration_set.length(),
  )
  let lazy_base = @observe.LazyObjectBase::new()
  let node = lazy_base.node()
  for entry in calibration_set {
    let (option, quote) = entry
    let exercise = @valuation.OptionInstrument::exercise(option)
    @base.ql_require(exercise.type_() == European, "European option required")
    let expiry = exercise.last_date()
    if @instruments.as_plain_vanilla_payoff(
        @valuation.OptionInstrument::payoff(option),
      )
      is Some(payoff) {
      let strike = @instruments.StrikedTypePayoff::strike(payoff)
      strike_set.insert(strike)
      expiry_set.insert(expiry)
      entries.push((expiry, strike, quote))
      node.register_with(@observe.Observable::node(quote))
    } else {
      @base.ql_require(false, "plain vanilla payoff required")
    }
  }
  let strikes = Array::from_iter(strike_set.iter())
  let expiries = Array::from_iter(expiry_set.iter())
  let calibration_quotes : Array[Array[&@quotes.Quote?]] = Array::makei(
    expiries.length(),
    _ => Array::make(strikes.length(), None),
  )
  for entry in entries {
    let (expiry, strike, quote) = entry
    guard expiries.search(expiry) is Some(expiry_index) else {
      return @base.ql_fail(
        "Andreasen-Huge: expiry missing from calibration matrix",
      )
    }
    let strike_index = for i in 0..<strikes.length() {
      if @math.close_enough(strikes[i], strike) {
        break i
      }
    } nobreak {
      // The source's failed find_if would index past the matrix row (D0317).
      @base.ql_fail("Andreasen-Huge: strike missing from calibration matrix")
    }
    calibration_quotes[expiry_index][strike_index] = Some(quote)
  }
  node.register_with(@observe.Observable::node(spot))
  node.register_with(@observe.Observable::node(risk_free))
  node.register_with(@observe.Observable::node(dividend))
  {
    lazy_base,
    spot,
    risk_free,
    dividend,
    interpolation_type,
    calibration_type,
    n_grid_points,
    minimum_strike: min_strike,
    maximum_strike: max_strike,
    optimization_method: optimizer,
    end_criteria: criteria,
    expiries,
    strikes,
    calibration_quotes,
    calibration_set_size: calibration_set.length(),
    calibration: None,
  }
}

///|
pub impl @observe.Observable for AndreasenHugeVolatilityInterpl with fn node(
  self,
) {
  self.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for AndreasenHugeVolatilityInterpl with fn base(
  self,
) {
  self.lazy_base
}

///|
/// Last quoted expiry.
pub fn AndreasenHugeVolatilityInterpl::max_date(self : Self) -> @time.Date {
  self.expiries[self.expiries.length() - 1]
}

///|
/// Lower strike bound of the finite-difference mesh.
pub fn AndreasenHugeVolatilityInterpl::min_strike(self : Self) -> Double {
  if @base.is_null(self.minimum_strike) {
    0.125 * self.strikes[0]
  } else {
    self.minimum_strike
  }
}

///|
/// Upper strike bound of the finite-difference mesh.
pub fn AndreasenHugeVolatilityInterpl::max_strike(self : Self) -> Double {
  if @base.is_null(self.maximum_strike) {
    8.0 * self.strikes[self.strikes.length() - 1]
  } else {
    self.maximum_strike
  }
}

///|
/// Forward price at time measured from the risk-free curve's reference date.
pub fn AndreasenHugeVolatilityInterpl::fwd(
  self : Self,
  time : Double,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.spot.get()) *
  self.dividend.get().discount_time(time) /
  self.risk_free.get().discount_time(time)
}

///|
/// Risk-free yield term structure used by the calibration.
pub fn AndreasenHugeVolatilityInterpl::risk_free_rate(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free
}

///|
fn AndreasenHugeVolatilityInterpl::build_cost_function(
  self : Self,
  index : Int32,
  option_type : @valuation.OptionType,
  previous_npvs : @linear_algebra.QlArray,
  mesh : AndreasenHugeMesh,
  time : Double,
  dt : Double,
) -> AndreasenHugeCostFunction raise {
  let discount = self.risk_free.get().discount_time(time)
  let forward = @quotes.Quote::value(self.spot.get()) *
    self.dividend.get().discount_time(time) /
    discount
  let market_npvs : Array[Double] = []
  let market_vegas : Array[Double] = []
  let log_market_strikes : Array[Double] = []
  for i, quote in self.calibration_quotes[index] {
    if quote is Some(quote) {
      let strike = self.strikes[i]
      let std_dev = @quotes.Quote::value(quote) * time.sqrt()
      let calculator = @formulas.BlackCalculator::new(
        option_type,
        strike,
        forward,
        std_dev,
        discount~,
      )
      market_npvs.push(calculator.value() / (discount * forward))
      market_vegas.push(calculator.vega(time) / (discount * forward))
      log_market_strikes.push(@core_math.ln(strike / forward))
    }
  }
  {
    market_npvs: @linear_algebra.QlArray::from_iter(market_npvs.iter()),
    market_vegas: @linear_algebra.QlArray::from_iter(market_vegas.iter()),
    log_market_strikes,
    previous_npvs,
    mesh,
    dt,
    interpolation_type: if log_market_strikes.length() > 1 {
      self.interpolation_type
    } else {
      PiecewiseConstant
    },
  }
}

///|
pub impl @observe.LazyObjectBehavior for AndreasenHugeVolatilityInterpl with fn perform_calculations(
  self,
) raise {
  @base.ql_require(
    self.max_strike() > self.min_strike(),
    "max strike must be greater than min strike",
  )
  let risk_free = self.risk_free.get()
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let expiry_times : Array[Double] = []
  for expiry in self.expiries {
    expiry_times.push(
      day_counter.year_fraction(
        @curvebase.TermStructure::reference_date(risk_free),
        expiry,
      ),
    )
  }
  let spot = @quotes.Quote::value(self.spot.get())
  let mesh = AndreasenHugeMesh::new(
    self.min_strike(),
    self.max_strike(),
    spot,
    self.n_grid_points,
  )
  let normalized_strikes = mesh.points.map(@core_math.exp)
  let grid_in_forward = normalized_strikes.map(strike => strike * spot)
  let mut put_npvs = @linear_algebra.QlArray::from_iter(
    normalized_strikes.iter().map(strike => (strike - 1.0).max(0.0)),
  )
  let mut call_npvs = @linear_algebra.QlArray::from_iter(
    normalized_strikes.iter().map(strike => (1.0 - strike).max(0.0)),
  )
  let steps : Array[AndreasenHugeStep] = Array(capacity=expiry_times.length())
  let mut min_error = @base.QL_MAX_REAL
  let mut max_error = 0.0
  let mut sum_error = 0.0
  for i, time in expiry_times {
    let dt = time - (if i == 0 { 0.0 } else { expiry_times[i - 1] })
    let put = if self.calibration_type != Call {
      Some(self.build_cost_function(i, Put, put_npvs, mesh, time, dt))
    } else {
      None
    }
    let call = if self.calibration_type != Put {
      Some(self.build_cost_function(i, Call, call_npvs, mesh, time, dt))
    } else {
      None
    }
    let cost_function = match (put, call) {
      (Some(cost), _) | (None, Some(cost)) => cost
      (None, None) =>
        return @base.ql_fail("internal error: cost function not set")
    }
    let combined : AndreasenHugeCombinedCostFunction = { put, call, }
    let problem = @optimization.Problem::new(
      combined,
      @optimization.PositiveConstraint::new(),
      initial_value=@linear_algebra.QlArray::new(
        cost_function.log_market_strikes.length(),
        fill=0.25,
      ),
    )
    ignore(self.optimization_method.minimize(problem, self.end_criteria))
    let sigmas = problem.current_value().copy()
    steps.push({ put_npvs, call_npvs, sigmas, cost_function, })
    let errors = match (put, call) {
      (Some(put), Some(call)) => {
        let put_errors = put.vega_calibration_error(sigmas)
        let call_errors = call.vega_calibration_error(sigmas)
        let forward = self.fwd(time)
        // In v1.44 performCalculations compares the forward to the
        // finite-difference grid at index j when selecting the vega error.
        // A longer error vector would index past that grid (D0317).
        @base.ql_require(
          sigmas.length() <= grid_in_forward.length() &&
          sigmas.length() == put_errors.length(),
          "Andreasen-Huge: combined calibration errors exceed the grid or market strikes",
        )
        let errors = @linear_algebra.QlArray::new(sigmas.length())
        for j in 0..<sigmas.length() {
          errors[j] = (if forward > grid_in_forward[j] {
            put_errors[j]
          } else {
            call_errors[j]
          }).abs()
        }
        errors
      }
      _ => cost_function.vega_calibration_error(sigmas).abs()
    }
    let mut slice_sum = 0.0
    let mut slice_min = errors[0]
    let mut slice_max = errors[0]
    for error in errors.iter() {
      slice_sum += error
      if error < slice_min {
        slice_min = error
      }
      if slice_max < error {
        slice_max = error
      }
    }
    sum_error += slice_sum
    if slice_min < min_error {
      min_error = slice_min
    }
    if max_error < slice_max {
      max_error = slice_max
    }
    if put is Some(put) {
      put_npvs = andreasen_huge_implicit_step(
        put.diffusion_operator(sigmas),
        dt,
        put_npvs,
      )
    }
    if call is Some(call) {
      call_npvs = andreasen_huge_implicit_step(
        call.diffusion_operator(sigmas),
        dt,
        call_npvs,
      )
    }
  }
  // Both slice caches belong to the calibrated grid. Publish them with the
  // completed calibration so all query paths use the same market inputs.
  self.calibration = Some({
    mesh,
    expiry_times,
    steps,
    error: (
      min_error,
      max_error,
      // The denominator includes quotes overwritten in the calibration matrix.
      sum_error / self.calibration_set_size.to_double(),
    ),
    price_cache: @sorted_map.SortedMap([]),
    local_vol_cache: @sorted_map.SortedMap([]),
  })
}

///|
fn AndreasenHugeVolatilityInterpl::calibrated_data(
  self : Self,
) -> AndreasenHugeCalibration raise {
  // Verify dependency revisions before looking up a cached slice (K0046).
  @observe.LazyObjectBehavior::calculate(self)
  guard self.calibration is Some(calibration) else {
    return @base.ql_fail("Andreasen-Huge: calibration results are unavailable")
  }
  calibration
}

///|
/// Returns the minimum, maximum and average calibration error in volatility units.
pub fn AndreasenHugeVolatilityInterpl::calibration_error(
  self : Self,
) -> (Double, Double, Double) raise {
  self.calibrated_data().error
}

///|
fn AndreasenHugeStep::previous_npvs(
  self : AndreasenHugeStep,
  option_type : @valuation.OptionType,
) -> @linear_algebra.QlArray {
  match option_type {
    Call => self.call_npvs
    Put => self.put_npvs
  }
}

///|
fn AndreasenHugeVolatilityInterpl::price_slice(
  self : Self,
  calibration : AndreasenHugeCalibration,
  time : Double,
  discount : Double,
) -> AndreasenHugeSlice raise {
  if calibration.price_cache.get(time) is Some(slice) {
    return slice
  }
  let (step, dt) = calibration.step(time)
  let cached_type : @valuation.OptionType = if self.calibration_type == Put {
    Put
  } else {
    Call
  }
  let operator = step.cost_function.diffusion_operator(step.sigmas)
  let prices = andreasen_huge_implicit_step(
    operator,
    dt,
    step.previous_npvs(cached_type),
  )
  let forward = @quotes.Quote::value(self.spot.get()) *
    self.dividend.get().discount_time(time) /
    discount
  let points = calibration.mesh.points
  let interpolation = @interpolations.CubicNaturalSpline::new(
    Array::makei(points.length() - 2, i => points[i + 1]),
    Array::makei(points.length() - 2, i => prices[i + 1]),
  )
  let slice = { forward, interpolation, }
  calibration.price_cache.set(time, slice)
  slice
}

///|
/// Returns a discounted option price, using put-call parity for the option type
/// opposite to the cached solution. Joint calibration caches the call slice.
pub fn AndreasenHugeVolatilityInterpl::option_price(
  self : Self,
  time : Double,
  strike : Double,
  option_type : @valuation.OptionType,
) -> Double raise {
  let discount = self.risk_free.get().discount_time(time)
  let calibration = self.calibrated_data()
  let slice = self.price_slice(calibration, time, discount)
  let price = slice.value(calibration.mesh.points, strike)
  let forward = slice.forward
  let price = match (option_type, self.calibration_type) {
    (Put, Call | CallPut) => price + strike / forward - 1.0
    (Call, Put) => 1.0 - strike / forward + price
    _ => price
  }
  price * discount * forward
}

///|
fn AndreasenHugeStep::local_vol_slice(
  self : AndreasenHugeStep,
  dt : Double,
  option_type : @valuation.OptionType,
) -> @linear_algebra.QlArray raise @base.QlError {
  let cost = self.cost_function
  let operator = cost.diffusion_operator(self.sigmas)
  let prices = andreasen_huge_implicit_step(
    operator,
    dt,
    self.previous_npvs(option_type),
  )
  let dcdt = andreasen_huge_implicit_step(operator, dt, -operator.apply(prices))
  let d2cdk2 = cost.mesh.d2cdk2.apply(prices)
  let local_vol = dcdt.scalar_mul(2.0).div_checked(d2cdk2).sqrt()
  for i in 1..<(local_vol.length() - 1) {
    if !local_vol[i].is_finite() || local_vol[i] < 0.0 {
      local_vol[i] = 0.25
    }
  }
  local_vol
}

///|
/// Returns local volatility at the given time and strike.
pub fn AndreasenHugeVolatilityInterpl::local_vol(
  self : Self,
  time : Double,
  strike : Double,
) -> Double raise {
  let calibration = self.calibrated_data()
  if calibration.local_vol_cache.get(time) is Some(slice) {
    return slice.value(calibration.mesh.points, strike)
  }
  let points = calibration.mesh.points
  let (step, dt) = calibration.step(time)
  let vols = match self.calibration_type {
    Put => step.local_vol_slice(dt, Put)
    Call => step.local_vol_slice(dt, Call)
    CallPut => {
      let put_vols = step.local_vol_slice(dt, Put)
      let call_vols = step.local_vol_slice(dt, Call)
      for i, point in points {
        if point > 0.0 {
          put_vols[i] = call_vols[i]
        }
      }
      put_vols
    }
  }
  let forward = self.fwd(time)
  let interpolation = @interpolations.LinearInterpolation::new(
    Array::makei(points.length() - 2, i => points[i + 1]),
    Array::makei(points.length() - 2, i => vols[i + 1]),
  )
  let slice = { forward, interpolation, }
  calibration.local_vol_cache.set(time, slice)
  slice.value(points, strike)
}
