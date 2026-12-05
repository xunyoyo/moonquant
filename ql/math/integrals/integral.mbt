// Ported from QuantLib v1.44 ql/math/integrals/integral.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/integral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud

///|
/// Shared configuration and diagnostics for an integrator implementation.
pub struct IntegratorBase {
  priv mut accuracy : Double
  priv mut error : Double
  priv mut max_evaluations : @base.Size
  priv mut evaluations : @base.Size
}

///|
/// Creates the base state. The error is NaN until the algorithm reports it.
pub fn IntegratorBase::new(
  absolute_accuracy : Double,
  max_evaluations : @base.Size,
) -> IntegratorBase raise @base.QlError {
  @base.ql_require(
    absolute_accuracy > @base.QL_EPSILON,
    "required tolerance (\{absolute_accuracy}) not allowed. It must be > \{@base.QL_EPSILON}",
  )
  {
    accuracy: absolute_accuracy,
    error: @double.not_a_number,
    max_evaluations,
    evaluations: 0,
  }
}

///|
/// Records the algorithm's error estimate. Protected in C++; see D0040.
/// K0016 approves exposing this helper publicly so implementations in other
/// packages can use it.
pub fn IntegratorBase::set_absolute_error(
  self : IntegratorBase,
  error : Double,
) -> Unit {
  self.error = error
}

///|
/// Records the number of evaluations. Protected in C++; see D0040.
/// K0016 approves exposing this helper publicly so implementations in other
/// packages can use it.
pub fn IntegratorBase::set_number_of_evaluations(
  self : IntegratorBase,
  evaluations : @base.Size,
) -> Unit {
  self.evaluations = evaluations
}

///|
/// Increments the number of evaluations. Protected in C++; see D0040.
/// K0016 approves exposing this helper publicly so implementations in other
/// packages can use it.
pub fn IntegratorBase::increase_number_of_evaluations(
  self : IntegratorBase,
  increase : @base.Size,
) -> Unit {
  self.evaluations += increase
}

///|
/// Abstract integrator. Implementations return their shared state from `base`
/// and supply `integrate`, the algorithm hook. It is protected in C++; see
/// D0040. K0016 approves exposing it publicly so implementations in other
/// packages can override and call it.
pub(open) trait Integrator {
  fn base(Self) -> IntegratorBase
  fn integrate(Self, (Double) -> Double raise, Double, Double) -> Double raise
  fn call(Self, (Double) -> Double raise, Double, Double) -> Double raise = _
  fn set_absolute_accuracy(Self, Double) -> Unit = _
  fn set_max_evaluations(Self, @base.Size) -> Unit = _
  fn absolute_accuracy(Self) -> Double = _
  fn max_evaluations(Self) -> @base.Size = _
  fn absolute_error(Self) -> Double = _
  fn number_of_evaluations(Self) -> @base.Size = _
  fn integration_success(Self) -> Bool = _
}

///|
/// Corresponds to `Integrator::operator()`. Resets evaluation diagnostics and
/// passes non-empty bounds to the algorithm in increasing order.
impl Integrator with fn call(self, f, a, b) {
  let base = self.base()
  base.set_number_of_evaluations(0)
  base.set_absolute_error(@double.not_a_number)
  if a == b {
    0.0
  } else if b > a {
    self.integrate(f, a, b)
  } else {
    -self.integrate(f, b, a)
  }
}

///|
impl Integrator with fn set_absolute_accuracy(self, accuracy) {
  self.base().accuracy = accuracy
}

///|
impl Integrator with fn set_max_evaluations(self, max_evaluations) {
  self.base().max_evaluations = max_evaluations
}

///|
impl Integrator with fn absolute_accuracy(self) {
  self.base().accuracy
}

///|
impl Integrator with fn max_evaluations(self) {
  self.base().max_evaluations
}

///|
impl Integrator with fn absolute_error(self) {
  self.base().error
}

///|
impl Integrator with fn number_of_evaluations(self) {
  self.base().evaluations
}

///|
impl Integrator with fn integration_success(self) {
  let base = self.base()
  base.evaluations <= base.max_evaluations && base.error <= base.accuracy
}
