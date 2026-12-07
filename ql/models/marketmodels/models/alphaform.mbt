// Ported from QuantLib v1.44 ql/models/marketmodels/models/alphaform.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
/// Parametric form used to provide and update a step's alpha value.
pub(open) trait AlphaForm {
  fn call(Self, Int32) -> Double
  fn set_alpha(Self, Double) -> Unit
}
