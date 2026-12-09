// Ported from QuantLib v1.44 ql/termstructures/volatility/abcd.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/abcd.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2005, 2006 Klaus Spanderen
// Copyright (C) 2007 Giorgio Facchinetti

///|
/// Abcd functional form for instantaneous volatility.
pub struct AbcdFunction {
  function_ : @math.AbcdMathFunction
}

///|
pub fn AbcdFunction::new(
  a~ : Double = -0.06,
  b~ : Double = 0.17,
  c~ : Double = 0.54,
  d~ : Double = 0.17,
) -> AbcdFunction raise @base.QlError {
  { function_: @math.AbcdMathFunction::new(a~, b~, c~, d~), }
}

///|
pub fn AbcdFunction::evaluate(self : AbcdFunction, t : Double) -> Double {
  self.function_.evaluate(t)
}

///|
/// Provides the base-class view, including its one-argument primitive.
pub fn AbcdFunction::as_abcd_math_function(
  self : AbcdFunction,
) -> @math.AbcdMathFunction {
  self.function_
}

///|
pub fn AbcdFunction::a(self : AbcdFunction) -> Double {
  self.function_.a()
}

///|
pub fn AbcdFunction::b(self : AbcdFunction) -> Double {
  self.function_.b()
}

///|
pub fn AbcdFunction::c(self : AbcdFunction) -> Double {
  self.function_.c()
}

///|
pub fn AbcdFunction::d(self : AbcdFunction) -> Double {
  self.function_.d()
}

///|
pub fn AbcdFunction::coefficients(self : AbcdFunction) -> Array[Double] {
  self.function_.coefficients()
}

///|
pub fn AbcdFunction::derivative_coefficients(
  self : AbcdFunction,
) -> Array[Double] {
  self.function_.derivative_coefficients()
}

///|
pub fn AbcdFunction::derivative(self : AbcdFunction, t : Double) -> Double {
  self.function_.derivative(t)
}

///|
pub fn AbcdFunction::definite_integral(
  self : AbcdFunction,
  t1 : Double,
  t2 : Double,
) -> Double {
  self.function_.definite_integral(t1, t2)
}

///|
pub fn AbcdFunction::definite_integral_coefficients(
  self : AbcdFunction,
  t1 : Double,
  t2 : Double,
) -> Array[Double] {
  self.function_.definite_integral_coefficients(t1, t2)
}

///|
pub fn AbcdFunction::definite_derivative_coefficients(
  self : AbcdFunction,
  t1 : Double,
  t2 : Double,
) -> Array[Double] {
  self.function_.definite_derivative_coefficients(t1, t2)
}

///|
pub fn AbcdFunction::validate(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit raise @base.QlError {
  @math.AbcdMathFunction::validate(a, b, c, d)
}

///|
pub fn AbcdFunction::maximum_location(self : AbcdFunction) -> Double {
  self.function_.maximum_location()
}

///|
pub fn AbcdFunction::maximum_volatility(self : AbcdFunction) -> Double {
  self.maximum_value()
}

///|
pub fn AbcdFunction::maximum_value(self : AbcdFunction) -> Double {
  self.function_.maximum_value()
}

///|
pub fn AbcdFunction::short_term_volatility(self : AbcdFunction) -> Double {
  self.function_.evaluate(0.0)
}

///|
pub fn AbcdFunction::long_term_volatility(self : AbcdFunction) -> Double {
  self.long_term_value()
}

///|
pub fn AbcdFunction::long_term_value(self : AbcdFunction) -> Double {
  self.function_.long_term_value()
}

///|
pub fn AbcdFunction::covariance(
  self : AbcdFunction,
  time : Double,
  fixing_t : Double,
  fixing_s : Double,
) -> Double {
  self.instantaneous_covariance(time, fixing_t, fixing_s)
}

///|
/// Integrates the covariance up to the earlier fixing time.
pub fn AbcdFunction::integrated_covariance(
  self : AbcdFunction,
  t1 : Double,
  t2 : Double,
  fixing_t : Double,
  fixing_s : Double,
) -> Double raise @base.QlError {
  if !(t1 <= t2) {
    @base.ql_require(
      false,
      "integrations bounds (\{t1},\{t2}) are in reverse order",
    )
  }
  let cutoff = if fixing_t < fixing_s { fixing_t } else { fixing_s }
  if t1 >= cutoff {
    0.0
  } else {
    let upper = if cutoff < t2 { cutoff } else { t2 }
    self.primitive(upper, fixing_t, fixing_s) -
    self.primitive(t1, fixing_t, fixing_s)
  }
}

///|
pub fn AbcdFunction::volatility(
  self : AbcdFunction,
  t_min : Double,
  t_max : Double,
  fixing_time : Double,
) -> Double raise @base.QlError {
  if t_max == t_min {
    AbcdFunction::instantaneous_volatility(self, t_max, fixing_time)
  } else {
    @base.ql_require(t_max > t_min, "tMax must be > tMin")
    (AbcdFunction::variance(self, t_min, t_max, fixing_time) / (t_max - t_min)).sqrt()
  }
}

///|
pub fn AbcdFunction::variance(
  self : AbcdFunction,
  t_min : Double,
  t_max : Double,
  fixing_time : Double,
) -> Double raise @base.QlError {
  self.integrated_covariance(t_min, t_max, fixing_time, fixing_time)
}

///|
pub fn AbcdFunction::instantaneous_volatility(
  self : AbcdFunction,
  time : Double,
  fixing_time : Double,
) -> Double {
  AbcdFunction::instantaneous_variance(self, time, fixing_time).sqrt()
}

///|
pub fn AbcdFunction::instantaneous_variance(
  self : AbcdFunction,
  time : Double,
  fixing_time : Double,
) -> Double {
  AbcdFunction::instantaneous_covariance(self, time, fixing_time, fixing_time)
}

///|
pub fn AbcdFunction::instantaneous_covariance(
  self : AbcdFunction,
  time : Double,
  fixing_t : Double,
  fixing_s : Double,
) -> Double {
  self.function_.evaluate(fixing_t - time) *
  self.function_.evaluate(fixing_s - time)
}

///|
pub fn AbcdFunction::primitive(
  self : AbcdFunction,
  time : Double,
  fixing_t : Double,
  fixing_s : Double,
) -> Double {
  let a = self.function_.a()
  let b = self.function_.b()
  let c = self.function_.c()
  let d = self.function_.d()
  if fixing_t < time || fixing_s < time {
    0.0
  } else if @math.close(c, 0.0) {
    let v = a + d
    time *
    (
      v * v +
      v * b * fixing_s +
      v * b * fixing_t -
      v * b * time +
      b * b * fixing_s * fixing_t -
      0.5 * b * b * time * (fixing_s + fixing_t) +
      b * b * time * time / 3.0
    )
  } else {
    let k1 = @core_math.exp(c * time)
    let k2 = @core_math.exp(c * fixing_s)
    let k3 = @core_math.exp(c * fixing_t)
    (
      b *
      b *
      (
        -1.0 -
        2.0 * c * c * fixing_s * fixing_t -
        c * (fixing_s + fixing_t) +
        k1 *
        k1 *
        (
          1.0 +
          c * (fixing_s + fixing_t - 2.0 * time) +
          2.0 * c * c * (fixing_s - time) * (fixing_t - time)
        )
      ) +
      2.0 *
      c *
      c *
      (
        2.0 * d * a * (k2 + k3) * (k1 - 1.0) +
        a * a * (k1 * k1 - 1.0) +
        2.0 * c * d * d * k2 * k3 * time
      ) +
      2.0 *
      b *
      c *
      (
        a *
        (
          -1.0 -
          c * (fixing_s + fixing_t) +
          k1 * k1 * (1.0 + c * (fixing_s + fixing_t - 2.0 * time))
        ) -
        2.0 *
        d *
        (
          k3 * (1.0 + c * fixing_s) +
          k2 * (1.0 + c * fixing_t) -
          k1 * k3 * (1.0 + c * (fixing_s - time)) -
          k1 * k2 * (1.0 + c * (fixing_t - time))
        )
      )
    ) /
    (4.0 * c * c * c * k2 * k3)
  }
}

///|
pub struct AbcdSquared {
  abcd_ : AbcdFunction
  t_ : Double
  s_ : Double
}

///|
pub fn AbcdSquared::new(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  t : Double,
  s : Double,
) -> AbcdSquared raise @base.QlError {
  { abcd_: AbcdFunction::new(a~, b~, c~, d~), t_: t, s_: s, }
}

///|
pub fn AbcdSquared::evaluate(self : AbcdSquared, time : Double) -> Double {
  self.abcd_.covariance(time, self.t_, self.s_)
}

///|
pub fn abcd_black_volatility(
  time : Double,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Double raise @base.QlError {
  let model = AbcdFunction::new(a~, b~, c~, d~)
  AbcdFunction::volatility(model, 0.0, time, time)
}
