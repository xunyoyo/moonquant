// Ported from QuantLib v1.44 ql/mathconstants.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 StatPro Italia srl

///|
test "QuantLib fallback constants round to the same Double values" {
  let constants : Array[(String, Double, Double)] = [
    ("M_E", @base.M_E, 2.71828182845904523536),
    ("M_LOG2E", @base.M_LOG2E, 1.44269504088896340736),
    ("M_LOG10E", @base.M_LOG10E, 0.434294481903251827651),
    ("M_IVLN10", @base.M_IVLN10, 0.434294481903251827651),
    ("M_LN2", @base.M_LN2, 0.693147180559945309417),
    ("M_LOG2_E", @base.M_LOG2_E, 0.693147180559945309417),
    ("M_LN10", @base.M_LN10, 2.30258509299404568402),
    ("M_PI", @base.M_PI, 3.141592653589793238462643383280),
    ("M_PI_2", @base.M_PI_2, 1.57079632679489661923),
    ("M_PI_4", @base.M_PI_4, 0.785398163397448309616),
    ("M_3PI_4", @base.M_3PI_4, 2.3561944901923448370E0),
    ("M_SQRTPI", @base.M_SQRTPI, 1.77245385090551602792981),
    ("M_1_PI", @base.M_1_PI, 0.318309886183790671538),
    ("M_2_PI", @base.M_2_PI, 0.636619772367581343076),
    ("M_1_SQRTPI", @base.M_1_SQRTPI, 0.564189583547756286948),
    ("M_2_SQRTPI", @base.M_2_SQRTPI, 1.12837916709551257390),
    ("M_SQRT2", @base.M_SQRT2, 1.41421356237309504880),
    (
      "M_SQRT_2",
      @base.M_SQRT_2,
      0.7071067811865475244008443621048490392848359376887,
    ),
    (
      "M_SQRT1_2",
      @base.M_SQRT1_2,
      0.7071067811865475244008443621048490392848359376887,
    ),
    ("M_LN2LO", @base.M_LN2LO, 1.9082149292705877000E-10),
    ("M_LN2HI", @base.M_LN2HI, 6.9314718036912381649E-1),
    ("M_SQRT3", @base.M_SQRT3, 1.73205080756887719000),
    ("M_INVLN2", @base.M_INVLN2, 1.4426950408889633870E0),
  ]
  for entry in constants {
    let (name, actual, expected) = entry
    assert_eq(actual, expected, msg=name)
  }
  assert_eq(@base.M_TWOPI, @base.M_PI * 2.0)
}
