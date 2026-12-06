// Ported from QuantLib v1.44 ql/math/integrals/gausslaguerrecosinepolynomial.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Klaus Spanderen

///|
priv struct LaguerreTrigonometricMoments[T] {
  m0 : () -> T
  m1 : () -> T
  from_double : (Double) -> T
  denominator : T
  moments : Array[T?]
  factorials : Array[T?]
}

///|
fn[T : MomentBasedGaussianPrecision] LaguerreTrigonometricMoments::moment(
  self : LaguerreTrigonometricMoments[T],
  n : @base.Size,
) -> T raise @base.QlError {
  @base.ql_require(n >= 0, "negative moment order")
  while self.moments.length() <= n {
    self.moments.push(None)
  }
  if self.moments[n] is Some(value) && !T::is_nan(value) {
    return value
  }
  let value = match n {
    0 => (self.m0)()
    1 => (self.m1)()
    _ => {
      let order = n.to_double()
      let first = (self.from_double)(2.0 * order) * self.moment(n - 1)
      let second = (self.from_double)(order * (order - 1.0)) *
        self.moment(n - 2)
      (first - second) / self.denominator
    }
  }
  self.moments[n] = Some(value)
  value
}

///|
fn[T : MomentBasedGaussianPrecision] LaguerreTrigonometricMoments::fact(
  self : LaguerreTrigonometricMoments[T],
  n : @base.Size,
) -> T raise @base.QlError {
  @base.ql_require(n >= 0, "negative factorial order")
  while self.factorials.length() <= n {
    self.factorials.push(None)
  }
  if self.factorials[n] is Some(value) && !T::is_nan(value) {
    return value
  }
  let value = if n == 0 {
    T::one()
  } else {
    (self.from_double)(n.to_double()) * self.fact(n - 1)
  }
  self.factorials[n] = Some(value)
  value
}

///|
/// Shared recurrence for trigonometric Laguerre polynomials.
pub struct GaussLaguerreTrigonometricBase[T] {
  priv frequency : Double
  priv recurrence : LaguerreTrigonometricMoments[T]
  priv normalized_moment : (LaguerreTrigonometricMoments[T], @base.Size) -> T raise @base.QlError
  priv polynomial : MomentBasedGaussianPolynomial[T]
}

///|
/// Supplies the C++ subclass hooks for the initial moments, normalized moment,
/// and weight. The moment callback receives the raw moment and factorial readers.
pub fn[T : MomentBasedGaussianPrecision] GaussLaguerreTrigonometricBase::new(
  u : Double,
  m0 : () -> T,
  m1 : () -> T,
  moment : (
    @base.Size,
    (@base.Size) -> T raise @base.QlError,
    (@base.Size) -> T raise @base.QlError,
  ) -> T raise @base.QlError,
  w : (Double) -> Double,
  from_double : (Double) -> T,
  to_double : (T) -> Double,
) -> GaussLaguerreTrigonometricBase[T] {
  let recurrence : LaguerreTrigonometricMoments[T] = {
    m0,
    m1,
    from_double,
    denominator: from_double(1.0 + u * u),
    moments: [],
    factorials: [],
  }
  let normalized_moment = fn(
    state : LaguerreTrigonometricMoments[T],
    n : @base.Size,
  ) -> T raise @base.QlError {
    moment(n, i => state.moment(i), i => state.fact(i))
  }
  let polynomial = MomentBasedGaussianPolynomial::with_precision(
    n => normalized_moment(recurrence, n),
    w,
    to_double,
  )
  { frequency: u, recurrence, normalized_moment, polynomial, }
}

///|
fn[T] GaussLaguerreTrigonometricBase::copy(
  self : GaussLaguerreTrigonometricBase[T],
) -> GaussLaguerreTrigonometricBase[T] {
  let recurrence = {
    ..self.recurrence,
    moments: self.recurrence.moments.copy(),
    factorials: self.recurrence.factorials.copy(),
  }
  let moment = self.normalized_moment
  let polynomial = {
    ..self.polynomial,
    get_moment: n => moment(recurrence, n),
    alpha_cache: self.polynomial.alpha_cache.copy(),
    beta_cache: self.polynomial.beta_cache.copy(),
    z_cache: self.polynomial.z_cache.map(row => row.copy()),
  }
  { ..self, recurrence, polynomial, }
}

///|
pub fn[T] GaussLaguerreTrigonometricBase::moment(
  self : GaussLaguerreTrigonometricBase[T],
  n : @base.Size,
) -> T raise @base.QlError {
  @base.ql_require(n >= 0, "negative moment order")
  self.polynomial.moment(n)
}

///|
/// The C++ protected frequency `u_`.
pub fn[T] GaussLaguerreTrigonometricBase::u(
  self : GaussLaguerreTrigonometricBase[T],
) -> Double {
  self.frequency
}

///|
/// The C++ protected initial moment hook.
pub fn[T] GaussLaguerreTrigonometricBase::m0(
  self : GaussLaguerreTrigonometricBase[T],
) -> T {
  (self.recurrence.m0)()
}

///|
/// The C++ protected first moment hook.
pub fn[T] GaussLaguerreTrigonometricBase::m1(
  self : GaussLaguerreTrigonometricBase[T],
) -> T {
  (self.recurrence.m1)()
}

///|
/// The unnormalized moment. This helper is protected in C++.
pub fn[T : MomentBasedGaussianPrecision] GaussLaguerreTrigonometricBase::moment_(
  self : GaussLaguerreTrigonometricBase[T],
  n : @base.Size,
) -> T raise @base.QlError {
  self.recurrence.moment(n)
}

///|
/// The cached factorial. This helper is protected in C++.
pub fn[T : MomentBasedGaussianPrecision] GaussLaguerreTrigonometricBase::fact(
  self : GaussLaguerreTrigonometricBase[T],
  n : @base.Size,
) -> T raise @base.QlError {
  self.recurrence.fact(n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreTrigonometricBase[
  T,
] with fn mu_0(self) {
  GaussianOrthogonalPolynomial::mu_0(self.polynomial)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreTrigonometricBase[
  T,
] with fn alpha(self, n) {
  GaussianOrthogonalPolynomial::alpha(self.polynomial, n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreTrigonometricBase[
  T,
] with fn beta(self, n) {
  GaussianOrthogonalPolynomial::beta(self.polynomial, n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreTrigonometricBase[
  T,
] with fn w(self, x) {
  GaussianOrthogonalPolynomial::w(self.polynomial, x)
}

///|
pub struct GaussLaguerreCosinePolynomial[T] {
  priv base : GaussLaguerreTrigonometricBase[T]
}

///|
pub fn GaussLaguerreCosinePolynomial::new(
  u : Double,
) -> GaussLaguerreCosinePolynomial[Double] {
  GaussLaguerreCosinePolynomial::with_precision(u, x => x, x => x)
}

///|
pub fn[T : MomentBasedGaussianPrecision] GaussLaguerreCosinePolynomial::with_precision(
  u : Double,
  from_double : (Double) -> T,
  to_double : (T) -> Double,
) -> GaussLaguerreCosinePolynomial[T] {
  let denominator = 1.0 + u * u
  let m0 = 1.0 / denominator
  let normalization = 1.0 + m0
  let normalization_t = from_double(normalization)
  let base = GaussLaguerreTrigonometricBase::new(
    u,
    () => from_double(m0),
    () => from_double((1.0 - u * u) / (denominator * denominator)),
    (n, moment, fact) => (moment(n) + fact(n)) / normalization_t,
    x => @core_math.exp(-x) * (1.0 + @core_math.cos(u * x)) / normalization,
    from_double,
    to_double,
  )
  { base, }
}

///|
/// Exposes the C++ public base class as an independent copy of its caches (K0033).
pub fn[T] GaussLaguerreCosinePolynomial::base(
  self : GaussLaguerreCosinePolynomial[T],
) -> GaussLaguerreTrigonometricBase[T] {
  self.base.copy()
}

///|
pub fn[T] GaussLaguerreCosinePolynomial::moment(
  self : GaussLaguerreCosinePolynomial[T],
  n : @base.Size,
) -> T raise @base.QlError {
  self.base.moment(n)
}

///|
pub struct GaussLaguerreSinePolynomial[T] {
  priv base : GaussLaguerreTrigonometricBase[T]
}

///|
pub fn GaussLaguerreSinePolynomial::new(
  u : Double,
) -> GaussLaguerreSinePolynomial[Double] {
  GaussLaguerreSinePolynomial::with_precision(u, x => x, x => x)
}

///|
pub fn[T : MomentBasedGaussianPrecision] GaussLaguerreSinePolynomial::with_precision(
  u : Double,
  from_double : (Double) -> T,
  to_double : (T) -> Double,
) -> GaussLaguerreSinePolynomial[T] {
  let denominator = 1.0 + u * u
  let m0 = u / denominator
  let normalization = 1.0 + m0
  let normalization_t = from_double(normalization)
  let base = GaussLaguerreTrigonometricBase::new(
    u,
    () => from_double(m0),
    () => from_double(2.0 * u / (denominator * denominator)),
    (n, moment, fact) => (moment(n) + fact(n)) / normalization_t,
    x => @core_math.exp(-x) * (1.0 + @core_math.sin(u * x)) / normalization,
    from_double,
    to_double,
  )
  { base, }
}

///|
/// Exposes the C++ public base class as an independent copy of its caches (K0033).
pub fn[T] GaussLaguerreSinePolynomial::base(
  self : GaussLaguerreSinePolynomial[T],
) -> GaussLaguerreTrigonometricBase[T] {
  self.base.copy()
}

///|
pub fn[T] GaussLaguerreSinePolynomial::moment(
  self : GaussLaguerreSinePolynomial[T],
  n : @base.Size,
) -> T raise @base.QlError {
  self.base.moment(n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreCosinePolynomial[
  T,
] with fn mu_0(self) {
  GaussianOrthogonalPolynomial::mu_0(self.base)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreCosinePolynomial[
  T,
] with fn alpha(self, n) {
  GaussianOrthogonalPolynomial::alpha(self.base, n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreCosinePolynomial[
  T,
] with fn beta(self, n) {
  GaussianOrthogonalPolynomial::beta(self.base, n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreCosinePolynomial[
  T,
] with fn w(self, x) {
  GaussianOrthogonalPolynomial::w(self.base, x)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreSinePolynomial[
  T,
] with fn mu_0(self) {
  GaussianOrthogonalPolynomial::mu_0(self.base)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreSinePolynomial[
  T,
] with fn alpha(self, n) {
  GaussianOrthogonalPolynomial::alpha(self.base, n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreSinePolynomial[
  T,
] with fn beta(self, n) {
  GaussianOrthogonalPolynomial::beta(self.base, n)
}

///|
pub impl[T : MomentBasedGaussianPrecision] GaussianOrthogonalPolynomial for GaussLaguerreSinePolynomial[
  T,
] with fn w(self, x) {
  GaussianOrthogonalPolynomial::w(self.base, x)
}
