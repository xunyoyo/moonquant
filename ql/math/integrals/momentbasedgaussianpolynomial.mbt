// Ported from QuantLib v1.44 ql/math/integrals/momentbasedgaussianpolynomial.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Klaus Spanderen

///|
/// Arithmetic for the recurrence's moment and coefficient type.
pub(open) trait MomentBasedGaussianPrecision: Add + Sub + Mul + Div + Neg {
  fn zero() -> Self
  fn one() -> Self
  fn is_nan(Self) -> Bool
  // The built-in Real specialization reads the value without conversion.
  fn real_value(Self) -> Double? = _
}

///|
impl MomentBasedGaussianPrecision with fn real_value(_) {
  None
}

///|
pub impl MomentBasedGaussianPrecision for Double with fn zero() {
  0.0
}

///|
pub impl MomentBasedGaussianPrecision for Double with fn one() {
  1.0
}

///|
pub impl MomentBasedGaussianPrecision for Double with fn is_nan(value) {
  value.is_nan()
}

///|
pub impl MomentBasedGaussianPrecision for Double with fn real_value(value) {
  Some(value)
}

///|
/// A Gaussian orthogonal polynomial defined by a distribution's moments.
/// The moment and weight callbacks supply the C++ subclass's virtual methods.
pub struct MomentBasedGaussianPolynomial[T] {
  priv get_moment : (@base.Size) -> T raise @base.QlError
  priv weight : (Double) -> Double
  priv to_double : (T) -> Double
  priv alpha_cache : Array[T?]
  priv beta_cache : Array[T?]
  priv z_cache : Array[Array[T?]]
}

///|
/// Builds the Real specialization from moment and weight functions.
pub fn MomentBasedGaussianPolynomial::new(
  moment : (@base.Size) -> Double raise @base.QlError,
  weight : (Double) -> Double,
) -> MomentBasedGaussianPolynomial[Double] {
  MomentBasedGaussianPolynomial::with_precision(moment, weight, value => value)
}

///|
/// Keeps the recurrence in T and converts coefficients at the public boundary.
/// When T is Double, QuantLib's Real specialization uses the raw values.
#warnings("-unused_trait_bound")
pub fn[T : MomentBasedGaussianPrecision] MomentBasedGaussianPolynomial::with_precision(
  moment : (@base.Size) -> T raise @base.QlError,
  weight : (Double) -> Double,
  to_double : (T) -> Double,
) -> MomentBasedGaussianPolynomial[T] {
  {
    get_moment: moment,
    weight,
    to_double,
    alpha_cache: [],
    beta_cache: [],
    z_cache: [[]],
  }
}

///|
pub fn[T] MomentBasedGaussianPolynomial::moment(
  self : MomentBasedGaussianPolynomial[T],
  i : @base.Size,
) -> T raise @base.QlError {
  (self.get_moment)(i)
}

///|
fn[T : MomentBasedGaussianPrecision] MomentBasedGaussianPolynomial::as_real(
  self : MomentBasedGaussianPolynomial[T],
  value : T,
) -> Double {
  match T::real_value(value) {
    Some(real) => real
    None => (self.to_double)(value)
  }
}

///|
fn[T : MomentBasedGaussianPrecision] MomentBasedGaussianPolynomial::z(
  self : MomentBasedGaussianPolynomial[T],
  k : Int32,
  i : Int32,
) -> T raise @base.QlError {
  if k == -1 {
    return T::zero()
  }
  while self.z_cache.length() <= k {
    self.z_cache.push([])
  }
  let row = self.z_cache[k]
  while row.length() <= i {
    row.push(None)
  }
  if row[i] is Some(value) && !T::is_nan(value) {
    return value
  }
  let value = if k == 0 {
    self.moment(i)
  } else {
    self.z(k - 1, i + 1) -
    self.alpha_coefficient(k - 1) * self.z(k - 1, i) -
    self.beta_coefficient(k - 1) * self.z(k - 2, i)
  }
  row[i] = Some(value)
  value
}

///|
fn[T : MomentBasedGaussianPrecision] MomentBasedGaussianPolynomial::alpha_coefficient(
  self : MomentBasedGaussianPolynomial[T],
  i : @base.Size,
) -> T raise @base.QlError {
  while self.alpha_cache.length() <= i {
    self.alpha_cache.push(None)
  }
  if self.alpha_cache[i] is Some(value) && !T::is_nan(value) {
    return value
  }
  let value = if i == 0 {
    self.moment(1)
  } else {
    -self.z(i - 1, i) / self.z(i - 1, i - 1) + self.z(i, i + 1) / self.z(i, i)
  }
  self.alpha_cache[i] = Some(value)
  value
}

///|
fn[T : MomentBasedGaussianPrecision] MomentBasedGaussianPolynomial::beta_coefficient(
  self : MomentBasedGaussianPolynomial[T],
  i : @base.Size,
) -> T raise @base.QlError {
  if i == 0 {
    return T::one()
  }
  while self.beta_cache.length() <= i {
    self.beta_cache.push(None)
  }
  if self.beta_cache[i] is Some(value) && !T::is_nan(value) {
    return value
  }
  let value = self.z(i, i) / self.z(i - 1, i - 1)
  self.beta_cache[i] = Some(value)
  value
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for MomentBasedGaussianPolynomial[
  T,
] with fn mu_0(self) {
  let first = self.moment(0)
  match T::real_value(first) {
    Some(raw) => {
      @base.ql_require(@math.close_enough(raw, 1.0), "zero moment must by one.")
      // The Real specialization calls moment(0) again after validation.
      self.as_real(self.moment(0))
    }
    None => (self.to_double)(first)
  }
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for MomentBasedGaussianPolynomial[
  T,
] with fn alpha(self, i) {
  self.as_real(self.alpha_coefficient(i))
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for MomentBasedGaussianPolynomial[
  T,
] with fn beta(self, i) {
  self.as_real(self.beta_coefficient(i))
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for MomentBasedGaussianPolynomial[
  T,
] with fn w(self, x) {
  (self.weight)(x)
}
