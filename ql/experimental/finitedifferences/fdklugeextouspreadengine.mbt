// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdklugeextouspreadengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdklugeextouspreadengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
pub type GasShape = Shape

///|
pub type PowerShape = Shape

///|
/// Finite-difference engine for power-gas basket options.
pub struct FdKlugeExtOUSpreadEngine {
  priv engine : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  priv process : @experimental_processes.KlugeExtOUProcess
  priv r_ts : &@yield.YieldTermStructure
  priv t_grid : Int32
  priv x_grid : Int32
  priv y_grid : Int32
  priv u_grid : Int32
  priv gas_shape : GasShape?
  priv power_shape : PowerShape?
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdKlugeExtOUSpreadEngine::new(
  process : @experimental_processes.KlugeExtOUProcess,
  r_ts : &@yield.YieldTermStructure,
  t_grid~ : Int32 = 25,
  x_grid~ : Int32 = 50,
  y_grid~ : Int32 = 10,
  u_grid~ : Int32 = 25,
  gas_shape? : GasShape,
  power_shape? : PowerShape,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> Self {
  {
    engine: @valuation.GenericEngine::new(
      @options.BasketOptionArguments::new(),
      @instruments.MultiAssetOptionResults::new(),
    ),
    process,
    r_ts,
    t_grid,
    x_grid,
    y_grid,
    u_grid,
    gas_shape,
    power_shape,
    scheme_desc,
  }
}

///|
fn kluge_ext_ou_meshers(
  process : @experimental_processes.KlugeExtOUProcess,
  maturity : Double,
  x_grid : Int32,
  y_grid : Int32,
  gas_grid : Int32,
  jump_epsilon? : Double,
) -> Array[&@grid.Fdm1dMesher] raise @base.QlError {
  let kluge = process.get_kluge_process()
  let power_ou = kluge.get_extended_ornstein_uhlenbeck_process()
  [
    @grid.FdmSimpleProcess1dMesher::new(x_grid, power_ou, maturity),
    @grid.ExponentialJump1dMesher::new(
      y_grid,
      kluge.beta(),
      kluge.jump_intensity(),
      kluge.eta(),
      epsilon?=jump_epsilon,
    ),
    @grid.FdmSimpleProcess1dMesher::new(
      gas_grid,
      process.get_ext_ou_process(),
      maturity,
    ),
  ]
}

///|
pub fn FdKlugeExtOUSpreadEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  let day_counter = @curvebase.TermStructure::day_counter(self.r_ts)
  let reference_date = @curvebase.TermStructure::reference_date(self.r_ts)
  let maturity = day_counter.year_fraction(reference_date, exercise.last_date())
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::new(
    kluge_ext_ou_meshers(
      self.process,
      maturity,
      self.x_grid,
      self.y_grid,
      self.u_grid,
    ),
  )
  @base.ql_require(arguments.payoff is Some(_), " basket payoff expected")
  let payoff = arguments.payoff.unwrap()
  let zero_strike_call = @instruments.PlainVanillaPayoff::new(Call, 0.0)
  let gas_price = FdmExpExtOUInnerValueCalculator::new(
    zero_strike_call,
    mesher,
    shape?=self.gas_shape,
    direction=2,
  )
  let power_price = FdmExtOUJumpModelInnerValue::new(
    zero_strike_call,
    mesher,
    shape?=self.power_shape,
  )
  let calculator = FdmSpreadPayoffInnerValue::new(
    payoff, power_price, gas_price,
  )
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    reference_date,
    day_counter,
  )
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    0,
  )
  let handle = @observe.Handle::new(p => @observe.Observable::node(p))
  handle.link_to(Some(self.process))
  let solver = FdmKlugeExtOUSolver::new(
    handle,
    self.r_ts,
    desc,
    scheme_desc=self.scheme_desc,
  )
  let initial = @processes.StochasticProcess::initial_values(self.process)
  let value = solver.valueAt(initial.iter().to_array())
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for FdKlugeExtOUSpreadEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdKlugeExtOUSpreadEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdKlugeExtOUSpreadEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
/// K0035 binds the basket payoff and results through the typed engine family.
pub impl @options.BasketOptionEngine for FdKlugeExtOUSpreadEngine with fn core(
  self,
) {
  self.engine
}
