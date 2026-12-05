// Ported from QuantLib v1.44 `ql/math/errorfunction.cpp`. Original copyright
// notice retained below. See THIRD_PARTY_NOTICES.md.
//
// Copyright (C) 1993 by Sun Microsystems, Inc. All rights reserved.
//
// Developed at SunPro, a Sun Microsystems, Inc. business.
// Permission to use, copy, modify, and distribute this
// software is freely granted, provided that this notice
// is preserved.

///|
let near_zero_numerator : ReadOnlyArray[Double] = [
  1.28379167095512558561e-01, -3.25042107247001499370e-01, -2.84817495755985104766e-02,
  -5.77027029648944159157e-03, -2.37630166566501626084e-05,
]

///|
let near_zero_denominator : ReadOnlyArray[Double] = [
  1.0, 3.97917223959155352819e-01, 6.50222499887672944485e-02, 5.08130628187576562776e-03,
  1.32494738004321644526e-04, -3.96022827877536812320e-06,
]

///|
let near_one_numerator : ReadOnlyArray[Double] = [
  -2.36211856075265944077e-03, 4.14856118683748331666e-01, -3.72207876035701323847e-01,
  3.18346619901161753674e-01, -1.10894694282396677476e-01, 3.54783043256182359371e-02,
  -2.16637559486879084300e-03,
]

///|
let near_one_denominator : ReadOnlyArray[Double] = [
  1.0, 1.06420880400844228286e-01, 5.40397917702171048937e-01, 7.18286544141962662868e-02,
  1.26171219808761642112e-01, 1.36370839120290507362e-02, 1.19844998467991074170e-02,
]

///|
let tail_low_numerator : ReadOnlyArray[Double] = [
  -9.86494403484714822705e-03, -6.93858572707181764372e-01, -1.05586262253232909814e+01,
  -6.23753324503260060396e+01, -1.62396669462573470355e+02, -1.84605092906711035994e+02,
  -8.12874355063065934246e+01, -9.81432934416914548592e+00,
]

///|
let tail_low_denominator : ReadOnlyArray[Double] = [
  1.0, 1.96512716674392571292e+01, 1.37657754143519042600e+02, 4.34565877475229228821e+02,
  6.45387271733267880336e+02, 4.29008140027567833386e+02, 1.08635005541779435134e+02,
  6.57024977031928170135e+00, -6.04244152148580987438e-02,
]

///|
let tail_high_numerator : ReadOnlyArray[Double] = [
  -9.86494292470009928597e-03, -7.99283237680523006574e-01, -1.77579549177547519889e+01,
  -1.60636384855821916062e+02, -6.37566443368389627722e+02, -1.02509513161107724954e+03,
  -4.83519191608651397019e+02,
]

///|
let tail_high_denominator : ReadOnlyArray[Double] = [
  1.0, 3.03380607434824582924e+01, 3.25792512996573918826e+02, 1.53672958608443695994e+03,
  3.19985821950859553908e+03, 2.55305040643316442583e+03, 4.74528541206955367215e+02,
  -2.24409524465858183362e+01,
]

///|
fn polynomial(coefficients : ReadOnlyArray[Double], x : Double) -> Double {
  let mut value = coefficients[coefficients.length() - 1]
  for index = coefficients.length() - 2; index >= 0; index = index - 1 {
    value = coefficients[index] + x * value
  }
  value
}

///|
fn erf_near_zero(x : Double) -> Double {
  if x == 0.0 {
    return x
  }
  if x.abs() < 3.7252902984e-09 {
    if x.abs() < 3.5601181736115222e-307 {
      return 0.125 * (8.0 * x + 1.02703333676410069053e+00 * x)
    }
    return x + 1.28379167095512586316e-01 * x
  }
  let z = x * x
  x +
  x *
  (polynomial(near_zero_numerator, z) / polynomial(near_zero_denominator, z))
}

///|
fn erf_near_one(x : Double) -> Double {
  let z = x - 1.0
  8.45062911510467529297e-01 +
  polynomial(near_one_numerator, z) / polynomial(near_one_denominator, z)
}

///|
fn erf_tail_ratio(x : Double) -> Double {
  let s = 1.0 / (x * x)
  if x < 2.85714285714285 {
    polynomial(tail_low_numerator, s) / polynomial(tail_low_denominator, s)
  } else {
    polynomial(tail_high_numerator, s) / polynomial(tail_high_denominator, s)
  }
}

///|
fn erfc_tail(x : Double) -> Double {
  let ratio = erf_tail_ratio(x)
  // Split the square to preserve relative accuracy in the exponential tail.
  let high = (x.reinterpret_as_uint64() & 0xffffffff00000000UL).reinterpret_as_double()
  @core_math.exp(-high * high - 0.5625) *
  @core_math.exp((high - x) * (high + x) + ratio) /
  x
}

///|
pub fn erf(x : Double) -> Double {
  let magnitude = x.abs()
  if x.is_nan() || magnitude < 0.84375 {
    return erf_near_zero(x)
  }
  let value = if magnitude < 1.25 {
    erf_near_one(magnitude)
  } else if magnitude < 6.0 {
    1.0 - erfc_tail(magnitude)
  } else {
    1.0
  }
  if x < 0.0 {
    -value
  } else {
    value
  }
}

///|
pub fn erfc(x : Double) -> Double {
  if x.is_nan() {
    return x
  }
  let magnitude = x.abs()
  if magnitude < 1.25 {
    return 1.0 - erf(x)
  }
  let tail = if magnitude < 28.0 { erfc_tail(magnitude) } else { 0.0 }
  if x < 0.0 {
    2.0 - tail
  } else {
    tail
  }
}
