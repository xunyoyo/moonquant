// Ported from QuantLib v1.44 ql/pricingengines/asian/fdblackscholesasianengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/asian/fdblackscholesasianengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ralph Schreyer

///|
pub struct FdBlackScholesAsianEngine {
  priv engine : @valuation.GenericEngine[
    @options.DiscreteAveragingAsianOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv t_grid : Int32
  priv x_grid : Int32
  priv a_grid : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdBlackScholesAsianEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  a_grid~ : Int32 = 50,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdBlackScholesAsianEngine {
  let engine = @valuation.GenericEngine::new(
    @options.DiscreteAveragingAsianOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  { engine, process, t_grid, x_grid, a_grid, scheme_desc, }
}

///|
pub fn FdBlackScholesAsianEngine::calculate(
  self : FdBlackScholesAsianEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = asian_exercise(arguments.exercise)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "European exercise supported only",
  )
  @base.ql_require(
    arguments.average_type == Some(@instruments.Arithmetic),
    "Arithmetic averaging supported only",
  )
  let accumulator = asian_accumulator(arguments.running_accumulator)
  let past_fixings = asian_past_fixings(arguments.past_fixings)
  @base.ql_require(
    accumulator == 0.0 || past_fixings > 0,
    "Running average requires at least one past fixing",
  )
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("non-striked payoff given")
  }

  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    exercise.last_date(),
  )
  let strike = payoff.strike()
  let equity_mesher = @models.FdmBlackScholesMesher::new(
    self.x_grid,
    self.process,
    maturity,
    strike,
  )
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let average = if accumulator == 0.0 {
    spot
  } else {
    accumulator / past_fixings.to_double()
  }
  let normal_quantile = @distributions.InverseCumulativeNormal::standard_value(
    1.0 - 0.0001,
  )
  let volatility = self.process
    .black_volatility()
    .get()
    .black_vol_time(maturity, strike)
  let radius = volatility * maturity.sqrt() * normal_quantile
  let log_average = @math.ln(average)
  let log_spot = @math.ln(spot)
  let x_min = @cmp.minimum(log_average - 0.25 * radius, log_spot - 1.5 * radius)
  let x_max = @cmp.maximum(log_average + 0.25 * radius, log_spot + 1.5 * radius)
  let average_mesher = @models.FdmBlackScholesMesher::new(
    self.a_grid,
    self.process,
    maturity,
    strike,
    x_min_constraint=x_min,
    x_max_constraint=x_max,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    equity_mesher, average_mesher,
  )
  let calculator = @models.FdmLogInnerValue::new(payoff, mesher, 1)
  let average_times : Array[Double] = []
  for date in arguments.fixing_dates {
    let time = @processes.StochasticProcess1D::time(self.process, date)
    @base.ql_require(time >= 0.0, "Fixing dates must not contain past date")
    average_times.push(time)
  }
  let average_condition = @models.FdmArithmeticAverageCondition::new(
    average_times[:],
    accumulator,
    past_fixings.reinterpret_as_uint(),
    mesher,
    0,
  )
  let stopping_times = [average_times]
  let conditions = @models.FdmStepConditionComposite::new(stopping_times[:], [
    average_condition.as_step_condition(),
  ])
  let solver_desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    0,
  )
  let process = @observe.Handle::new(fn(
    process : @equity.GeneralizedBlackScholesProcess,
  ) {
    @observe.Observable::node(process)
  })
  process.link_to(Some(self.process))
  let solver = @solvers.FdmSimple2dBSSolver::new(
    process,
    strike,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  results.instrument_results.set_values(value=solver.valueAt(spot, average))
  results.greeks.set_delta(Some(solver.deltaAt(spot, average, spot * 0.01)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot, average, spot * 0.01)))
}

///|
pub impl @observe.Observable for FdBlackScholesAsianEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesAsianEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesAsianEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.DiscreteAveragingAsianOptionEngine for FdBlackScholesAsianEngine with fn core(
  self,
) {
  self.engine
}
