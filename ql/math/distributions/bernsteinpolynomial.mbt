// Ported from QuantLib v1.44 ql/math/bernsteinpolynomial.hpp.
// Ported from QuantLib v1.44 ql/math/bernsteinpolynomial.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Allen Kuo

///|
/// Bernstein polynomial evaluator.
pub struct BernsteinPolynomial(Unit)

///|
pub fn BernsteinPolynomial::get(
  i : UInt32,
  n : UInt32,
  x : Double,
) -> Double raise @base.QlError {
  let coeff = Factorial::get(n) / (Factorial::get(n - i) * Factorial::get(i))
  coeff *
  @core_math.pow(x, i.reinterpret_as_int().to_double()) *
  @core_math.pow(1.0 - x, (n - i).reinterpret_as_int().to_double())
}
