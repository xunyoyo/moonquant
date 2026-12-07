// Ported from QuantLib v1.44 ql/math/copulas/alimikhailhaqcopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/alimikhailhaqcopula.cpp.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Ali-Mikhail-Haq copula.
pub struct AliMikhailHaqCopula {
  priv theta_ : Double
}

///|
pub fn AliMikhailHaqCopula::new(
  theta : Double,
) -> AliMikhailHaqCopula raise @base.QlError {
  @base.ql_require(theta >= -1.0 && theta <= 1.0, "theta must be in [-1,1]")
  { theta_: theta, }
}

///|
pub fn AliMikhailHaqCopula::call(
  self : AliMikhailHaqCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  x * y / (1.0 - self.theta_ * (1.0 - x) * (1.0 - y))
}
