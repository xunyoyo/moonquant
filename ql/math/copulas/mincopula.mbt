// Ported from QuantLib v1.44 ql/math/copulas/mincopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/mincopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Min copula.
pub struct MinCopula(Unit)

///|
pub fn MinCopula::new() -> MinCopula {
  MinCopula(())
}

///|
pub fn MinCopula::call(
  _self : MinCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  let value = x + y - 1.0
  if value > 0.0 {
    value
  } else {
    0.0
  }
}
