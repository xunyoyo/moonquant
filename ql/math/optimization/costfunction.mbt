// Ported from QuantLib v1.44 ql/math/optimization/costfunction.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2015 Peter Caspers

///|
/// Cost function inputs are read-only. Derivative buffers are writable outputs.
pub(open) trait CostFunction {
  fn value(Self, @linear_algebra.QlArray) -> Double raise @base.QlError = _
  fn values(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn gradient(Self, @linear_algebra.QlArray, @linear_algebra.QlArray) -> Unit raise @base.QlError = _
  fn value_and_gradient(Self, @linear_algebra.QlArray, @linear_algebra.QlArray) -> Double raise @base.QlError = _
  fn jacobian(Self, @linear_algebra.Matrix, @linear_algebra.QlArray) -> Unit raise @base.QlError = _
  fn values_and_jacobian(Self, @linear_algebra.Matrix, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
  fn finite_difference_epsilon(Self) -> Double = _
}

///|
impl CostFunction with fn value(self, x) {
  let values = self.values(x)
  let mut sum = 0.0
  for y in values.iter() {
    sum += y * y
  }
  (sum / values.length().to_double()).sqrt()
}

///|
impl CostFunction with fn gradient(self, grad, x) {
  let eps = self.finite_difference_epsilon()
  let xx = x.copy()
  for i in 0..<x.length() {
    xx[i] = xx[i] + eps
    let plus = self.value(xx)
    xx[i] = xx[i] - 2.0 * eps
    let minus = self.value(xx)
    grad.set_checked(i, 0.5 * (plus - minus) / eps)
    xx[i] = x[i]
  }
}

///|
impl CostFunction with fn value_and_gradient(self, grad, x) {
  self.gradient(grad, x)
  self.value(x)
}

///|
impl CostFunction with fn jacobian(self, jac, x) {
  let eps = self.finite_difference_epsilon()
  let xx = x.copy()
  for i in 0..<x.length() {
    xx[i] = xx[i] + eps
    let plus = self.values(xx).copy()
    xx[i] = xx[i] - 2.0 * eps
    let minus = self.values(xx)
    for j in 0..<plus.length() {
      jac.set_checked(j, i, 0.5 * (plus[j] - minus.get_checked(j)) / eps)
    }
    xx[i] = x[i]
  }
}

///|
impl CostFunction with fn values_and_jacobian(self, jac, x) {
  self.jacobian(jac, x)
  self.values(x)
}

///|
impl CostFunction with fn finite_difference_epsilon(_) {
  1.0e-8
}

///|
pub struct SimpleCostFunction {
  priv evaluate_values : (@linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
}

///|
pub fn SimpleCostFunction::new(
  values : (@linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError,
) -> SimpleCostFunction {
  { evaluate_values: values, }
}

///|
pub impl CostFunction for SimpleCostFunction with fn values(self, x) {
  (self.evaluate_values)(x).copy()
}

///|
pub(open) trait ParametersTransformation {
  fn direct(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn inverse(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
}
