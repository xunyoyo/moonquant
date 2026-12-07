// Ported from QuantLib v1.44 ql/math/copulas/independentcopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/independentcopula.cpp.
// Copyright (C) 2008 Marek Glowacki
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Independent copula.
pub struct IndependentCopula(Unit)

///|
pub fn IndependentCopula::new() -> IndependentCopula {
  IndependentCopula(())
}

///|
pub fn IndependentCopula::call(
  _self : IndependentCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  x * y
}
