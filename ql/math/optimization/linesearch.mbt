// Ported from QuantLib v1.44 ql/math/optimization/linesearch.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/linesearch.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré

///|
/// Mutable state shared by implementations of the abstract line search (K0016).
pub struct LineSearchBase {
  priv mut search_direction : @linear_algebra.QlArray
  priv mut last_x : @linear_algebra.QlArray
  priv mut last_gradient : @linear_algebra.QlArray
  priv mut last_function_value : Double
  priv mut last_gradient_norm2 : Double
  priv mut succeed : Bool
}

///|
/// Read-only array accessors return copies of the base state (K0033).
pub(open) trait LineSearch {
  fn base(Self) -> LineSearchBase
  fn search(Self, Problem, @ref.Ref[Type], EndCriteria, Double) -> Double raise
  fn last_x(Self) -> @linear_algebra.QlArray = _
  fn last_function_value(Self) -> Double = _
  fn last_gradient(Self) -> @linear_algebra.QlArray = _
  fn last_gradient_norm2(Self) -> Double = _
  // The non-const C++ overload returns writable state.
  fn search_direction(Self) -> @linear_algebra.QlArray = _
  fn search_direction_copy(Self) -> @linear_algebra.QlArray = _
  fn update(
    Self,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
    Double,
    Constraint,
  ) -> Double raise = _
  fn succeed(Self) -> Bool = _
}

///|
impl LineSearch with fn last_x(self) {
  self.base().last_x.copy()
}

///|
impl LineSearch with fn last_function_value(self) {
  self.base().last_function_value
}

///|
impl LineSearch with fn last_gradient(self) {
  self.base().last_gradient.copy()
}

///|
impl LineSearch with fn last_gradient_norm2(self) {
  self.base().last_gradient_norm2
}

///|
impl LineSearch with fn search_direction(self) {
  self.base().search_direction
}

///|
impl LineSearch with fn search_direction_copy(self) {
  self.base().search_direction.copy()
}

///|
impl LineSearch with fn update(self, params, direction, beta, constraint) {
  LineSearchBase::update(self.base(), params, direction, beta, constraint)
}

///|
impl LineSearch with fn succeed(self) {
  self.base().succeed
}

///|
pub fn LineSearchBase::new(
  _initial_step~ : Double = 0.0,
) -> LineSearchBase raise {
  {
    search_direction: @linear_algebra.QlArray::new(0),
    last_x: @linear_algebra.QlArray::new(0),
    last_gradient: @linear_algebra.QlArray::new(0),
    last_function_value: 0.0,
    last_gradient_norm2: 0.0,
    succeed: true,
  }
}

///|
/// Writes the search direction, which is protected in C++ (K0016).
pub fn LineSearchBase::set_search_direction(
  self : LineSearchBase,
  direction : @linear_algebra.QlArray,
) -> Unit {
  self.search_direction = direction.copy()
}

///|
/// Writes the result fields, which are protected in C++ (K0016).
pub fn LineSearchBase::set_last_x(
  self : LineSearchBase,
  x : @linear_algebra.QlArray,
) -> Unit {
  self.last_x = x.copy()
}

///|
pub fn LineSearchBase::set_last_gradient(
  self : LineSearchBase,
  gradient : @linear_algebra.QlArray,
) -> Unit {
  self.last_gradient = gradient.copy()
}

///|
pub fn LineSearchBase::set_last_function_value(
  self : LineSearchBase,
  value : Double,
) -> Unit {
  self.last_function_value = value
}

///|
pub fn LineSearchBase::set_last_gradient_norm2(
  self : LineSearchBase,
  norm2 : Double,
) -> Unit {
  self.last_gradient_norm2 = norm2
}

///|
pub fn LineSearchBase::set_succeed(
  self : LineSearchBase,
  succeed : Bool,
) -> Unit {
  self.succeed = succeed
}

///|
pub fn LineSearchBase::update(
  self : LineSearchBase,
  params : @linear_algebra.QlArray,
  direction : @linear_algebra.QlArray,
  beta : Double,
  constraint : Constraint,
) -> Double raise {
  let mut diff = beta
  let mut trial = params.add_checked(direction.mul_scalar(diff))
  let mut count = 0
  while !constraint.test_parameters(trial) {
    if count > 200 {
      @base.ql_fail("can't update linesearch")
    }
    diff *= 0.5
    count += 1
    trial = params.add_checked(direction.mul_scalar(diff))
  }
  params.add_assign(direction.mul_scalar(diff))
  diff
}
