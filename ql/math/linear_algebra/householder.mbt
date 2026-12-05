// Ported from QuantLib v1.44 ql/math/matrixutilities/householder.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/householder.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2024 Klaus Spanderen

///|
pub struct HouseholderTransformation {
  v : QlArray
}

///|
pub fn HouseholderTransformation::new(v : QlArray) -> HouseholderTransformation {
  { v: v.copy(), }
}

///|
pub fn HouseholderTransformation::apply(
  self : HouseholderTransformation,
  x : QlArray,
) -> QlArray raise @base.QlError {
  x.sub_checked(self.v.mul_scalar(2.0 * self.v.dot_product(x)))
}

///|
pub fn HouseholderTransformation::getMatrix(
  self : HouseholderTransformation,
) -> Matrix raise @base.QlError {
  let unit = self.v.div_scalar(self.v.norm2())
  let n = unit.length()
  let result = Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      result.set(
        (i, j),
        (if i == j { 1.0 } else { 0.0 }) - 2.0 * unit[i] * unit[j],
      )
    }
  }
  result
}

///|
pub struct HouseholderReflection {
  e : QlArray
}

///|
pub fn HouseholderReflection::new(e : QlArray) -> HouseholderReflection {
  { e: e.copy(), }
}

///|
pub fn HouseholderReflection::reflectionVector(
  self : HouseholderReflection,
  a : QlArray,
) -> QlArray raise @base.QlError {
  let na = a.norm2()
  @base.ql_require(na > 0.0, "vector of length zero given")
  let a_dot_e = a.dot_product(self.e)
  let a1 = self.e.mul_scalar(a_dot_e)
  let a2 = a.sub_checked(a1)
  let eps = a2.dot_product(a2) / (a_dot_e * a_dot_e)
  if eps < @base.QL_EPSILON * @base.QL_EPSILON {
    QlArray::new(a.length())
  } else if eps < 1.0e-4 {
    let eps2 = eps * eps
    let eps3 = eps * eps2
    let eps4 = eps2 * eps2
    a2
    .sub_checked(
      a1.mul_scalar(eps / 2.0 - eps2 / 8.0 + eps3 / 16.0 - 5.0 / 128.0 * eps4),
    )
    .div_scalar(
      a_dot_e * (eps + eps2 / 4.0 - eps3 / 8.0 + 5.0 / 64.0 * eps4).sqrt(),
    )
  } else {
    let c = a.sub_checked(self.e.mul_scalar(na))
    c.div_scalar(c.norm2())
  }
}

///|
pub fn HouseholderReflection::apply(
  self : HouseholderReflection,
  a : QlArray,
) -> QlArray raise @base.QlError {
  HouseholderTransformation::new(self.reflectionVector(a)).apply(a)
}
