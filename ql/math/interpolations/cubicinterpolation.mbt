// Ported from QuantLib v1.44 ql/math/interpolations/cubicinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré
// Copyright (C) 2004, 2008, 2009, 2011 Ferdinando Ametrano
// Copyright (C) 2009 Sylvain Bertrand
// Copyright (C) 2013 Peter Caspers
// Copyright (C) 2016 Nicholas Bertocchi

///|
/// Derivative approximation used by cubic interpolation.
#derive(Eq)
pub(all) enum DerivativeApprox {
  Spline
  SplineOM1
  SplineOM2
  FourthOrder
  Parabolic
  FritschButland
  Akima
  Kruger
  Harmonic
}

///|
/// End condition used by cubic splines.
#derive(Eq)
pub(all) enum BoundaryCondition {
  NotAKnot
  FirstDerivative
  SecondDerivative
  Periodic
  Lagrange
}

///|
/// Coefficients and data shared by cubic interpolation implementations.
pub struct CubicInterpolationBaseImpl {
  priv primitive_constants : Array[Double]
  priv a_coefficients : Array[Double]
  priv b_coefficients : Array[Double]
  priv c_coefficients : Array[Double]
  priv monotonicity_adjustments : Array[Bool]
  priv left_value : Array[Double]
  priv right_value : Array[Double]
}

///|
/// Creates coefficient storage for `n` interpolation points.
pub fn CubicInterpolationBaseImpl::new(
  n : Int32,
  left_condition_value : Double,
  right_condition_value : Double,
) -> CubicInterpolationBaseImpl {
  {
    primitive_constants: Array::make(n - 1, 0.0),
    a_coefficients: Array::make(n - 1, 0.0),
    b_coefficients: Array::make(n - 1, 0.0),
    c_coefficients: Array::make(n - 1, 0.0),
    monotonicity_adjustments: Array::make(n, false),
    left_value: [left_condition_value],
    right_value: [right_condition_value],
  }
}

///|
pub fn CubicInterpolationBaseImpl::primitive_constants(
  self : CubicInterpolationBaseImpl,
) -> ArrayView[Double] {
  self.primitive_constants[:]
}

///|
pub fn CubicInterpolationBaseImpl::a_coefficients(
  self : CubicInterpolationBaseImpl,
) -> ArrayView[Double] {
  self.a_coefficients[:]
}

///|
pub fn CubicInterpolationBaseImpl::b_coefficients(
  self : CubicInterpolationBaseImpl,
) -> ArrayView[Double] {
  self.b_coefficients[:]
}

///|
pub fn CubicInterpolationBaseImpl::c_coefficients(
  self : CubicInterpolationBaseImpl,
) -> ArrayView[Double] {
  self.c_coefficients[:]
}

///|
pub fn CubicInterpolationBaseImpl::monotonicity_adjustments(
  self : CubicInterpolationBaseImpl,
) -> ArrayView[Bool] {
  self.monotonicity_adjustments[:]
}

///|
pub fn CubicInterpolationBaseImpl::update_left_condition_value(
  self : CubicInterpolationBaseImpl,
  value : Double,
) -> Unit {
  self.left_value[0] = value
}

///|
pub fn CubicInterpolationBaseImpl::update_right_condition_value(
  self : CubicInterpolationBaseImpl,
  value : Double,
) -> Unit {
  self.right_value[0] = value
}

///|
/// Cubic interpolation over discrete data points.
priv struct CubicInterpolationImpl {
  priv template : TemplateImpl
  priv base : CubicInterpolationBaseImpl
  priv n : Int32
  priv approximation : DerivativeApprox
  priv monotonic : Bool
  priv left_condition : BoundaryCondition
  priv right_condition : BoundaryCondition
  priv temporary : Array[Double]
  priv widths : Array[Double]
  priv slopes : Array[Double]
  priv tridiagonal : @tridiagonal.TridiagonalOperator
}

///|
fn CubicInterpolationImpl::new(
  x : Array[Double],
  y : Array[Double],
  approximation : DerivativeApprox,
  monotonic : Bool,
  left_condition : BoundaryCondition,
  left_condition_value : Double,
  right_condition : BoundaryCondition,
  right_condition_value : Double,
) -> CubicInterpolationImpl raise @base.QlError {
  let template = TemplateImpl::new(x, y, required_points=2)
  let n = x.length()
  @base.ql_require(
    (!(left_condition == Lagrange) && !(right_condition == Lagrange)) || n >= 4,
    "Lagrange boundary condition requires at least 4 points ({n} are given)",
  )
  @base.ql_require(
    !(approximation == Akima) || n >= 4,
    "Akima approximation requires at least 4 points ({n} are given)",
  )
  {
    template,
    base: CubicInterpolationBaseImpl::new(
      n, left_condition_value, right_condition_value,
    ),
    n,
    approximation,
    monotonic,
    left_condition,
    right_condition,
    temporary: Array::make(n, 0.0),
    widths: Array::make(n - 1, 0.0),
    slopes: Array::make(n - 1, 0.0),
    tridiagonal: @tridiagonal.TridiagonalOperator::new(size=n),
  }
}

///|
/// Recomputes derivatives, polynomial coefficients, and primitive constants.
impl InterpolationImpl for CubicInterpolationImpl with fn update(
  self : CubicInterpolationImpl,
) -> Unit raise @base.QlError {
  let x = self.template.x_values()
  let y = self.template.y_values()
  for i in 0..<(self.n - 1) {
    self.widths[i] = x[i + 1] - x[i]
    self.slopes[i] = (y[i + 1] - y[i]) / self.widths[i]
  }
  match self.approximation {
    Spline => self.update_spline(x, y)
    SplineOM1 => self.update_spline_overshooting_minimization(x, y, true)
    SplineOM2 => self.update_spline_overshooting_minimization(x, y, false)
    FourthOrder =>
      if self.n == 2 {
        self.temporary[0] = self.slopes[0]
        self.temporary[1] = self.slopes[0]
      } else {
        @base.ql_fail("FourthOrder not implemented yet")
      }
    Parabolic => self.update_parabolic()
    FritschButland => self.update_fritsch_butland()
    Akima => self.update_akima()
    Kruger => self.update_kruger()
    Harmonic => self.update_harmonic()
  }
  self.apply_monotonicity_filter()
  self.update_coefficients(y)
}

///|
fn CubicInterpolationImpl::update_spline(
  self : CubicInterpolationImpl,
  x : Array[Double],
  y : Array[Double],
) -> Unit raise @base.QlError {
  for i in 1..<(self.n - 1) {
    self.tridiagonal.set_mid_row(
      i,
      self.widths[i],
      2.0 * (self.widths[i] + self.widths[i - 1]),
      self.widths[i - 1],
    )
    self.temporary[i] = 3.0 *
      (
        self.widths[i] * self.slopes[i - 1] +
        self.widths[i - 1] * self.slopes[i]
      )
  }
  match self.left_condition {
    NotAKnot => {
      self.tridiagonal.set_first_row(
        self.widths[1] * (self.widths[1] + self.widths[0]),
        (self.widths[0] + self.widths[1]) * (self.widths[0] + self.widths[1]),
      )
      self.temporary[0] = self.slopes[0] *
        self.widths[1] *
        (2.0 * self.widths[1] + 3.0 * self.widths[0]) +
        self.slopes[1] * self.widths[0] * self.widths[0]
    }
    FirstDerivative => {
      self.tridiagonal.set_first_row(1.0, 0.0)
      self.temporary[0] = self.base.left_value[0]
    }
    SecondDerivative => {
      self.tridiagonal.set_first_row(2.0, 1.0)
      self.temporary[0] = 3.0 * self.slopes[0] -
        self.base.left_value[0] * self.widths[0] / 2.0
    }
    Periodic => @base.ql_fail("this end condition is not implemented yet")
    Lagrange => {
      self.tridiagonal.set_first_row(1.0, 0.0)
      self.temporary[0] = cubic_interpolating_polynomial_derivative(
        x[0],
        x[1],
        x[2],
        x[3],
        y[0],
        y[1],
        y[2],
        y[3],
        x[0],
      )
    }
  }
  let last = self.n - 1
  match self.right_condition {
    NotAKnot => {
      self.tridiagonal.set_last_row(
        -(self.widths[last - 1] + self.widths[last - 2]) *
        (self.widths[last - 1] + self.widths[last - 2]),
        -self.widths[last - 2] * (self.widths[last - 2] + self.widths[last - 1]),
      )
      self.temporary[last] = -self.slopes[last - 2] *
        self.widths[last - 1] *
        self.widths[last - 1] -
        self.slopes[last - 1] *
        self.widths[last - 2] *
        (3.0 * self.widths[last - 1] + 2.0 * self.widths[last - 2])
    }
    FirstDerivative => {
      self.tridiagonal.set_last_row(0.0, 1.0)
      self.temporary[last] = self.base.right_value[0]
    }
    SecondDerivative => {
      self.tridiagonal.set_last_row(1.0, 2.0)
      self.temporary[last] = 3.0 * self.slopes[last - 1] +
        self.base.right_value[0] * self.widths[last - 1] / 2.0
    }
    Periodic => @base.ql_fail("this end condition is not implemented yet")
    Lagrange => {
      self.tridiagonal.set_last_row(0.0, 1.0)
      self.temporary[last] = cubic_interpolating_polynomial_derivative(
        x[last - 3],
        x[last - 2],
        x[last - 1],
        x[last],
        y[last - 3],
        y[last - 2],
        y[last - 1],
        y[last],
        x[last],
      )
    }
  }
  let right_hand_side = @linear_algebra.QlArray::from_iter(
    self.temporary.iter(),
  )
  let solution = @linear_algebra.QlArray::new(self.n)
  self.tridiagonal.solve_for_into(right_hand_side, solution)
  for i in 0..<self.n {
    self.temporary[i] = solution[i]
  }
}

///|
fn CubicInterpolationImpl::update_spline_overshooting_minimization(
  self : CubicInterpolationImpl,
  _x : Array[Double],
  y : Array[Double],
  minimize_first_derivative : Bool,
) -> Unit raise @base.QlError {
  let n = self.n
  if n == 2 {
    self.temporary[0] = self.slopes[0]
    self.temporary[1] = self.slopes[0]
  } else {
    self.update_spline_overshooting_matrices(y, minimize_first_derivative)
  }
}

///|
fn CubicInterpolationImpl::update_spline_overshooting_matrices(
  self : CubicInterpolationImpl,
  y : Array[Double],
  minimize_first_derivative : Bool,
) -> Unit raise @base.QlError {
  let n = self.n
  let interior = n - 2
  let t = dense_matrix(interior, n)
  let s = dense_matrix(interior, n)
  for i in 0..<interior {
    t[i][i] = self.widths[i] / 6.0
    t[i][i + 1] = (self.widths[i] + self.widths[i + 1]) / 3.0
    t[i][i + 2] = self.widths[i + 1] / 6.0
    s[i][i] = 1.0 / self.widths[i]
    s[i][i + 1] = -(1.0 / self.widths[i + 1] + 1.0 / self.widths[i])
    s[i][i + 2] = 1.0 / self.widths[i + 1]
  }
  let upper = dense_matrix(n, 2)
  upper[0][0] = 1.0
  upper[n - 1][1] = 1.0
  let selector = dense_matrix(n, interior)
  for i in 0..<interior {
    selector[i + 1][i] = 1.0
  }
  let z = dense_multiply(selector, dense_inverse(dense_multiply(t, selector)))
  let identity = dense_matrix(n, n)
  for i in 0..<n {
    identity[i][i] = 1.0
  }
  let v = dense_multiply(dense_subtract(identity, dense_multiply(z, t)), upper)
  let w = dense_multiply(z, s)
  let q = dense_matrix(n, n)
  let scale = 1.0 / (n - 1).to_double()
  let edge_weight = if minimize_first_derivative { 7.0 / 8.0 } else { 0.5 }
  q[0][0] = scale *
    cubic_width_measure(self.widths[0], minimize_first_derivative)
  q[0][1] = edge_weight *
    scale *
    cubic_width_measure(self.widths[0], minimize_first_derivative)
  for i in 1..<(n - 1) {
    q[i][i - 1] = edge_weight *
      scale *
      cubic_width_measure(self.widths[i - 1], minimize_first_derivative)
    q[i][i] = scale *
      (
        cubic_width_measure(self.widths[i], minimize_first_derivative) +
        cubic_width_measure(self.widths[i - 1], minimize_first_derivative)
      )
    q[i][i + 1] = edge_weight *
      scale *
      cubic_width_measure(self.widths[i], minimize_first_derivative)
  }
  q[n - 1][n - 2] = edge_weight *
    scale *
    cubic_width_measure(self.widths[n - 2], minimize_first_derivative)
  q[n - 1][n - 1] = scale *
    cubic_width_measure(self.widths[n - 2], minimize_first_derivative)
  let v_transpose = dense_transpose(v)
  let qv = dense_multiply(q, v)
  let correction = dense_multiply(
    dense_multiply(v, dense_inverse(dense_multiply(v_transpose, qv))),
    dense_multiply(v_transpose, q),
  )
  let j = dense_multiply(dense_subtract(identity, correction), w)
  let d = dense_vector_multiply(j, y)
  for i in 0..<(n - 1) {
    self.temporary[i] = (y[i + 1] - y[i]) / self.widths[i] -
      (2.0 * d[i] + d[i + 1]) * self.widths[i] / 6.0
  }
  self.temporary[n - 1] = self.temporary[n - 2] +
    d[n - 2] * self.widths[n - 2] +
    (d[n - 1] - d[n - 2]) * self.widths[n - 2] / 2.0
}

///|
fn cubic_width_measure(width : Double, first_derivative : Bool) -> Double {
  if first_derivative {
    width * width * width
  } else {
    width
  }
}

///|
fn dense_matrix(rows : Int32, columns : Int32) -> Array[Array[Double]] {
  Array::makei(rows, _ => Array::make(columns, 0.0))
}

///|
fn dense_multiply(
  left : Array[Array[Double]],
  right : Array[Array[Double]],
) -> Array[Array[Double]] {
  let rows = left.length()
  let inner = right.length()
  let columns = right[0].length()
  let result = dense_matrix(rows, columns)
  for i in 0..<rows {
    for k in 0..<inner {
      let left_value = left[i][k]
      for j in 0..<columns {
        result[i][j] = result[i][j] + left_value * right[k][j]
      }
    }
  }
  result
}

///|
fn dense_transpose(matrix : Array[Array[Double]]) -> Array[Array[Double]] {
  let result = dense_matrix(matrix[0].length(), matrix.length())
  for i in 0..<matrix.length() {
    for j in 0..<matrix[i].length() {
      result[j][i] = matrix[i][j]
    }
  }
  result
}

///|
fn dense_subtract(
  left : Array[Array[Double]],
  right : Array[Array[Double]],
) -> Array[Array[Double]] {
  let result = dense_matrix(left.length(), left[0].length())
  for i in 0..<left.length() {
    for j in 0..<left[i].length() {
      result[i][j] = left[i][j] - right[i][j]
    }
  }
  result
}

///|
fn dense_inverse(
  matrix : Array[Array[Double]],
) -> Array[Array[Double]] raise @base.QlError {
  let n = matrix.length()
  let work = dense_matrix(n, 2 * n)
  for i in 0..<n {
    for j in 0..<n {
      work[i][j] = matrix[i][j]
    }
    work[i][n + i] = 1.0
  }
  for column in 0..<n {
    let mut pivot = column
    for row in (column + 1)..<n {
      if work[row][column].abs() > work[pivot][column].abs() {
        pivot = row
      }
    }
    @base.ql_require(
      work[pivot][column] != 0.0,
      "singular cubic spline minimization matrix",
    )
    if pivot != column {
      let row = work[column]
      work[column] = work[pivot]
      work[pivot] = row
    }
    let pivot_value = work[column][column]
    for j in 0..<(2 * n) {
      work[column][j] = work[column][j] / pivot_value
    }
    for row in 0..<n {
      if row != column {
        let factor = work[row][column]
        for j in 0..<(2 * n) {
          work[row][j] = work[row][j] - factor * work[column][j]
        }
      }
    }
  }
  let result = dense_matrix(n, n)
  for i in 0..<n {
    for j in 0..<n {
      result[i][j] = work[i][n + j]
    }
  }
  result
}

///|
fn dense_vector_multiply(
  matrix : Array[Array[Double]],
  vector : Array[Double],
) -> Array[Double] {
  Array::makei(matrix.length(), i => {
    for j = 0, sum = 0.0; j < vector.length(); {
      continue j + 1, sum + matrix[i][j] * vector[j]
    } nobreak {
      sum
    }
  })
}

///|
fn CubicInterpolationImpl::update_parabolic(
  self : CubicInterpolationImpl,
) -> Unit {
  if self.n == 2 {
    self.temporary[0] = self.slopes[0]
    self.temporary[1] = self.slopes[0]
  } else {
    for i in 1..<(self.n - 1) {
      self.temporary[i] = (
          self.widths[i - 1] * self.slopes[i] +
          self.widths[i] * self.slopes[i - 1]
        ) /
        (self.widths[i] + self.widths[i - 1])
    }
    self.temporary[0] = (
        (2.0 * self.widths[0] + self.widths[1]) * self.slopes[0] -
        self.widths[0] * self.slopes[1]
      ) /
      (self.widths[0] + self.widths[1])
    let last = self.n - 1
    self.temporary[last] = (
        (2.0 * self.widths[last - 1] + self.widths[last - 2]) *
        self.slopes[last - 1] -
        self.widths[last - 1] * self.slopes[last - 2]
      ) /
      (self.widths[last - 1] + self.widths[last - 2])
  }
}

///|
fn CubicInterpolationImpl::update_fritsch_butland(
  self : CubicInterpolationImpl,
) -> Unit {
  if self.n == 2 {
    self.temporary[0] = self.slopes[0]
    self.temporary[1] = self.slopes[0]
  } else {
    for i in 1..<(self.n - 1) {
      let low = min_double(self.slopes[i - 1], self.slopes[i])
      let high = max_double(self.slopes[i - 1], self.slopes[i])
      self.temporary[i] = if high + 2.0 * low == 0.0 {
        if low * high < 0.0 {
          @base.QL_MIN_REAL
        } else if low * high == 0.0 {
          0.0
        } else {
          @base.QL_MAX_REAL
        }
      } else {
        3.0 * low * high / (high + 2.0 * low)
      }
    }
    self.update_parabolic_endpoints()
  }
}

///|
fn CubicInterpolationImpl::update_parabolic_endpoints(
  self : CubicInterpolationImpl,
) -> Unit {
  let last = self.n - 1
  self.temporary[0] = (
      (2.0 * self.widths[0] + self.widths[1]) * self.slopes[0] -
      self.widths[0] * self.slopes[1]
    ) /
    (self.widths[0] + self.widths[1])
  self.temporary[last] = (
      (2.0 * self.widths[last - 1] + self.widths[last - 2]) *
      self.slopes[last - 1] -
      self.widths[last - 1] * self.slopes[last - 2]
    ) /
    (self.widths[last - 1] + self.widths[last - 2])
}

///|
fn CubicInterpolationImpl::update_akima(self : CubicInterpolationImpl) -> Unit {
  let s = self.slopes
  let n = self.n
  self.temporary[0] = (
      (s[1] - s[0]).abs() * 2.0 * s[0] * s[1] +
      (2.0 * s[0] * s[1] - 4.0 * s[0] * s[0] * s[1]).abs() * s[0]
    ) /
    ((s[1] - s[0]).abs() + (2.0 * s[0] * s[1] - 4.0 * s[0] * s[0] * s[1]).abs())
  self.temporary[1] = (
      (s[2] - s[1]).abs() * s[0] + (s[0] - 2.0 * s[0] * s[1]).abs() * s[1]
    ) /
    ((s[2] - s[1]).abs() + (s[0] - 2.0 * s[0] * s[1]).abs())
  for i in 2..<(n - 2) {
    if s[i - 2] == s[i - 1] && s[i] != s[i + 1] {
      self.temporary[i] = s[i - 1]
    } else if s[i - 2] != s[i - 1] && s[i] == s[i + 1] {
      self.temporary[i] = s[i]
    } else if s[i] == s[i - 1] {
      self.temporary[i] = s[i]
    } else if s[i - 2] == s[i - 1] && s[i - 1] != s[i] && s[i] == s[i + 1] {
      self.temporary[i] = (s[i - 1] + s[i]) / 2.0
    } else {
      self.temporary[i] = (
          (s[i + 1] - s[i]).abs() * s[i - 1] +
          (s[i - 1] - s[i - 2]).abs() * s[i]
        ) /
        ((s[i + 1] - s[i]).abs() + (s[i - 1] - s[i - 2]).abs())
    }
  }
  self.temporary[n - 2] = (
      (2.0 * s[n - 2] * s[n - 3] - s[n - 2]).abs() * s[n - 3] +
      (s[n - 3] - s[n - 4]).abs() * s[n - 2]
    ) /
    ((2.0 * s[n - 2] * s[n - 3] - s[n - 2]).abs() + (s[n - 3] - s[n - 4]).abs())
  self.temporary[n - 1] = (
      (4.0 * s[n - 2] * s[n - 2] * s[n - 3] - 2.0 * s[n - 2] * s[n - 3]).abs() *
      s[n - 2] +
      (s[n - 2] - s[n - 3]).abs() * 2.0 * s[n - 2] * s[n - 3]
    ) /
    (
      (4.0 * s[n - 2] * s[n - 2] * s[n - 3] - 2.0 * s[n - 2] * s[n - 3]).abs() +
      (s[n - 2] - s[n - 3]).abs()
    )
}

///|
fn CubicInterpolationImpl::update_kruger(self : CubicInterpolationImpl) -> Unit {
  if self.n == 2 {
    self.temporary[0] = self.slopes[0]
    self.temporary[1] = self.slopes[0]
  } else {
    for i in 1..<(self.n - 1) {
      if self.slopes[i - 1] * self.slopes[i] < 0.0 {
        self.temporary[i] = 0.0
      } else {
        self.temporary[i] = 2.0 /
          (1.0 / self.slopes[i - 1] + 1.0 / self.slopes[i])
      }
    }
    self.temporary[0] = (3.0 * self.slopes[0] - self.temporary[1]) / 2.0
    self.temporary[self.n - 1] = (
        3.0 * self.slopes[self.n - 2] - self.temporary[self.n - 2]
      ) /
      2.0
  }
}

///|
fn CubicInterpolationImpl::update_harmonic(
  self : CubicInterpolationImpl,
) -> Unit {
  if self.n == 2 {
    self.temporary[0] = self.slopes[0]
    self.temporary[1] = self.slopes[0]
  } else {
    for i in 1..<(self.n - 1) {
      let w1 = 2.0 * self.widths[i] + self.widths[i - 1]
      let w2 = self.widths[i] + 2.0 * self.widths[i - 1]
      self.temporary[i] = if self.slopes[i - 1] * self.slopes[i] <= 0.0 {
        0.0
      } else {
        (w1 + w2) / (w1 / self.slopes[i - 1] + w2 / self.slopes[i])
      }
    }
    self.update_harmonic_endpoints()
  }
}

///|
fn CubicInterpolationImpl::update_harmonic_endpoints(
  self : CubicInterpolationImpl,
) -> Unit {
  let last = self.n - 1
  self.update_parabolic_endpoints()
  if self.temporary[0] * self.slopes[0] < 0.0 {
    self.temporary[0] = 0.0
  } else if self.slopes[0] * self.slopes[1] < 0.0 &&
    self.temporary[0].abs() > (3.0 * self.slopes[0]).abs() {
    self.temporary[0] = 3.0 * self.slopes[0]
  }
  if self.temporary[last] * self.slopes[last - 1] < 0.0 {
    self.temporary[last] = 0.0
  } else if self.slopes[last - 1] * self.slopes[last - 2] < 0.0 &&
    self.temporary[last].abs() > (3.0 * self.slopes[last - 1]).abs() {
    self.temporary[last] = 3.0 * self.slopes[last - 1]
  }
}

///|
fn CubicInterpolationImpl::apply_monotonicity_filter(
  self : CubicInterpolationImpl,
) -> Unit {
  for i in 0..<self.n {
    self.base.monotonicity_adjustments[i] = false
  }
  if self.monotonic {
    for i in 0..<self.n {
      let original = self.temporary[i]
      let correction = if i == 0 {
        if original * self.slopes[0] > 0.0 {
          sign(original) *
          min_double(original.abs(), (3.0 * self.slopes[0]).abs())
        } else {
          0.0
        }
      } else if i == self.n - 1 {
        if original * self.slopes[self.n - 2] > 0.0 {
          sign(original) *
          min_double(original.abs(), (3.0 * self.slopes[self.n - 2]).abs())
        } else {
          0.0
        }
      } else {
        self.monotonicity_correction(i, original)
      }
      if correction != original {
        self.temporary[i] = correction
        self.base.monotonicity_adjustments[i] = true
      }
    }
  }
}

///|
fn CubicInterpolationImpl::monotonicity_correction(
  self : CubicInterpolationImpl,
  i : Int32,
  derivative : Double,
) -> Double {
  let pm = (
      self.slopes[i - 1] * self.widths[i] + self.slopes[i] * self.widths[i - 1]
    ) /
    (self.widths[i - 1] + self.widths[i])
  let mut maximum = 3.0 *
    min_double(
      self.slopes[i - 1].abs(),
      min_double(self.slopes[i].abs(), pm.abs()),
    )
  if i > 1 &&
    (self.slopes[i - 1] - self.slopes[i - 2]) *
    (self.slopes[i] - self.slopes[i - 1]) >
    0.0 {
    let pd = (
        self.slopes[i - 1] * (2.0 * self.widths[i - 1] + self.widths[i - 2]) -
        self.slopes[i - 2] * self.widths[i - 1]
      ) /
      (self.widths[i - 2] + self.widths[i - 1])
    if pm * pd > 0.0 && pm * (self.slopes[i - 1] - self.slopes[i - 2]) > 0.0 {
      maximum = max_double(maximum, 1.5 * min_double(pm.abs(), pd.abs()))
    }
  }
  if i < self.n - 2 &&
    (self.slopes[i] - self.slopes[i - 1]) *
    (self.slopes[i + 1] - self.slopes[i]) >
    0.0 {
    let pu = (
        self.slopes[i] * (2.0 * self.widths[i] + self.widths[i + 1]) -
        self.slopes[i + 1] * self.widths[i]
      ) /
      (self.widths[i] + self.widths[i + 1])
    if pm * pu > 0.0 && -pm * (self.slopes[i] - self.slopes[i - 1]) > 0.0 {
      maximum = max_double(maximum, 1.5 * min_double(pm.abs(), pu.abs()))
    }
  }
  if derivative * pm > 0.0 {
    sign(derivative) * min_double(derivative.abs(), maximum)
  } else {
    0.0
  }
}

///|
fn CubicInterpolationImpl::update_coefficients(
  self : CubicInterpolationImpl,
  y : Array[Double],
) -> Unit {
  for i in 0..<(self.n - 1) {
    self.base.a_coefficients[i] = self.temporary[i]
    self.base.b_coefficients[i] = (
        3.0 * self.slopes[i] - self.temporary[i + 1] - 2.0 * self.temporary[i]
      ) /
      self.widths[i]
    self.base.c_coefficients[i] = (
        self.temporary[i + 1] + self.temporary[i] - 2.0 * self.slopes[i]
      ) /
      (self.widths[i] * self.widths[i])
  }
  self.base.primitive_constants[0] = 0.0
  for i in 1..<(self.n - 1) {
    let dx = self.widths[i - 1]
    self.base.primitive_constants[i] = self.base.primitive_constants[i - 1] +
      dx *
      (
        y[i - 1] +
        dx *
        (
          self.base.a_coefficients[i - 1] / 2.0 +
          dx *
          (
            self.base.b_coefficients[i - 1] / 3.0 +
            dx * self.base.c_coefficients[i - 1] / 4.0
          )
        )
      )
  }
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn x_min(
  self : CubicInterpolationImpl,
) -> Double {
  self.template.x_min()
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn x_max(
  self : CubicInterpolationImpl,
) -> Double {
  self.template.x_max()
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn x_values(
  self : CubicInterpolationImpl,
) -> Array[Double] {
  self.template.x_values()
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn y_values(
  self : CubicInterpolationImpl,
) -> Array[Double] {
  self.template.y_values()
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn is_in_range(
  self : CubicInterpolationImpl,
  x : Double,
) -> Bool {
  self.template.is_in_range(x)
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn value(
  self : CubicInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let dx = x - self.template.x_values()[i]
  self.template.y_values()[i] +
  dx *
  (
    self.base.a_coefficients[i] +
    dx * (self.base.b_coefficients[i] + dx * self.base.c_coefficients[i])
  )
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn primitive(
  self : CubicInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let dx = x - self.template.x_values()[i]
  self.base.primitive_constants[i] +
  dx *
  (
    self.template.y_values()[i] +
    dx *
    (
      self.base.a_coefficients[i] / 2.0 +
      dx *
      (
        self.base.b_coefficients[i] / 3.0 +
        dx * self.base.c_coefficients[i] / 4.0
      )
    )
  )
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn derivative(
  self : CubicInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let dx = x - self.template.x_values()[i]
  self.base.a_coefficients[i] +
  (2.0 * self.base.b_coefficients[i] + 3.0 * self.base.c_coefficients[i] * dx) *
  dx
}

///|
impl InterpolationImpl for CubicInterpolationImpl with fn second_derivative(
  self : CubicInterpolationImpl,
  x : Double,
) -> Double raise @base.QlError {
  let i = self.template.locate(x)
  let dx = x - self.template.x_values()[i]
  2.0 * self.base.b_coefficients[i] + 6.0 * self.base.c_coefficients[i] * dx
}

///|
fn cubic_interpolating_polynomial_derivative(
  a : Double,
  b : Double,
  c : Double,
  d : Double,
  u : Double,
  v : Double,
  w : Double,
  z : Double,
  x : Double,
) -> Double {
  let first = (
      (a - c) * (b - c) * (c - x) * z - (a - d) * (b - d) * (d - x) * w
    ) *
    (a - x + b - x)
  let second = ((a - c) * (b - c) * z - (a - d) * (b - d) * w) *
    (a - x) *
    (b - x)
  let third = ((a - c) * (a - d) * v - (b - c) * (b - d) * u) *
    (c - d) *
    (c - x) *
    (d - x)
  let fourth = (
      (a - c) * (a - d) * (a - x) * v - (b - c) * (b - d) * (b - x) * u
    ) *
    (c - x + d - x) *
    (c - d)
  -(((first + second) * (a - b) + third + fourth) /
  ((a - b) * (a - c) * (a - d) * (b - c) * (b - d) * (c - d)))
}

///|
fn min_double(left : Double, right : Double) -> Double {
  if left <= right {
    left
  } else {
    right
  }
}

///|
fn max_double(left : Double, right : Double) -> Double {
  if left >= right {
    left
  } else {
    right
  }
}

///|
fn sign(value : Double) -> Double {
  if value < 0.0 {
    -1.0
  } else {
    1.0
  }
}

///|
/// Cubic interpolation constructor and approximation traits.
pub struct CubicInterpolation(Unit)

///|
/// Cubic interpolation can depend on the whole data range.
pub const CUBIC_GLOBAL : Bool = true

///|
pub const CUBIC_REQUIRED_POINTS : Int32 = 2

///|
pub fn CubicInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  approximation~ : DerivativeApprox = Kruger,
  monotonic~ : Bool = false,
  left_condition~ : BoundaryCondition = SecondDerivative,
  left_condition_value~ : Double = 0.0,
  right_condition~ : BoundaryCondition = SecondDerivative,
  right_condition_value~ : Double = 0.0,
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  let concrete = CubicInterpolationImpl::new(
    x, y, approximation, monotonic, left_condition, left_condition_value, right_condition,
    right_condition_value,
  )
  if update {
    InterpolationImpl::update(concrete)
  }
  let implementation : &InterpolationImpl = concrete
  let cubic_base = concrete.base
  Interpolation::new_cubic(implementation, cubic_base)
}

///|
pub struct CubicNaturalSpline(Unit)

///|
pub fn CubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=Spline, update~)
}

///|
pub struct MonotonicCubicNaturalSpline(Unit)

///|
pub fn MonotonicCubicNaturalSpline::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=Spline, monotonic=true, update~)
}

///|
pub struct CubicSplineOvershootingMinimization1(Unit)

///|
pub fn CubicSplineOvershootingMinimization1::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=SplineOM1, update~)
}

///|
pub struct CubicSplineOvershootingMinimization2(Unit)

///|
pub fn CubicSplineOvershootingMinimization2::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=SplineOM2, update~)
}

///|
pub struct AkimaCubicInterpolation(Unit)

///|
pub fn AkimaCubicInterpolation::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=Akima, update~)
}

///|
pub struct KrugerCubic(Unit)

///|
pub fn KrugerCubic::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=Kruger, update~)
}

///|
pub struct HarmonicCubic(Unit)

///|
pub fn HarmonicCubic::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=Harmonic, update~)
}

///|
pub struct FritschButlandCubic(Unit)

///|
pub fn FritschButlandCubic::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(
    x,
    y,
    approximation=FritschButland,
    monotonic=true,
    update~,
  )
}

///|
pub struct Parabolic(Unit)

///|
pub fn Parabolic::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(x, y, approximation=Parabolic, update~)
}

///|
pub struct MonotonicParabolic(Unit)

///|
pub fn MonotonicParabolic::new(
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(
    x,
    y,
    approximation=Parabolic,
    monotonic=true,
    update~,
  )
}

///|
pub struct Cubic {
  priv approximation : DerivativeApprox
  priv monotonic : Bool
  priv left_condition : BoundaryCondition
  priv left_condition_value : Double
  priv right_condition : BoundaryCondition
  priv right_condition_value : Double
}

///|
pub fn Cubic::new(
  approximation~ : DerivativeApprox = Kruger,
  monotonic~ : Bool = false,
  left_condition~ : BoundaryCondition = SecondDerivative,
  left_condition_value~ : Double = 0.0,
  right_condition~ : BoundaryCondition = SecondDerivative,
  right_condition_value~ : Double = 0.0,
) -> Cubic {
  {
    approximation,
    monotonic,
    left_condition,
    left_condition_value,
    right_condition,
    right_condition_value,
  }
}

///|
pub fn Cubic::interpolate(
  self : Cubic,
  x : Array[Double],
  y : Array[Double],
  update~ : Bool = true,
) -> Interpolation raise @base.QlError {
  CubicInterpolation::new(
    x,
    y,
    approximation=self.approximation,
    monotonic=self.monotonic,
    left_condition=self.left_condition,
    left_condition_value=self.left_condition_value,
    right_condition=self.right_condition,
    right_condition_value=self.right_condition_value,
    update~,
  )
}
