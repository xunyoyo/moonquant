// Ported from QuantLib v1.44 ql/math/copulas/marshallolkincopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/marshallolkincopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Marshall-Olkin copula.
pub struct MarshallOlkinCopula {
  priv a1_ : Double
  priv a2_ : Double
}

///|
pub fn MarshallOlkinCopula::new(
  a1 : Double,
  a2 : Double,
) -> MarshallOlkinCopula raise @base.QlError {
  @base.ql_require(a1 >= 0.0, "1st parameter must be non-negative")
  @base.ql_require(a2 >= 0.0, "2nd parameter must be non-negative")
  { a1_: 1.0 - a1, a2_: 1.0 - a2, }
}

///|
pub fn MarshallOlkinCopula::call(
  self : MarshallOlkinCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  let first = y * @math.pow(x, self.a1_)
  let second = x * @math.pow(y, self.a2_)
  if first < second {
    first
  } else {
    second
  }
}
