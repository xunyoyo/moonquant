// Ported from QuantLib v1.44 ql/math/abcdmathfunction.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007, 2015 Ferdinando Ametrano
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2005, 2006 Klaus Spanderen
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Paolo Mazzocchi

///|
/// QuantLib's four-parameter abcd functional form.
pub struct AbcdMathFunction {
  priv a : Double
  priv b : Double
  priv c : Double
  priv d : Double
  priv coefficients : Array[Double]
  priv derivative_coefficients : Array[Double]
  priv da : Double
  priv db : Double
  priv pa : Double
  priv pb : Double
  priv k : Double
  priv dibc : Double
  priv diacplusbcc : Double
}

///|
pub fn AbcdMathFunction::new(
  a~ : Double = 0.002,
  b~ : Double = 0.001,
  c~ : Double = 0.16,
  d~ : Double = 0.0005,
) -> AbcdMathFunction raise @base.QlError {
  let coefficients = [a, b, c, d]
  AbcdMathFunction::from_coefficients(coefficients)
}

///|
pub fn AbcdMathFunction::from_coefficients(
  coefficients : ArrayView[Double],
) -> AbcdMathFunction raise @base.QlError {
  @base.ql_require(
    coefficients.length() >= 4,
    "abcd vector must have at least four elements",
  )
  let copied = coefficients.to_owned()
  let a = copied[0]
  let b = copied[1]
  let c = copied[2]
  let d = copied[3]
  let (da, db, pa, pb, k, dibc, diacplusbcc) = AbcdMathFunction::initialize_(
    a, b, c, d,
  )
  {
    a,
    b,
    c,
    d,
    coefficients: copied,
    derivative_coefficients: [da, db, c, 0.0],
    da,
    db,
    pa,
    pb,
    k,
    dibc,
    diacplusbcc,
  }
}

///|
fn AbcdMathFunction::initialize_(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> (Double, Double, Double, Double, Double, Double, Double) raise @base.QlError {
  AbcdMathFunction::validate(a, b, c, d)
  let da = b - c * a
  let db = -c * b
  let pa = -(a + b / c) / c
  let pb = -b / c
  let dibc = b / c
  let diacplusbcc = a / c + dibc / c
  (da, db, pa, pb, 0.0, dibc, diacplusbcc)
}

///|
pub fn AbcdMathFunction::validate(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(c > 0.0, "c must be positive")
  @base.ql_require(d >= 0.0, "d must be non negative")
  @base.ql_require(a + d >= 0.0, "a+d must be non negative")
  if b < 0.0 {
    let stationary = 1.0 / c - a / b
    if stationary >= 0.0 {
      @base.ql_require(
        b >= -(d * c) / @core_math.exp(c * a / b - 1.0),
        "negative function value at stationary point",
      )
    }
  }
}

///|
pub fn AbcdMathFunction::evaluate(
  self : AbcdMathFunction,
  t : Double,
) -> Double {
  if t < 0.0 {
    0.0
  } else {
    (self.a + self.b * t) * @core_math.exp(-self.c * t) + self.d
  }
}

///|
pub fn AbcdMathFunction::maximum_location(self : AbcdMathFunction) -> Double {
  if self.b == 0.0 {
    if self.a >= 0.0 {
      0.0
    } else {
      @base.QL_MAX_REAL
    }
  } else {
    let stationary = 1.0 / self.c - self.a / self.b
    if stationary > 0.0 {
      stationary
    } else {
      0.0
    }
  }
}

///|
pub fn AbcdMathFunction::maximum_value(self : AbcdMathFunction) -> Double {
  if self.b == 0.0 || self.a <= 0.0 {
    self.d
  } else {
    self.evaluate(self.maximum_location())
  }
}

///|
pub fn AbcdMathFunction::long_term_value(self : AbcdMathFunction) -> Double {
  self.d
}

///|
pub fn AbcdMathFunction::derivative(
  self : AbcdMathFunction,
  t : Double,
) -> Double {
  if t < 0.0 {
    0.0
  } else {
    (self.da + self.db * t) * @core_math.exp(-self.c * t)
  }
}

///|
pub fn AbcdMathFunction::primitive(
  self : AbcdMathFunction,
  t : Double,
) -> Double {
  if t < 0.0 {
    0.0
  } else {
    (self.pa + self.pb * t) * @core_math.exp(-self.c * t) + self.d * t + self.k
  }
}

///|
pub fn AbcdMathFunction::definite_integral(
  self : AbcdMathFunction,
  t1 : Double,
  t2 : Double,
) -> Double {
  self.primitive(t2) - self.primitive(t1)
}

///|
pub fn AbcdMathFunction::a(self : AbcdMathFunction) -> Double {
  self.a
}

///|
pub fn AbcdMathFunction::b(self : AbcdMathFunction) -> Double {
  self.b
}

///|
pub fn AbcdMathFunction::c(self : AbcdMathFunction) -> Double {
  self.c
}

///|
pub fn AbcdMathFunction::d(self : AbcdMathFunction) -> Double {
  self.d
}

///|
pub fn AbcdMathFunction::coefficients(self : AbcdMathFunction) -> Array[Double] {
  self.coefficients.copy()
}

///|
pub fn AbcdMathFunction::derivative_coefficients(
  self : AbcdMathFunction,
) -> Array[Double] {
  self.derivative_coefficients.copy()
}

///|
pub fn AbcdMathFunction::definite_integral_coefficients(
  self : AbcdMathFunction,
  t : Double,
  t2 : Double,
) -> Array[Double] {
  let dt = t2 - t
  let expcdt = @core_math.exp(-self.c * dt)
  [
    self.diacplusbcc - (self.diacplusbcc + self.dibc * dt) * expcdt,
    self.dibc * (1.0 - expcdt),
    self.c,
    self.d * dt,
  ]
}

///|
pub fn AbcdMathFunction::definite_derivative_coefficients(
  self : AbcdMathFunction,
  t : Double,
  t2 : Double,
) -> Array[Double] {
  let dt = t2 - t
  let expcdt = @core_math.exp(-self.c * dt)
  let b = self.b * self.c / (1.0 - expcdt)
  let a = (self.a * self.c - self.b + b * dt * expcdt) / (1.0 - expcdt)
  [a, b, self.c, self.d / dt]
}
