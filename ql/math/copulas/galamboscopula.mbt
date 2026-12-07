// Ported from QuantLib v1.44 ql/math/copulas/galamboscopula.hpp.
// Ported from QuantLib v1.44 ql/math/copulas/galamboscopula.cpp.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Galambos copula.
pub struct GalambosCopula {
  priv theta_ : Double
}

///|
pub fn GalambosCopula::new(
  theta : Double,
) -> GalambosCopula raise @base.QlError {
  @base.ql_require(theta >= 0.0, "theta must be greater or equal to 0")
  { theta_: theta, }
}

///|
pub fn GalambosCopula::call(
  self : GalambosCopula,
  x : Double,
  y : Double,
) -> Double raise @base.QlError {
  validate_probability_arguments(x, y)
  x *
  y *
  @math.exp(
    @math.pow(
      @math.pow(-@math.ln(x), -self.theta_) +
      @math.pow(-@math.ln(y), -self.theta_),
      -1.0 / self.theta_,
    ),
  )
}
