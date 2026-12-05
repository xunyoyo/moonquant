// Ported from QuantLib v1.44 ql/math/integrals/integral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud

// Supplemental tests of the base-class contract.

///|
priv struct MidpointIntegrator {
  state : @integrals.IntegratorBase
}

///|
impl @integrals.Integrator for MidpointIntegrator with fn base(self) {
  self.state
}

///|
impl @integrals.Integrator for MidpointIntegrator with fn integrate(
  self,
  f,
  a,
  b,
) {
  assert_true(a < b)
  assert_eq(@integrals.Integrator::number_of_evaluations(self), 0)
  self.state.increase_number_of_evaluations(1)
  let result = (b - a) * f((a + b) / 2.0)
  self.state.set_absolute_error(0.5)
  result
}

///|
test "integrator constructor requires accuracy above machine epsilon" {
  for accuracy in [0.0, @base.QL_EPSILON] {
    let result = Ok(@integrals.IntegratorBase::new(accuracy, 1)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Requirement(_)))
  }
  let integrator : &@integrals.Integrator = MidpointIntegrator::{
    state: @integrals.IntegratorBase::new(2.0 * @base.QL_EPSILON, 1),
  }
  assert_eq(integrator.absolute_accuracy(), 2.0 * @base.QL_EPSILON)
  assert_eq(integrator.max_evaluations(), 1)
  assert_eq(integrator.number_of_evaluations(), 0)
  assert_true(integrator.absolute_error().is_nan())
  assert_false(integrator.integration_success())
}

///|
test "integrator handles interval direction and resets evaluation count" {
  let integrator : &@integrals.Integrator = MidpointIntegrator::{
    state: @integrals.IntegratorBase::new(0.5, 1),
  }
  let mut calls = 0
  let linear : (Double) -> Double raise = fn(x) {
    calls += 1
    x
  }
  assert_eq(integrator.call(linear, 0.0, 10.0), 50.0)
  assert_eq(integrator.number_of_evaluations(), 1)
  assert_eq(integrator.call(linear, 10.0, 0.0), -50.0)
  assert_eq(integrator.number_of_evaluations(), 1)
  assert_eq(integrator.call(linear, 10.0, 10.0), 0.0)
  assert_eq(integrator.number_of_evaluations(), 0)
  assert_true(integrator.absolute_error().is_nan())
  assert_false(integrator.integration_success())
  assert_eq(calls, 2)
}

///|
test "integrator success uses inclusive limits and reflects setters" {
  let state = @integrals.IntegratorBase::new(0.5, 1)
  let integrator : &@integrals.Integrator = MidpointIntegrator::{ state, }
  state.set_absolute_error(0.5)
  state.set_number_of_evaluations(1)
  assert_true(integrator.integration_success())
  integrator.set_max_evaluations(0)
  assert_eq(integrator.max_evaluations(), 0)
  assert_false(integrator.integration_success())
  state.set_number_of_evaluations(0)
  assert_true(integrator.integration_success())
  integrator.set_absolute_accuracy(0.0)
  assert_eq(integrator.absolute_accuracy(), 0.0)
  assert_false(integrator.integration_success())
}

///|
priv suberror IntegrandError {
  EvaluationFailed
}

///|
test "integrator propagates callback errors and preserves diagnostic state" {
  let state = @integrals.IntegratorBase::new(0.5, 1)
  let integrator : &@integrals.Integrator = MidpointIntegrator::{ state, }
  state.set_absolute_error(0.5)
  state.set_number_of_evaluations(3)
  let result = Ok(
    integrator.call(
      fn(_) raise { raise IntegrandError::EvaluationFailed },
      10.0,
      0.0,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(IntegrandError::EvaluationFailed))
  assert_eq(integrator.number_of_evaluations(), 1)
  assert_true(integrator.absolute_error().is_nan())
  assert_false(integrator.integration_success())
}

///|
priv struct SuccessOverride {
  state : @integrals.IntegratorBase
}

///|
impl @integrals.Integrator for SuccessOverride with fn base(self) {
  self.state
}

///|
impl @integrals.Integrator for SuccessOverride with fn integrate(_, _, _, _) {
  0.0
}

///|
impl @integrals.Integrator for SuccessOverride with fn integration_success(_) {
  true
}

///|
test "integrator success dispatches through the trait object" {
  let integrator : &@integrals.Integrator = SuccessOverride::{
    state: @integrals.IntegratorBase::new(0.5, 0),
  }
  assert_true(integrator.integration_success())
}
