// Ported from QuantLib v1.44 ql/methods/finitedifferences/impliciteuler.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Implicit Euler scheme for the deprecated finite-difference framework.
pub struct ImplicitEuler[O] {
  scheme : MixedScheme[O]
}

///|
/// Constructs an implicit Euler scheme with theta equal to 1.0.
pub fn[O : FiniteDifferenceOperator] ImplicitEuler::new(
  operator : O,
  boundary_conditions : BCSet,
) -> ImplicitEuler[O] raise @base.QlError {
  { scheme: MixedScheme::new(operator, 1.0, boundary_conditions), }
}

///|
/// Sets the time-step size.
pub fn[O : FiniteDifferenceOperator] ImplicitEuler::set_step(
  self : ImplicitEuler[O],
  dt : @base.Time,
) -> Unit raise @base.QlError {
  self.scheme.set_step(dt)
}

///|
/// Advances the array by one implicit Euler time step.
pub fn[O : FiniteDifferenceOperator] ImplicitEuler::step(
  self : ImplicitEuler[O],
  values : @linear_algebra.QlArray,
  time : @base.Time,
) -> Unit raise {
  self.scheme.step(values, time)
}
