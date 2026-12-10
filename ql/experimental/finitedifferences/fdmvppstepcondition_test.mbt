///|
struct IdentityTransition {
  state : FdmVPPStepConditionBase
}

///|
impl FdmVPPStepCondition for IdentityTransition with fn base(self) {
  self.state
}

///|
impl FdmVPPStepCondition for IdentityTransition with fn maxValue(_, states) {
  states.iter().fold(init=states[0], fn(a, b) { if a < b { b } else { a } })
}

///|
impl FdmVPPStepCondition for IdentityTransition with fn changeState(
  _,
  _,
  states,
  _,
) {
  states
}

///|
test "VPP step condition uses construction-time parameters when rolled back" {
  let axis = @grid.Uniform1dMesher::new(0.0, 2.0, 3)
  let mesh : FdmVPPStepConditionMesher = {
    stateDirection: 0,
    mesher: @grid.FdmMesherComposite::one(axis),
  }
  let params : FdmVPPStepConditionParams = {
    heatRate: 2.0,
    pMin: 3.0,
    pMax: 6.0,
    tMinUp: 1,
    tMinDown: 1,
    startUpFuel: 0.0,
    startUpFixCost: 0.0,
    fuelCostAddon: 1.0,
  }
  let zero = @models.FdmZeroInnerValue::new()
  let step : &FdmVPPStepCondition = IdentityTransition::{
    state: FdmVPPStepConditionBase::new(params, 3, mesh, zero, zero),
  }
  params.pMin = 1.0
  params.pMax = 1.0
  params.fuelCostAddon = 0.0
  assert_eq(step.nStates(), 3)
  let values = @linear_algebra.QlArray::new(3, fill=15.0)
  step.as_step_condition().apply_to(values, 0.5)
  assert_eq(values[0], 9.0)
  assert_eq(values[1], 3.0)
  assert_eq(values[2], 15.0)
}
