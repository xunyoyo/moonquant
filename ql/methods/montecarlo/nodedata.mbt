// Ported from QuantLib v1.44 ql/methods/montecarlo/nodedata.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
/// Cash-flow and regression values associated with one exercise node.
pub struct NodeData {
  mut exercise_value : Double
  mut cumulated_cash_flows : Double
  mut values : Array[Double]
  mut control_value : Double
  mut is_valid : Bool
}

///|
/// Sets the exercise value.
pub fn NodeData::set_exercise_value(self : NodeData, value : Double) -> Unit {
  self.exercise_value = value
}

///|
/// Sets the cumulated cash flows.
pub fn NodeData::set_cumulated_cash_flows(
  self : NodeData,
  value : Double,
) -> Unit {
  self.cumulated_cash_flows = value
}

///|
/// Replaces the regression values with an owned copy.
pub fn NodeData::set_values(self : NodeData, values : Array[Double]) -> Unit {
  self.values = values.copy()
}

///|
/// Sets the control value.
pub fn NodeData::set_control_value(self : NodeData, value : Double) -> Unit {
  self.control_value = value
}

///|
/// Sets whether this node is valid.
pub fn NodeData::set_is_valid(self : NodeData, is_valid : Bool) -> Unit {
  self.is_valid = is_valid
}

///|
/// Creates node data with the supplied values.
pub fn NodeData::new(
  exercise_value : Double,
  cumulated_cash_flows : Double,
  values : Array[Double],
  control_value : Double,
  is_valid : Bool,
) -> NodeData {
  {
    exercise_value,
    cumulated_cash_flows,
    values: values.copy(),
    control_value,
    is_valid,
  }
}
