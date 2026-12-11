// Ported from QuantLib v1.44 ql/experimental/mcbasket/adaptedpathpayoff.hpp.
// Ported from QuantLib v1.44 ql/experimental/mcbasket/adaptedpathpayoff.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Andrea Odetti

///|
/// Data exposed while evaluating an adapted path payoff.
pub struct ValuationData {
  priv path : @linear_algebra.Matrix
  priv forward_term_structures : Array[
    @observe.Handle[&@yield.YieldTermStructure],
  ]
  priv payments : @linear_algebra.QlArray
  priv exercises : @linear_algebra.QlArray
  priv states : Array[@linear_algebra.QlArray]
  priv mut maximum_time_read : Int32
}

///|
fn ValuationData::new(
  path : @linear_algebra.Matrix,
  forward_term_structures : Array[@observe.Handle[&@yield.YieldTermStructure]],
  payments : @linear_algebra.QlArray,
  exercises : @linear_algebra.QlArray,
  states : Array[@linear_algebra.QlArray],
) -> ValuationData {
  {
    path,
    forward_term_structures,
    payments,
    exercises,
    states,
    maximum_time_read: 0,
  }
}

///|
pub fn ValuationData::number_of_times(self : ValuationData) -> Int32 {
  self.path.columns()
}

///|
pub fn ValuationData::number_of_assets(self : ValuationData) -> Int32 {
  self.path.rows()
}

///|
pub fn ValuationData::get_asset_value(
  self : ValuationData,
  time : Int32,
  asset : Int32,
) -> Double {
  self.maximum_time_read = if self.maximum_time_read > time {
    self.maximum_time_read
  } else {
    time
  }
  self.path[(asset, time)]
}

///|
pub fn ValuationData::get_yield_term_structure(
  self : ValuationData,
  time : Int32,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.maximum_time_read = if self.maximum_time_read > time {
    self.maximum_time_read
  } else {
    time
  }
  self.forward_term_structures[time]
}

///|
pub fn ValuationData::set_payoff_value(
  self : ValuationData,
  time : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    time >= self.maximum_time_read,
    "not adapted payoff: looking into the future",
  )
  self.payments.set_checked(time, value)
}

///|
pub fn ValuationData::set_exercise_data(
  self : ValuationData,
  time : Int32,
  exercise : Double,
  state : @ref.Ref[@linear_algebra.QlArray],
) -> Unit raise @base.QlError {
  @base.ql_require(
    time >= self.maximum_time_read,
    "not adapted payoff: looking into the future",
  )
  if !self.exercises.is_empty() {
    self.exercises.set_checked(time, exercise)
  }
  if self.states.length() > 0 {
    @base.ql_require(
      time >= 0 && time < self.states.length(),
      "index out of range",
    )
    let previous_state = self.states[time]
    self.states[time] = state.val
    state.val = previous_state
  }
}

///|
/// Adapted payoff base contract. `operator` is the C++ protected pure virtual
/// hook. Implement PathPayoff::value by delegating to
/// AdaptedPathPayoff::value_adapted to use the base payoff calculation.
pub(open) trait AdaptedPathPayoff: PathPayoff {
  fn operator(Self, ValuationData) -> Unit raise
  fn value_adapted(
    Self,
    @linear_algebra.Matrix,
    Array[@observe.Handle[&@yield.YieldTermStructure]],
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    Array[@linear_algebra.QlArray],
  ) -> Unit raise = _
}

///|
impl AdaptedPathPayoff with fn value_adapted(
  self,
  path,
  forward_term_structures,
  payments,
  exercises,
  states,
) raise {
  let data = ValuationData::new(
    path, forward_term_structures, payments, exercises, states,
  )
  self.operator(data)
}
