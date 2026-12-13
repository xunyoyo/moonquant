// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleextoujumpswingengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleextoujumpswingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference engine for simple swing options under an extended OU jump process.
pub struct FdSimpleExtOUJumpSwingEngine {
  priv engine : @valuation.GenericEngine[
    @options.VanillaSwingOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @experimental_processes.ExtOUWithJumpsProcess
  priv r_ts : &@yield.YieldTermStructure
  priv t_grid : Int32
  priv x_grid : Int32
  priv y_grid : Int32
  priv shape : Shape?
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdSimpleExtOUJumpSwingEngine::new(
  process : @experimental_processes.ExtOUWithJumpsProcess,
  r_ts : &@yield.YieldTermStructure,
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 200,
  y_grid~ : Int32 = 50,
  shape? : Shape,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdSimpleExtOUJumpSwingEngine {
  let engine = @valuation.GenericEngine::new(
    @options.VanillaSwingOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  { engine, process, r_ts, t_grid, x_grid, y_grid, shape, scheme_desc, }
}

///|
pub fn FdSimpleExtOUJumpSwingEngine::calculate(
  self : FdSimpleExtOUJumpSwingEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  @base.ql_require(
    arguments.exercise is Some(_),
    "Swing exercise supported only",
  )
  let exercise = arguments.exercise.unwrap()
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("no payoff given")
  }
  let day_counter = @curvebase.TermStructure::day_counter(self.r_ts)
  let reference_date = @curvebase.TermStructure::reference_date(self.r_ts)
  let exercise_times = exercise.exercise_times(day_counter, reference_date)
  @base.ql_require(!exercise_times.is_empty(), "swing exercise has no dates")
  let maturity = exercise_times[exercise_times.length() - 1]
  let ou_process = self.process.get_extended_ornstein_uhlenbeck_process()
  let x_mesher : &@grid.Fdm1dMesher = @grid.FdmSimpleProcess1dMesher::new(
    self.x_grid,
    ou_process,
    maturity,
  )
  let y_mesher : &@grid.Fdm1dMesher = @grid.ExponentialJump1dMesher::new(
    self.y_grid,
    self.process.beta(),
    self.process.jump_intensity(),
    self.process.eta(),
  )
  let max_rights = match arguments.max_exercise_rights {
    Some(rights) => rights
    None => @base.ql_fail("no maximum exercise rights given")
  }
  let exercise_mesher : &@grid.Fdm1dMesher = @grid.Uniform1dMesher::new(
    0.0,
    max_rights.to_double(),
    max_rights + 1,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::three(
    x_mesher, y_mesher, exercise_mesher,
  )
  let calculator = @models.FdmZeroInnerValue::new()
  let exercise_calculator : &@models.FdmInnerValueCalculator = FdmExtOUJumpModelInnerValue::new(
    payoff,
    mesher,
    shape?=self.shape,
  )
  let min_rights = match arguments.min_exercise_rights {
    Some(rights) => rights
    None => 0
  }
  let condition = @models.FdmSimpleSwingCondition::new(
    exercise_times,
    mesher,
    exercise_calculator,
    2,
    min_exercises=min_rights,
  )
  let conditions = @models.FdmStepConditionComposite::new([exercise_times], [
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
  let process_handle = @observe.Handle::new(p => @observe.Observable::node(p))
  process_handle.link_to(Some(self.process))
  let solver = FdmSimple3dExtOUJumpSolver::new(
    process_handle,
    self.r_ts,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  let initial_values = @processes.StochasticProcess::initial_values(
    self.process,
  )
  results.instrument_results.set_values(
    value=solver.valueAt(
      initial_values.get_checked(0),
      initial_values.get_checked(1),
      0.0,
    ),
  )
}

///|
pub impl @observe.Observable for FdSimpleExtOUJumpSwingEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleExtOUJumpSwingEngine with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.engine.get_results())
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleExtOUJumpSwingEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.VanillaSwingOptionEngine for FdSimpleExtOUJumpSwingEngine with fn core(
  self,
) {
  self.engine
}
