// Ported from QuantLib v1.44 `ql/math/interpolations/extrapolation.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl

///|
/// Stores whether an interpolation allows extrapolation.
struct Extrapolator {
  mut extrapolate : Bool
}

///|
/// Creates an extrapolator with extrapolation disabled.
pub fn Extrapolator::new() -> Extrapolator {
  { extrapolate: false, }
}

///|
/// Enables extrapolation for subsequent calls. Pass `enabled=false` to disable it.
pub fn Extrapolator::enable_extrapolation(
  self : Extrapolator,
  enabled~ : Bool = true,
) -> Unit {
  self.extrapolate = enabled
}

///|
/// Disables extrapolation for subsequent calls. Pass `disabled=false` to enable it.
pub fn Extrapolator::disable_extrapolation(
  self : Extrapolator,
  disabled~ : Bool = true,
) -> Unit {
  self.extrapolate = !disabled
}

///|
/// Returns whether extrapolation is enabled.
pub fn Extrapolator::allows_extrapolation(self : Extrapolator) -> Bool {
  self.extrapolate
}
