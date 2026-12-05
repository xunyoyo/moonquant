// Ported from QuantLib v1.44 ql/math/errorfunction.hpp.
// Ported from QuantLib v1.44 ql/math/errorfunction.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
//
// Developed at SunPro, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this
// software is freely granted, provided that this notice
// is preserved.

///|
/// Evaluates the error function used by the cumulative normal distribution.
pub struct ErrorFunction(Unit)

///|
pub fn ErrorFunction::new() -> ErrorFunction {
  ErrorFunction(())
}

///|
pub fn ErrorFunction::evaluate(_self : ErrorFunction, x : Double) -> Double {
  if !x.is_finite() {
    if x.is_nan() {
      return x
    }
    return if x > 0.0 { 1.0 } else { -1.0 }
  }
  let magnitude = x.abs()
  if magnitude < 0.84375 {
    return erf_near_zero(x)
  }
  if magnitude < 1.25 {
    let value = erf_near_one(magnitude)
    return if x >= 0.0 { value } else { -value }
  }
  if magnitude >= 6.0 {
    return if x >= 0.0 { 1.0 } else { -1.0 }
  }
  let tail = @core_math.exp(
      -magnitude * magnitude - 0.5625 + erf_tail_ratio(magnitude),
    ) /
    magnitude
  if x >= 0.0 {
    1.0 - tail
  } else {
    tail - 1.0
  }
}
