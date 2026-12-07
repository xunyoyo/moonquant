// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/numericaldifferentiation.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/numericaldifferentiation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Klaus Spanderen

///|
/// Finite difference stencil placement.
pub(all) enum Scheme {
  Central
  Backward
  Forward
}

///|
/// Numerical differentiation on arbitrary offsets or a regular grid.
pub struct NumericalDifferentiation {
  priv offsets_ : @linear_algebra.QlArray
  priv weights_ : @linear_algebra.QlArray
  priv function_ : (Double) -> Double raise
}

///|
pub fn NumericalDifferentiation::new(
  function_ : (Double) -> Double raise,
  order_of_derivative : Int32,
  x_offsets : @linear_algebra.QlArray,
) -> NumericalDifferentiation raise @base.QlError {
  let weights = calc_weights(x_offsets, order_of_derivative)
  { offsets_: x_offsets.copy(), weights_: weights, function_, }
}

///|
pub fn NumericalDifferentiation::with_scheme(
  function_ : (Double) -> Double raise,
  order_of_derivative : Int32,
  step_size : Double,
  steps : Int32,
  scheme : Scheme,
) -> NumericalDifferentiation raise @base.QlError {
  let offsets = calc_offsets(step_size, steps, scheme)
  let weights = calc_weights(offsets, order_of_derivative)
  { offsets_: offsets, weights_: weights, function_, }
}

///|
pub fn NumericalDifferentiation::evaluate(
  self : NumericalDifferentiation,
  x : Double,
) -> Double raise {
  let mut result = 0.0
  for i in 0..<self.weights_.length() {
    if self.weights_[i].abs() > @base.QL_EPSILON * @base.QL_EPSILON {
      result += self.weights_[i] * (self.function_)(x + self.offsets_[i])
    }
  }
  result
}

///|
/// Returns a copy of offsets (K0033).
pub fn NumericalDifferentiation::offsets(
  self : NumericalDifferentiation,
) -> @linear_algebra.QlArray {
  self.offsets_.copy()
}

///|
/// Returns a copy of weights (K0033).
pub fn NumericalDifferentiation::weights(
  self : NumericalDifferentiation,
) -> @linear_algebra.QlArray {
  self.weights_.copy()
}

///|
fn calc_offsets(
  step_size : Double,
  steps : Int32,
  scheme : Scheme,
) -> @linear_algebra.QlArray raise @base.QlError {
  @base.ql_require(steps > 1, "number of steps must be greater than one")
  match scheme {
    Central =>
      @base.ql_require(
        steps > 2 && steps % 2 == 1,
        "number of steps must be an odd number greater than two",
      )
    Backward | Forward => ()
  }
  let offsets = FixedArray::makei(steps, fn(i) {
    match scheme {
      Central => (i - steps / 2).to_double() * step_size
      Backward => -(i.to_double() * step_size)
      Forward => i.to_double() * step_size
    }
  })
  @linear_algebra.QlArray::from_buffer(offsets)
}

///|
fn calc_weights(
  offsets : @linear_algebra.QlArray,
  derivative_order : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  let point_count = offsets.length()
  @base.ql_require(
    derivative_order >= 0 && point_count > derivative_order,
    "number of points must be greater than the order of the derivative",
  )
  let table = FixedArray::make(
    (derivative_order + 1) * point_count * point_count,
    0.0,
  )
  let at = fn(m : Int32, n : Int32, nu : Int32) -> Int32 {
    (m * point_count + n) * point_count + nu
  }
  table[at(0, 0, 0)] = 1.0
  let mut c1 = 1.0
  for n in 1..<point_count {
    let mut c2 = 1.0
    for nu in 0..<n {
      let c3 = offsets[n] - offsets[nu]
      c2 *= c3
      for
        m in 0..<(if n < derivative_order {
          n + 1
        } else {
          derivative_order + 1
        }) {
        let previous = table[at(m, n - 1, nu)]
        let derivative_term = if m > 0 {
          m.to_double() * table[at(m - 1, n - 1, nu)]
        } else {
          0.0
        }
        table[at(m, n, nu)] = (offsets[n] * previous - derivative_term) / c3
      }
    }
    for m in 0..<(derivative_order + 1) {
      let derivative_term = if m > 0 {
        m.to_double() * table[at(m - 1, n - 1, n - 1)]
      } else {
        0.0
      }
      table[at(m, n, n)] = c1 /
        c2 *
        (derivative_term - offsets[n - 1] * table[at(m, n - 1, n - 1)])
    }
    c1 = c2
  }
  let weights = FixedArray::makei(point_count, fn(i) {
    table[at(derivative_order, point_count - 1, i)]
  })
  @linear_algebra.QlArray::from_buffer(weights)
}
