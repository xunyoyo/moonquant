// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleklugeextouvppengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdsimpleklugeextouvppengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011, 2012 Klaus Spanderen

///|
/// Finite-difference engine for simple virtual power plant swing options.
pub struct FdSimpleKlugeExtOUVPPEngine {
  priv engine : @valuation.GenericEngine[
    VanillaVPPOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  priv process : @experimental_processes.KlugeExtOUProcess
  priv r_ts : &@yield.YieldTermStructure
  priv fuel_shape : Shape?
  priv power_shape : Shape?
  priv fuel_cost_addon : Double
  priv t_grid : Int32
  priv x_grid : Int32
  priv y_grid : Int32
  priv g_grid : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
pub fn FdSimpleKlugeExtOUVPPEngine::new(
  process : @experimental_processes.KlugeExtOUProcess,
  r_ts : &@yield.YieldTermStructure,
  fuel_shape : Shape?,
  power_shape : Shape?,
  fuel_cost_addon : Double,
  t_grid~ : Int32 = 1,
  x_grid~ : Int32 = 50,
  y_grid~ : Int32 = 10,
  g_grid~ : Int32 = 20,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
) -> Self {
  {
    engine: @valuation.GenericEngine::new(
      VanillaVPPOptionArguments::new(),
      @instruments.MultiAssetOptionResults::new(),
    ),
    process,
    r_ts,
    fuel_shape,
    power_shape,
    fuel_cost_addon,
    t_grid,
    x_grid,
    y_grid,
    g_grid,
    scheme_desc,
  }
}

///|
pub fn FdSimpleKlugeExtOUVPPEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  // The source casts the current exercise to SwingExercise (D0396, K0056).
  let swing_exercise = arguments.base_arguments_.exercise.bind(
    @options.as_swing_exercise,
  )
  @base.ql_require(swing_exercise is Some(_), "Swing exercise supported only")
  let factory = FdmVPPStepConditionFactory::new(arguments)
  let day_counter = @curvebase.TermStructure::day_counter(self.r_ts)
  let reference_date = @curvebase.TermStructure::reference_date(self.r_ts)
  let times = swing_exercise
    .unwrap()
    .exercise_times(day_counter, reference_date)
  guard times.last() is Some(maturity) else {
    @base.ql_fail("no exercise date given")
  }
  let meshers = kluge_ext_ou_meshers(
    self.process,
    maturity,
    self.x_grid,
    self.y_grid,
    self.g_grid,
    jump_epsilon=1.0e-3,
  )
  let exercise_mesher = factory.stateMesher()
  meshers.push(exercise_mesher)
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::new(meshers)
  let zero_strike_call = @instruments.PlainVanillaPayoff::new(Call, 0.0)
  let fuel_price = FdmExpExtOUInnerValueCalculator::new(
    zero_strike_call,
    mesher,
    shape?=self.fuel_shape,
    direction=2,
  )
  let power_price = FdmExtOUJumpModelInnerValue::new(
    zero_strike_call,
    mesher,
    shape?=self.power_shape,
  )
  let basket_payoff = arguments.base_arguments_.payoff.bind(
    @options.as_basket_payoff,
  )
  @base.ql_require(basket_payoff is Some(_), "basket payoff expected")
  // The spark spread evaluates the basket at the power and fuel prices.
  let spark_spread = FdmSpreadPayoffInnerValue::new(
    basket_payoff.unwrap(),
    power_price,
    fuel_price,
  )
  let mesh : FdmVPPStepConditionMesher = { stateDirection: 3, mesher, }
  let step_condition = factory.build(
    mesh,
    self.fuel_cost_addon,
    fuel_price,
    spark_spread,
  )
  let conditions = @models.FdmStepConditionComposite::new([times], [
    step_condition.as_step_condition(),
  ])
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    @models.FdmZeroInnerValue::new(),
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
  let point = @processes.StochasticProcess::initial_values(self.process)
    .iter()
    .to_array()
  point.push(0.0)
  let count = exercise_mesher.size()
  let tolerance = 1.0e-8
  let min_state = exercise_mesher.location(0)
  let max_state = exercise_mesher.location(count - 1)
  let values = @linear_algebra.QlArray::new(count)
  for index in 0..<count {
    point[3] = (min_state + tolerance).max(
      exercise_mesher.location(index).min(max_state - tolerance),
    )
    values[index] = solver.valueAt(point)
  }
  let value = step_condition.maxValue(values)
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for FdSimpleKlugeExtOUVPPEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleKlugeExtOUVPPEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdSimpleKlugeExtOUVPPEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl VanillaVPPOptionEngine for FdSimpleKlugeExtOUVPPEngine with fn core(
  self,
) {
  self.engine
}
