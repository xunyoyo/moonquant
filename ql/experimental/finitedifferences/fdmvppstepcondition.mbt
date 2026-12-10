// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmvppstepcondition.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmvppstepcondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011, 2012 Klaus Spanderen

///|
pub(all) struct FdmVPPStepConditionParams {
  mut heatRate : Double
  mut pMin : Double
  mut pMax : Double
  mut tMinUp : Int32
  mut tMinDown : Int32
  mut startUpFuel : Double
  mut startUpFixCost : Double
  mut fuelCostAddon : Double
}

///|
pub(all) struct FdmVPPStepConditionMesher {
  mut stateDirection : Int32
  mut mesher : &@grid.FdmMesher
}

///|
/// Shared protected state for VPP step-condition implementations.
pub struct FdmVPPStepConditionBase {
  heat_rate_ : Double
  p_min_ : Double
  p_max_ : Double
  t_min_up_ : Int32
  t_min_down_ : Int32
  start_up_fuel_ : Double
  start_up_fix_cost_ : Double
  fuel_cost_addon_ : Double
  state_direction_ : Int32
  n_states_ : Int32
  mesher_ : &@grid.FdmMesher
  gas_price_ : &@models.FdmInnerValueCalculator
  spark_spread_price_ : &@models.FdmInnerValueCalculator
  state_evolve_fcts_ : Array[((Double) -> Double raise)?]
}

///|
pub fn FdmVPPStepConditionBase::new(
  params : FdmVPPStepConditionParams,
  n_states : Int32,
  mesh : FdmVPPStepConditionMesher,
  gas_price : &@models.FdmInnerValueCalculator,
  spark_spread_price : &@models.FdmInnerValueCalculator,
) -> FdmVPPStepConditionBase raise @base.QlError {
  let dimensions = @grid.FdmMesher::layout(mesh.mesher).dim()
  @base.ql_require(
    mesh.stateDirection >= 0 && mesh.stateDirection < dimensions.length(),
    "state direction is outside mesher dimensions",
  )
  @base.ql_require(
    n_states == dimensions[mesh.stateDirection],
    "mesher does not fit to vpp arguments",
  )
  let functions : Array[((Double) -> Double raise)?] = Array::make(
    n_states,
    None,
  )
  let p_min = params.pMin
  let p_max = params.pMax
  let fuel_adjustment = params.heatRate * params.fuelCostAddon
  for i in 0..<n_states {
    let j = i % (2 * params.tMinUp + params.tMinDown)
    if j < params.tMinUp {
      functions[i] = Some(fn(spark) { p_min * (spark - fuel_adjustment) })
    } else if j < 2 * params.tMinUp {
      functions[i] = Some(fn(spark) { p_max * (spark - fuel_adjustment) })
    }
  }
  {
    heat_rate_: params.heatRate,
    p_min_: params.pMin,
    p_max_: params.pMax,
    t_min_up_: params.tMinUp,
    t_min_down_: params.tMinDown,
    start_up_fuel_: params.startUpFuel,
    start_up_fix_cost_: params.startUpFixCost,
    fuel_cost_addon_: params.fuelCostAddon,
    state_direction_: mesh.stateDirection,
    n_states_: n_states,
    mesher_: mesh.mesher,
    gas_price_: gas_price,
    spark_spread_price_: spark_spread_price,
    state_evolve_fcts_: functions,
  }
}

///|
pub fn FdmVPPStepConditionBase::n_states(
  self : FdmVPPStepConditionBase,
) -> Int32 {
  self.n_states_
}

///|
pub fn FdmVPPStepConditionBase::evolve_at_p_min(
  self : FdmVPPStepConditionBase,
  spark_spread : Double,
) -> Double {
  self.p_min_ * (spark_spread - self.heat_rate_ * self.fuel_cost_addon_)
}

///|
pub fn FdmVPPStepConditionBase::evolve_at_p_max(
  self : FdmVPPStepConditionBase,
  spark_spread : Double,
) -> Double {
  self.p_max_ * (spark_spread - self.heat_rate_ * self.fuel_cost_addon_)
}

///|
pub fn FdmVPPStepConditionBase::evolve(
  self : FdmVPPStepConditionBase,
  iter : @grid.FdmLinearOpIterator,
  t : Double,
) -> Double raise {
  let state = @grid.FdmLinearOpIterator::coordinates(iter)[self.state_direction_]
  match self.state_evolve_fcts_[state] {
    None => 0.0
    Some(evolve) =>
      evolve(
        @models.FdmInnerValueCalculator::innerValue(
          self.spark_spread_price_,
          iter,
          t,
        ),
      )
  }
}

///|
pub(open) trait FdmVPPStepCondition {
  fn base(Self) -> FdmVPPStepConditionBase
  fn nStates(Self) -> Int32 = _
  fn applyTo(Self, @linear_algebra.QlArray, Double) -> Unit raise = _
  fn as_step_condition(Self) -> @legacy.StepCondition[@linear_algebra.QlArray] = _
  fn maxValue(Self, @linear_algebra.QlArray) -> Double raise
  fn changeState(Self, Double, @linear_algebra.QlArray, Double) -> @linear_algebra.QlArray raise
}

///|
impl FdmVPPStepCondition with fn nStates(self) {
  self.base().n_states()
}

///|
impl FdmVPPStepCondition with fn as_step_condition(self) {
  @legacy.StepCondition::new(fn(values, t) raise { self.applyTo(values, t) })
}

///|
impl FdmVPPStepCondition with fn applyTo(self, values, t) raise {
  let base = self.base()
  let layout = @grid.FdmMesher::layout(base.mesher_)
  let dimensions = layout.dim()
  let n_states = dimensions[base.state_direction_]
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let index = @grid.FdmLinearOpIterator::index(iter)
    values[index] = values[index] + base.evolve(iter, t)
    @grid.FdmLinearOpIterator::next(iter)
  }
  let iter = layout.begin()
  while iter != end {
    if @grid.FdmLinearOpIterator::coordinates(iter)[base.state_direction_] == 0 {
      let states = @linear_algebra.QlArray::new(n_states)
      for i in 0..<n_states {
        states[i] = values[@grid.FdmLinearOpLayout::neighbourhood(
            layout,
            iter,
            base.state_direction_,
            i,
          )]
      }
      let gas_price = @models.FdmInnerValueCalculator::innerValue(
        base.gas_price_,
        iter,
        t,
      )
      let changed = FdmVPPStepCondition::changeState(self, gas_price, states, t)
      for i in 0..<n_states {
        values[@grid.FdmLinearOpLayout::neighbourhood(
          layout,
          iter,
          base.state_direction_,
          i,
        )] = changed[i]
      }
    }
    @grid.FdmLinearOpIterator::next(iter)
  }
}

///|
