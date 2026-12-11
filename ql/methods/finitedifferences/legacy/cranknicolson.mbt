// Ported from QuantLib v1.44 ql/methods/finitedifferences/cranknicolson.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Crank-Nicolson scheme for the deprecated finite-difference framework.
pub struct CrankNicolson[O] {
  scheme : MixedScheme[O]
}

///|
/// Constructs a Crank-Nicolson scheme with theta equal to 0.5.
pub fn[O : FiniteDifferenceOperator] CrankNicolson::new(
  operator : O,
  boundary_conditions : BCSet,
) -> CrankNicolson[O] raise @base.QlError {
  { scheme: MixedScheme::new(operator, 0.5, boundary_conditions), }
}

///|
/// Sets the time-step size.
pub fn[O : FiniteDifferenceOperator] CrankNicolson::set_step(
  self : CrankNicolson[O],
  dt : @base.Time,
) -> Unit raise @base.QlError {
  self.scheme.set_step(dt)
}

///|
/// Advances the array by one Crank-Nicolson time step.
pub fn[O : FiniteDifferenceOperator] CrankNicolson::step(
  self : CrankNicolson[O],
  values : @linear_algebra.QlArray,
  time : @base.Time,
) -> Unit raise {
  self.scheme.step(values, time)
}
