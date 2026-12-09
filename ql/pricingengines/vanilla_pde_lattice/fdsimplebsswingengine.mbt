// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdsimplebsswingengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdsimplebsswingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Finite-difference engine for simple Black-Scholes swing options.
pub struct FdSimpleBSSwingEngine {
  priv engine : @valuation.GenericEngine[
    @options.VanillaSwingOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv t_grid : Int32
  priv x_grid : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
/// Creates an engine for Bermudan swing options.
pub fn FdSimpleBSSwingEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 100,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdSimpleBSSwingEngine {
  let engine = @valuation.GenericEngine::new(
    @options.VanillaSwingOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  { engine, process, t_grid, x_grid, scheme_desc, }
}

///|
/// Prices a Bermudan swing option and publishes its value and Greeks.
pub fn FdSimpleBSSwingEngine::calculate(
  self : FdSimpleBSSwingEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.Bermudan,
    "Bermudan exercise supported only",
  )
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("Strike type payoff expected")
  }
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(exercise),
  )
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let equity_mesher = @models.FdmBlackScholesMesher::new(
    self.x_grid,
    self.process,
    maturity,
    strike,
  )
  let max_rights = arguments.max_exercise_rights.unwrap_or(0)
  let exercise_mesher = @grid.Uniform1dMesher::new(
    0.0,
    max_rights.to_double(),
    max_rights + 1,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    equity_mesher, exercise_mesher,
  )
  let calculator = @models.FdmZeroInnerValue::new()
  let exercise_times = []
  for date in @valuation.Exercise::dates(exercise) {
    let time = @processes.StochasticProcess1D::time(self.process, date)
    @base.ql_require(time >= 0.0, "exercise dates must not contain past date")
    exercise_times.push(time)
  }
  let exercise_calculator = @models.FdmLogInnerValue::new(payoff, mesher, 0)
  let condition = @models.FdmSimpleSwingCondition::new(
    exercise_times,
    mesher,
    exercise_calculator,
    1,
    min_exercises=arguments.min_exercise_rights.unwrap_or(0),
  )
  let conditions = @models.FdmStepConditionComposite::new([exercise_times][:], [
    condition.as_step_condition(),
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
  let process_handle = @observe.Handle::new(fn(
    process : @equity.GeneralizedBlackScholesProcess,
  ) {
    @observe.Observable::node(process)
  })
  process_handle.link_to(Some(self.process))
  let solver = @solvers.FdmSimple2dBSSolver::new(
    process_handle,
    strike,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  let spot = @processes.StochasticProcess1D::x0(self.process)
  results.instrument_results.set_values(value=solver.valueAt(spot, 1.0))
  results.greeks.set_delta(Some(solver.deltaAt(spot, 1.0, spot * 0.01)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot, 1.0, spot * 0.01)))
  let theta = solver.thetaAt(spot, 1.0)
  results.greeks.set_theta(
    if @base.is_null(theta) {
      None
    } else {
      Some(theta)
    },
  )
}

///|
pub impl @observe.Observable for FdSimpleBSSwingEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleBSSwingEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleBSSwingEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.VanillaSwingOptionEngine for FdSimpleBSSwingEngine with fn core(
  self,
) {
  self.engine
}
