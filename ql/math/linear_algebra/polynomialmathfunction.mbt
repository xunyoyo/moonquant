// Ported from QuantLib v1.44 ql/math/polynomialmathfunction.hpp.
// Ported from QuantLib v1.44 ql/math/polynomialmathfunction.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi

///|
pub struct PolynomialFunction {
  order_ : Int32
  c_ : Array[Double]
  der_c_ : Array[Double]
  pr_c_ : Array[Double]
  k_ : Double
  eqs_ : Matrix
}

///|
pub fn PolynomialFunction::new(
  coeff : ArrayView[Double],
) -> PolynomialFunction raise @base.QlError {
  @base.ql_require(coeff.length() > 0, "empty coefficient vector")
  let order_ = coeff.length()
  let c_ = coeff.to_array()
  let der_c_ = Array::make(order_ - 1, 0.0)
  let pr_c_ = Array::make(order_, 0.0)
  for i in 0..<(order_ - 1) {
    pr_c_[i] = c_[i] / (i + 1).to_double()
    der_c_[i] = c_[i + 1] * (i + 1).to_double()
  }
  pr_c_[order_ - 1] = c_[order_ - 1] / order_.to_double()
  { order_, c_, der_c_, pr_c_, k_: 0.0, eqs_: Matrix::new(order_, order_), }
}

///|
pub fn PolynomialFunction::evaluate(
  self : PolynomialFunction,
  t : Double,
) -> Double {
  let mut result = 0.0
  let mut power = 1.0
  for i in 0..<self.order_ {
    result = result + self.c_[i] * power
    power = power * t
  }
  result
}

///|
pub fn PolynomialFunction::call(
  self : PolynomialFunction,
  t : Double,
) -> Double {
  self.evaluate(t)
}

///|
pub fn PolynomialFunction::derivative(
  self : PolynomialFunction,
  t : Double,
) -> Double {
  let mut result = 0.0
  let mut power = 1.0
  for i in 0..<(self.order_ - 1) {
    result = result + self.der_c_[i] * power
    power = power * t
  }
  result
}

///|
pub fn PolynomialFunction::primitive(
  self : PolynomialFunction,
  t : Double,
) -> Double {
  let mut result = self.k_
  let mut power = t
  for i in 0..<self.order_ {
    result = result + self.pr_c_[i] * power
    power = power * t
  }
  result
}

///|
pub fn PolynomialFunction::definite_integral(
  self : PolynomialFunction,
  t1 : Double,
  t2 : Double,
) -> Double {
  self.primitive(t2) - self.primitive(t1)
}

///|
pub fn PolynomialFunction::order(self : PolynomialFunction) -> Int32 {
  self.order_
}

///|
pub fn PolynomialFunction::coefficients(
  self : PolynomialFunction,
) -> Array[Double] {
  self.c_.copy()
}

///|
pub fn PolynomialFunction::derivative_coefficients(
  self : PolynomialFunction,
) -> Array[Double] {
  self.der_c_.copy()
}

///|
pub fn PolynomialFunction::primitive_coefficients(
  self : PolynomialFunction,
) -> Array[Double] {
  self.pr_c_.copy()
}

///|
fn PolynomialFunction::initialize_eqs(
  self : PolynomialFunction,
  t : Double,
  t2 : Double,
) -> Unit {
  let dt = t2 - t
  for i in 0..<self.order_ {
    let mut tau = 1.0
    for j in i..<self.order_ {
      tau = tau * dt
      // PascalTriangle::get(j + 1)[i], calculated without integer overflow for typical polynomial orders.
      let mut coefficient = 1.0
      for k in 0..<i {
        coefficient = coefficient *
          (j + 1 - k).to_double() /
          (k + 1).to_double()
      }
      self.eqs_.set((i, j), tau * coefficient / (j + 1).to_double())
    }
  }
}

///|
pub fn PolynomialFunction::definite_integral_coefficients(
  self : PolynomialFunction,
  t : Double,
  t2 : Double,
) -> Array[Double] raise @base.QlError {
  self.initialize_eqs(t, t2)
  let result = self.eqs_.mul_vector(QlArray::from_iter(self.c_.iter()))
  Array::makei(self.order_, i => result[i])
}

///|
pub fn PolynomialFunction::definite_derivative_coefficients(
  self : PolynomialFunction,
  t : Double,
  t2 : Double,
) -> Array[Double] raise @base.QlError {
  self.initialize_eqs(t, t2)
  let result = inverse(self.eqs_).mul_vector(QlArray::from_iter(self.c_.iter()))
  Array::makei(self.order_, i => result[i])
}
