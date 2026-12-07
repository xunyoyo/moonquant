// Ported from QuantLib v1.44 ql/math/copulas/alimikhailhaqcopula.cpp.
// Copyright (C) 2010 Hachemi Benyahia
// Copyright (C) 2010 DeriveXperts SAS
// This file is part of QuantLib, a free-software/open-source library.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
fn validate_probability_arguments(
  x : Double,
  y : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(x >= 0.0 && x <= 1.0, "1st argument must be in [0,1]")
  @base.ql_require(y >= 0.0 && y <= 1.0, "2nd argument must be in [0,1]")
}
