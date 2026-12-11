// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmvppstartlimitstepcondition.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmvppstartlimitstepcondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011, 2012 Klaus Spanderen

///|
pub struct FdmVPPStartLimitStepCondition {
  base_ : FdmVPPStepConditionBase
  n_starts_ : Int32
}

///|
pub fn FdmVPPStartLimitStepCondition::new(
  params : FdmVPPStepConditionParams,
  n_starts : Int32,
  mesh : FdmVPPStepConditionMesher,
  gas_price : &@models.FdmInnerValueCalculator,
  spark_spread_price : &@models.FdmInnerValueCalculator,
) -> FdmVPPStartLimitStepCondition raise @base.QlError {
  let n_states = FdmVPPStartLimitStepCondition::nStates(
    params.tMinUp,
    params.tMinDown,
    n_starts,
  )
  let base = FdmVPPStepConditionBase::new(
    params, n_states, mesh, gas_price, spark_spread_price,
  )
  @base.ql_require(
    params.tMinUp > 0,
    "minimum up time must be greater than one",
  )
  @base.ql_require(
    params.tMinDown > 0,
    "minimum down time must be greater than one",
  )
  { base_: base, n_starts_: n_starts, }
}

///|
pub fn FdmVPPStartLimitStepCondition::nStates(
  t_min_up : Int32,
  t_min_down : Int32,
  n_starts : Int32,
) -> Int32 {
  (2 * t_min_up + t_min_down) *
  (if n_starts == @base.null() { 1 } else { n_starts + 1 })
}

///|
pub impl FdmVPPStepCondition for FdmVPPStartLimitStepCondition with fn base(
  self,
) {
  self.base_
}

///|
pub impl FdmVPPStepCondition for FdmVPPStartLimitStepCondition with fn maxValue(
  _,
  states,
) raise {
  states
  .iter()
  .fold(init=states[0], fn(max_value, value) {
    if max_value < value {
      value
    } else {
      max_value
    }
  })
}

///|
pub impl FdmVPPStepCondition for FdmVPPStartLimitStepCondition with fn changeState(
  self,
  gas_price,
  state,
  _,
) raise {
  let base = self.base_
  let start_up_cost = base.start_up_fix_cost_ +
    (gas_price + base.fuel_cost_addon_) * base.start_up_fuel_
  let ret_val = @linear_algebra.QlArray::new(state.length())
  let states_per_start = 2 * base.t_min_up_ + base.t_min_down_
  for i in 0..<base.n_states_ {
    let j = i % states_per_start
    if j < base.t_min_up_ - 1 {
      ret_val[i] = if state[i + 1] < state[base.t_min_up_ + i + 1] {
        state[base.t_min_up_ + i + 1]
      } else {
        state[i + 1]
      }
    } else if j == base.t_min_up_ - 1 {
      let continuation = if state[i + base.t_min_up_ + 1] < state[i] {
        state[i]
      } else {
        state[i + base.t_min_up_ + 1]
      }
      ret_val[i] = if continuation < state[i + base.t_min_up_] {
        state[i + base.t_min_up_]
      } else {
        continuation
      }
    } else if j < 2 * base.t_min_up_ {
      ret_val[i] = ret_val[i - base.t_min_up_]
    } else if j < 2 * base.t_min_up_ + base.t_min_down_ - 1 {
      ret_val[i] = state[i + 1]
    } else if self.n_starts_ == @base.null() {
      let start_value = if state[0] < state[base.t_min_up_] {
        state[base.t_min_up_]
      } else {
        state[0]
      }
      let with_start = start_value - start_up_cost
      ret_val[i] = if state[i] < with_start { with_start } else { state[i] }
    } else if i >= states_per_start {
      let start_one = state[i + 1 - 2 * states_per_start]
      let start_two = state[i + 1 - 2 * states_per_start + base.t_min_up_]
      let start_value = if start_one < start_two {
        start_two
      } else {
        start_one
      }
      let with_start = start_value - start_up_cost
      ret_val[i] = if state[i] < with_start { with_start } else { state[i] }
    } else {
      ret_val[i] = state[i]
    }
  }
  ret_val
}
