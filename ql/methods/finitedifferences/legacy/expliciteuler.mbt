// Ported from QuantLib v1.44 ql/methods/finitedifferences/expliciteuler.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Explicit Euler scheme for the deprecated finite-difference framework.
pub struct ExplicitEuler[O] {
  scheme : MixedScheme[O]
}

///|
/// Constructs an explicit Euler scheme with theta equal to 0.0.
pub fn[O : FiniteDifferenceOperator] ExplicitEuler::new(
  operator : O,
  boundary_conditions : BCSet,
) -> ExplicitEuler[O] raise @base.QlError {
  { scheme: MixedScheme::new(operator, 0.0, boundary_conditions), }
}

///|
/// Sets the time-step size.
pub fn[O : FiniteDifferenceOperator] ExplicitEuler::set_step(
  self : ExplicitEuler[O],
  dt : @base.Time,
) -> Unit raise @base.QlError {
  self.scheme.set_step(dt)
}

///|
/// Advances the array by one explicit Euler time step.
pub fn[O : FiniteDifferenceOperator] ExplicitEuler::step(
  self : ExplicitEuler[O],
  values : @linear_algebra.QlArray,
  time : @base.Time,
) -> Unit raise {
  self.scheme.step(values, time)
}
