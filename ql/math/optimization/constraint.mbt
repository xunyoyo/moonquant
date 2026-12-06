// Ported from QuantLib v1.44 ql/math/optimization/constraint.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/constraint.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2012 Mateusz Kapturski

///|
/// Implementation interface corresponding to the protected Constraint::Impl.
pub(open) trait ConstraintImpl {
  fn is_satisfied(Self, @linear_algebra.QlArray) -> Bool raise @base.QlError
  fn upper_bound(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
  fn lower_bound(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
}

///|
impl ConstraintImpl with fn upper_bound(_, params) {
  @linear_algebra.QlArray::new(params.length(), fill=@base.QL_MAX_REAL)
}

///|
impl ConstraintImpl with fn lower_bound(_, params) {
  @linear_algebra.QlArray::new(params.length(), fill=@base.QL_MIN_REAL)
}

///|
pub struct Constraint {
  priv implementation : &ConstraintImpl?
}

///|
pub fn Constraint::new(implementation? : &ConstraintImpl) -> Constraint {
  { implementation, }
}

///|
pub fn Constraint::empty(self : Constraint) -> Bool {
  self.implementation is None
}

///|
fn Constraint::require_implementation(
  self : Constraint,
) -> &ConstraintImpl raise @base.QlError {
  match self.implementation {
    Some(implementation) => implementation
    None => @base.ql_fail("empty constraint")
  }
}

///|
/// Tests whether the parameters satisfy the constraint (C++ Constraint::test).
pub fn Constraint::test_parameters(
  self : Constraint,
  params : @linear_algebra.QlArray,
) -> Bool raise @base.QlError {
  self.require_implementation().is_satisfied(params)
}

///|
pub fn Constraint::upper_bound(
  self : Constraint,
  params : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let bound = self.require_implementation().upper_bound(params)
  @base.ql_require(
    params.length() == bound.length(),
    "upper bound size (\{bound.length()}) not equal to params size (\{params.length()})",
  )
  bound.copy()
}

///|
pub fn Constraint::lower_bound(
  self : Constraint,
  params : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let bound = self.require_implementation().lower_bound(params)
  @base.ql_require(
    params.length() == bound.length(),
    "lower bound size (\{bound.length()}) not equal to params size (\{params.length()})",
  )
  bound.copy()
}

///|
pub fn Constraint::update(
  self : Constraint,
  params : @linear_algebra.QlArray,
  direction : @linear_algebra.QlArray,
  beta : Double,
) -> Double raise @base.QlError {
  for diff = beta, count = 0 {
    let step = direction.mul_scalar(diff)
    let candidate = params.add_checked(step)
    if self.test_parameters(candidate) {
      params.add_assign(step)
      break diff
    }
    if count > 200 {
      @base.ql_fail("can't update parameter vector")
    }
    continue diff * 0.5, count + 1
  }
}

///|
pub struct NoConstraint(Unit)

///|
impl ConstraintImpl for NoConstraint with fn is_satisfied(_, _) {
  true
}

///|
pub fn NoConstraint::new() -> Constraint {
  Constraint::new(implementation=NoConstraint(()))
}

///|
pub struct PositiveConstraint(Unit)

///|
impl ConstraintImpl for PositiveConstraint with fn is_satisfied(_, params) {
  params.iter().all(value => value > 0.0)
}

///|
impl ConstraintImpl for PositiveConstraint with fn lower_bound(_, params) {
  @linear_algebra.QlArray::new(params.length(), fill=0.0)
}

///|
pub fn PositiveConstraint::new() -> Constraint {
  Constraint::new(implementation=PositiveConstraint(()))
}

///|
pub struct BoundaryConstraint {
  priv low : Double
  priv high : Double
}

///|
impl ConstraintImpl for BoundaryConstraint with fn is_satisfied(self, params) {
  params.iter().all(value => self.low <= value && value <= self.high)
}

///|
impl ConstraintImpl for BoundaryConstraint with fn upper_bound(self, params) {
  @linear_algebra.QlArray::new(params.length(), fill=self.high)
}

///|
impl ConstraintImpl for BoundaryConstraint with fn lower_bound(self, params) {
  @linear_algebra.QlArray::new(params.length(), fill=self.low)
}

///|
pub fn BoundaryConstraint::new(low : Double, high : Double) -> Constraint {
  Constraint::new(implementation=BoundaryConstraint::{ low, high, })
}

///|
pub struct CompositeConstraint {
  priv first : Constraint
  priv second : Constraint
}

///|
impl ConstraintImpl for CompositeConstraint with fn is_satisfied(self, params) {
  self.first.test_parameters(params) && self.second.test_parameters(params)
}

///|
impl ConstraintImpl for CompositeConstraint with fn upper_bound(self, params) {
  let first = self.first.upper_bound(params)
  let second = self.second.upper_bound(params)
  for i in 0..<first.length() {
    // Preserve std::min's first-operand choice on ties and unordered values.
    if second[i] < first[i] {
      first[i] = second[i]
    }
  }
  first
}

///|
impl ConstraintImpl for CompositeConstraint with fn lower_bound(self, params) {
  let first = self.first.lower_bound(params)
  let second = self.second.lower_bound(params)
  for i in 0..<first.length() {
    if first[i] < second[i] {
      first[i] = second[i]
    }
  }
  first
}

///|
pub fn CompositeConstraint::new(
  first : Constraint,
  second : Constraint,
) -> Constraint {
  Constraint::new(implementation=CompositeConstraint::{ first, second, })
}

///|
pub struct NonhomogeneousBoundaryConstraint {
  priv low : @linear_algebra.QlArray
  priv high : @linear_algebra.QlArray
}

///|
impl ConstraintImpl for NonhomogeneousBoundaryConstraint with fn is_satisfied(
  self,
  params,
) {
  @base.ql_ensure(
    params.length() == self.low.length(),
    "Number of parameters and boundaries sizes are inconsistent.",
  )
  for i in 0..<params.length() {
    if params[i] < self.low[i] || params[i] > self.high[i] {
      return false
    }
  }
  true
}

///|
impl ConstraintImpl for NonhomogeneousBoundaryConstraint with fn upper_bound(
  self,
  _,
) {
  self.high
}

///|
impl ConstraintImpl for NonhomogeneousBoundaryConstraint with fn lower_bound(
  self,
  _,
) {
  self.low
}

///|
pub fn NonhomogeneousBoundaryConstraint::new(
  low : @linear_algebra.QlArray,
  high : @linear_algebra.QlArray,
) -> Constraint raise @base.QlError {
  @base.ql_ensure(
    low.length() == high.length(),
    "Upper and lower boundaries sizes are inconsistent.",
  )
  Constraint::new(implementation=NonhomogeneousBoundaryConstraint::{
    low: low.copy(),
    high: high.copy(),
  })
}
