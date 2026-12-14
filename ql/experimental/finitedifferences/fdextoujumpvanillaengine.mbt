// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdextoujumpvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdextoujumpvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference engine for vanilla options under an extended OU jump process.
pub struct FdExtOUJumpVanillaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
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
pub fn FdExtOUJumpVanillaEngine::new(
  process : @experimental_processes.ExtOUWithJumpsProcess,
  r_ts : &@yield.YieldTermStructure,
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 200,
  y_grid~ : Int32 = 50,
  shape? : Shape,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdExtOUJumpVanillaEngine {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  { engine, process, r_ts, t_grid, x_grid, y_grid, shape, scheme_desc, }
}

///|
pub fn FdExtOUJumpVanillaEngine::calculate(
  self : FdExtOUJumpVanillaEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("option arguments have no payoff")
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("option arguments have no exercise")
  }
  let day_counter = @curvebase.TermStructure::day_counter(self.r_ts)
  let reference_date = @curvebase.TermStructure::reference_date(self.r_ts)
  let maturity = @time.DayCounter::year_fraction(
    day_counter,
    reference_date,
    @valuation.Exercise::last_date(exercise),
  )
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
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    x_mesher, y_mesher,
  )
  let calculator : &@models.FdmInnerValueCalculator = FdmExtOUJumpModelInnerValue::new(
    payoff,
    mesher,
    shape?=self.shape,
  )
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    reference_date,
    day_counter,
  )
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
  let solver = FdmExtOUJumpSolver::new(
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
    ),
  )
}

///|
pub impl @observe.Observable for FdExtOUJumpVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdExtOUJumpVanillaEngine with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(self.engine.get_results())
}

///|
pub impl @valuation.AbstractPricingEngine for FdExtOUJumpVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdExtOUJumpVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for FdExtOUJumpVanillaEngine with fn core(
  self,
) {
  self.engine
}
