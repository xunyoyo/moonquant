// Ported from QuantLib v1.44 ql/math/copulas/maxcopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/maxcopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Max copula.
pub struct MaxCopula(Unit)

///|
pub fn MaxCopula::new() -> MaxCopula {
  MaxCopula(())
}

///|
pub fn MaxCopula::call(
  _self : MaxCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  if x < y {
    x
  } else {
    y
  }
}
