// Ported from QuantLib v1.44 ql/experimental/exoticoptions/continuousarithmeticasianvecerengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/exoticoptions/continuousarithmeticasianvecerengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Bernd Lewerenz

///|
/// Vecer's finite-difference engine for continuous arithmetic Asian options.
pub struct ContinuousArithmeticAsianVecerEngine {
  priv engine : @valuation.GenericEngine[
    @options.ContinuousAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv start_date : @time.Date
  priv time_steps : Int32
  priv asset_steps : Int32
  priv z_min : Double
  priv z_max : Double
}

///|
pub fn ContinuousArithmeticAsianVecerEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  current_average : @observe.Handle[&@quotes.Quote],
  start_date : @time.Date,
  time_steps~ : Int32 = 100,
  asset_steps~ : Int32 = 100,
  z_min~ : Double = -1.0,
  z_max~ : Double = 1.0,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ContinuousAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let node = @observe.Observable::node(engine)
  node.register_with(@observe.Observable::node(process))
  // The source observes this handle without reading it for unseasoned options.
  node.register_with(@observe.Observable::node(current_average))
  { engine, process, start_date, time_steps, asset_steps, z_min, z_max, }
}

///|
pub fn ContinuousArithmeticAsianVecerEngine::calculate(
  self : Self,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  @base.ql_require(
    arguments.average_type is Some(@instruments.Arithmetic),
    "not an Arithmetic average option",
  )
  guard arguments.exercise is Some(exercise) && exercise.type_() == European else {
    @base.ql_fail("not an European Option")
  }
  let risk_free = self.process.risk_free_rate().get()
  let risk_free_day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let dividends = self.process.dividend_yield().get()
  let dividend_day_counter = @curvebase.TermStructure::day_counter(dividends)
  let volatility = self.process.black_volatility().get()
  let _ = @curvebase.TermStructure::day_counter(volatility)
  let spot = self.process.state_variable().get().value()
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("non-plain payoff given")
  }
  let maturity = exercise.last_date()
  let strike = payoff.strike()
  @base.ql_require(
    self.z_min <= 0.0 && self.z_max >= 0.0,
    "strike (0 for vecer fixed strike asian)  not on Grid",
  )
  let sigma = volatility.black_vol(maturity, strike)
  let r = risk_free
    .zero_rate_date(
      maturity,
      risk_free_day_counter,
      Continuous,
      frequency=NoFrequency,
    )
    .rate()
  let q = dividends
    .zero_rate_date(
      maturity,
      dividend_day_counter,
      Continuous,
      frequency=NoFrequency,
    )
    .rate()
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  @base.ql_require(
    self.start_date >= today,
    "Seasoned Asian not yet implemented",
  )

  let expiry = risk_free_day_counter.year_fraction(today, maturity)
  let average_start = risk_free_day_counter.year_fraction(
    today,
    self.start_date,
  )
  let value = if expiry - average_start < 0.001 {
    let european_option = @options.VanillaOption::new(payoff, exercise)
    european_option.set_pricing_engine(
      @vanilla_analytic.AnalyticEuropeanEngine::new(self.process),
    )
    @valuation.Instrument::npv(european_option)
  } else {
    let discount = @math.exp(-r * expiry)
    let z_initial = self.cont_strategy(0.0, average_start, expiry, q, r) -
      discount * strike / spot
    @base.ql_require(
      z_initial >= self.z_min && z_initial <= self.z_max,
      "spot not on grid",
    )
    let call_value = spot *
      self.solve_pde(z_initial, expiry, average_start, sigma, q, r)
    if @instruments.TypePayoff::option_type(payoff) == Put {
      let expected_average = if r == q {
        spot
      } else {
        spot *
        (@math.exp((r - q) * expiry) - @math.exp((r - q) * average_start)) /
        ((r - q) * (expiry - average_start))
      }
      let asian_forward = discount * (expected_average - strike)
      call_value - asian_forward
    } else {
      call_value
    }
  }
  let results = self.engine.get_results().instrument_results
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
fn ContinuousArithmeticAsianVecerEngine::solve_pde(
  self : Self,
  z_initial : Double,
  expiry : Double,
  average_start : Double,
  sigma : Double,
  q : Double,
  r : Double,
) -> Double raise @base.QlError {
  let steps = self.asset_steps
  @base.ql_require(steps > 0 && steps < 2147483647, "invalid asset steps")
  @base.ql_require(self.time_steps >= 0, "invalid time steps")
  let h = (self.z_max - self.z_min) / steps.to_double()
  @base.ql_require(h > 0.0 && h.is_finite(), "invalid asset step size")
  let k = expiry / self.time_steps.to_double()
  let theta = 0.5
  let sigma_squared = sigma * sigma
  let size = steps + 1
  let grid = @linear_algebra.QlArray::new(size)
  let mut u = @linear_algebra.QlArray::new(size)
  for index in 0..<size {
    let z = self.z_min + index.to_double() * h
    grid[index] = z
    u[index] = if z < 0.0 { 0.0 } else { z }
  }

  // The centered second derivative has constant diagonals in the interior.
  let off_diagonal = 1.0 / (h * h)
  let diagonal = -2.0 / (h * h)
  let gamma = @tridiagonal.TridiagonalOperator::new(size~)
  let identity = @tridiagonal.TridiagonalOperator::identity(size)

  for step in 0..<self.time_steps {
    let explicit_time = expiry - step.to_double() * k
    let explicit_strategy = @math.exp(-q * explicit_time) *
      self.cont_strategy(explicit_time, average_start, expiry, q, r)
    set_vecer_diffusion(
      gamma, grid, explicit_strategy, sigma_squared, off_diagonal, diagonal,
    )
    let explicit_part = identity + gamma.mul_scalar((1.0 - theta) * k)
    explicit_part.set_first_row(1.0, 0.0)
    explicit_part.set_last_row(-1.0, 1.0)
    u = explicit_part.apply_to(u)
    u[steps] = u[steps - 1] + h
    u[0] = 0.0

    let implicit_time = expiry - (step + 1).to_double() * k
    let implicit_strategy = @math.exp(-q * implicit_time) *
      self.cont_strategy(implicit_time, average_start, expiry, q, r)
    set_vecer_diffusion(
      gamma, grid, implicit_strategy, sigma_squared, off_diagonal, diagonal,
    )
    let implicit_part = identity - gamma.mul_scalar(theta * k)
    implicit_part.set_first_row(1.0, 0.0)
    implicit_part.set_last_row(-1.0, 1.0)
    // The explicit solution becomes the right-hand side of the implicit step.
    u[0] = 0.0
    u[steps] = h
    u = implicit_part.solve_for(u)
  }

  let lower = @qlmath.down_rounding(0)
    .round((z_initial - self.z_min) / h)
    .to_int()
  // The upper grid endpoint is admissible and has no right neighbor.
  if lower >= steps {
    u[steps]
  } else {
    u[lower] + (u[lower + 1] - u[lower]) * (z_initial - grid[lower]) / h
  }
}

///|
fn set_vecer_diffusion(
  gamma : @tridiagonal.TridiagonalOperator,
  grid : @linear_algebra.QlArray,
  strategy : Double,
  sigma_squared : Double,
  off_diagonal : Double,
  diagonal : Double,
) -> Unit raise @base.QlError {
  for index in 1..<(grid.length() - 1) {
    let term = grid[index] - strategy
    let coefficient = 0.5 * sigma_squared * term * term
    gamma.set_mid_row(
      index,
      coefficient * off_diagonal,
      coefficient * diagonal,
      coefficient * off_diagonal,
    )
  }
}

///|
/// Replicating holding for the average. Protected in QuantLib.
pub fn ContinuousArithmeticAsianVecerEngine::cont_strategy(
  _self : Self,
  t : Double,
  average_start : Double,
  average_end : Double,
  dividend_rate : Double,
  risk_free_rate : Double,
) -> Double raise @base.QlError {
  let epsilon = 0.00001
  @base.ql_require(
    average_start <= average_end,
    "Average Start must be before Average End",
  )
  if (t - average_end).abs() < epsilon {
    return 0.0
  }
  let discount = @math.exp(dividend_rate * (t - average_end))
  let rate_difference = risk_free_rate - dividend_rate
  let duration = average_end - average_start
  if t < average_start {
    if rate_difference.abs() >= epsilon {
      discount *
      (1.0 - @math.exp((dividend_rate - risk_free_rate) * duration)) /
      (rate_difference * duration)
    } else {
      discount
    }
  } else if rate_difference.abs() >= epsilon {
    discount *
    (1.0 - @math.exp((dividend_rate - risk_free_rate) * (average_end - t))) /
    (rate_difference * duration)
  } else {
    discount * (average_end - t) / duration
  }
}

///|
pub impl @options.ContinuousAveragingAsianOptionEngine for ContinuousArithmeticAsianVecerEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for ContinuousArithmeticAsianVecerEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for ContinuousArithmeticAsianVecerEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @observe.Observable for ContinuousArithmeticAsianVecerEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}
