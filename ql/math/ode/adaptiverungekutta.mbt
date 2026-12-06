// Ported from QuantLib v1.44 ql/math/ode/adaptiverungekutta.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Peter Caspers

///|
/// State arithmetic for ODE solvers with real step sizes.
pub(open) trait OdeValue: Add {
  fn scale(Self, Double) -> Self
  fn zero() -> Self raise @base.QlError
  fn copy(Self) -> Self
}

///|
pub impl OdeValue for Double with fn scale(value, factor) {
  factor * value
}

///|
pub impl OdeValue for Double with fn zero() {
  0.0
}

///|
pub impl OdeValue for Double with fn copy(value) {
  value
}

///|
pub impl OdeValue for @complex.Complex with fn scale(value, factor) {
  value.mul_real(factor)
}

///|
pub impl OdeValue for @complex.Complex with fn zero() {
  @complex.Complex::new(0.0)
}

///|
pub impl OdeValue for @complex.Complex with fn copy(value) {
  value
}

///|
pub impl OdeValue for @linear_algebra.QlArray with fn scale(value, factor) {
  value.mul_scalar(factor)
}

///|
pub impl OdeValue for @linear_algebra.QlArray with fn zero() raise @base.QlError {
  @linear_algebra.QlArray::new(0)
}

///|
pub impl OdeValue for @linear_algebra.QlArray with fn copy(value) {
  value.copy()
}

///|
/// Error scaling for the Cash–Karp step-size controller.
pub(open) trait RungeKuttaValue: OdeValue {
  fn magnitude(Self) -> Double
  fn divide_by_real(Self, Double) -> Self
}

///|
pub impl RungeKuttaValue for Double with fn magnitude(value) {
  value.abs()
}

///|
pub impl RungeKuttaValue for Double with fn divide_by_real(value, divisor) {
  value / divisor
}

///|
pub impl RungeKuttaValue for @complex.Complex with fn magnitude(value) {
  value.abs()
}

///|
pub impl RungeKuttaValue for @complex.Complex with fn divide_by_real(
  value,
  divisor,
) {
  value.div_real(divisor)
}

///|
/// Derivative of a system of first-order equations.
pub type OdeFct[T] = (Double, ArrayView[T]) -> Array[T] raise

///|
/// Derivative of a single first-order equation.
pub type OdeFct1d[T] = (Double, T) -> T raise

///|
/// Adaptive Runge–Kutta integrator with an embedded Cash–Karp error estimate.
pub struct AdaptiveRungeKutta {
  priv eps : Double
  priv h1 : Double
  priv hmin : Double
}

///|
pub fn AdaptiveRungeKutta::new(
  eps~ : Double = 1.0e-6,
  h1~ : Double = 1.0e-4,
  hmin~ : Double = 0.0,
) -> AdaptiveRungeKutta {
  { eps, h1, hmin, }
}

///|
/// Integrate a system from `x1` to `x2`, starting at `y1`.
pub fn[T : RungeKuttaValue] AdaptiveRungeKutta::evaluate(
  self : AdaptiveRungeKutta,
  ode : OdeFct[T],
  y1 : ArrayView[T],
  x1 : Double,
  x2 : Double,
) -> Array[T] raise {
  let mut y = y1.to_owned()
  let n = y.length()
  let y_scale = FixedArray::make(n, 0.0)
  let mut x = x1
  let mut h = if x1 <= x2 { self.h1 } else { -self.h1 }
  for _ in 0..<10000 {
    let dydx = rk_derivative(ode, x, y)
    for i in 0..<n {
      y_scale[i] = T::magnitude(y[i]) +
        T::magnitude(OdeValue::scale(dydx[i], h)) +
        1.0e-30
    }
    if (x + h - x2) * (x + h - x1) > 0.0 {
      h = x2 - x
    }
    let (next_y, next_x, next_h) = rkqs(ode, y, dydx, x, h, self.eps, y_scale)
    y = next_y
    x = next_x
    if (x - x2) * (x2 - x1) >= 0.0 {
      return y
    }
    if next_h.abs() <= self.hmin {
      return @base.ql_fail(
        "Step size (\{next_h}) too small (\{self.hmin} min) in AdaptiveRungeKutta",
      )
    }
    h = next_h
  }
  @base.ql_fail("Too many steps (10000) in AdaptiveRungeKutta")
}

///|
/// Integrate a scalar equation from `x1` to `x2`, starting at `y1`.
pub fn[T : RungeKuttaValue] AdaptiveRungeKutta::evaluate_scalar(
  self : AdaptiveRungeKutta,
  ode : OdeFct1d[T],
  y1 : T,
  x1 : Double,
  x2 : Double,
) -> T raise {
  self.evaluate((x, y) => [ode(x, y[0])], [y1], x1, x2)[0]
}

///|
fn[T : OdeValue] rk_derivative(
  ode : OdeFct[T],
  x : Double,
  y : Array[T],
) -> Array[T] raise {
  let derivative = ode(x, y[:])
  if derivative.length() < y.length() {
    return @base.ql_fail("Too few derivative components in AdaptiveRungeKutta")
  }
  // C++ returns the vector by value, including its element values.
  Array::makei(derivative.length(), i => OdeValue::copy(derivative[i]))
}

///|
fn[T : RungeKuttaValue] rkqs(
  ode : OdeFct[T],
  y : Array[T],
  dydx : Array[T],
  x : Double,
  htry : Double,
  eps : Double,
  y_scale : FixedArray[Double],
) -> (Array[T], Double, Double) raise {
  let mut h = htry
  for ;; {
    let (ytemp, yerr) = rkck(ode, y, dydx, x, h)
    let mut errmax = 0.0
    for i in 0..<y.length() {
      let error = T::magnitude(T::divide_by_real(yerr[i], y_scale[i]))
      if error > errmax {
        errmax = error
      }
    }
    errmax /= eps
    if errmax > 1.0 {
      let htemp1 = 0.9 * h * @math.pow(errmax, -0.25)
      let htemp2 = h / 10.0
      let max_positive = if htemp1 > htemp2 { htemp1 } else { htemp2 }
      let max_negative = if htemp1 < htemp2 { htemp1 } else { htemp2 }
      h = if h >= 0.0 { max_positive } else { max_negative }
      if x + h == x {
        return @base.ql_fail(
          "Stepsize underflow (\{h} at x = \{x}) in AdaptiveRungeKutta::rkqs",
        )
      }
    } else {
      let hnext = if errmax > 1.89e-4 {
        0.9 * h * @math.pow(errmax, -0.2)
      } else {
        5.0 * h
      }
      return (ytemp, x + h, hnext)
    }
  }
}

///|
fn[T : RungeKuttaValue] rkck(
  ode : OdeFct[T],
  y : Array[T],
  dydx : Array[T],
  x : Double,
  h : Double,
) -> (Array[T], Array[T]) raise {
  let n = y.length()
  let b31 = 3.0 / 40.0
  let b32 = 9.0 / 40.0
  let b51 = -11.0 / 54.0
  let b53 = -70.0 / 27.0
  let b54 = 35.0 / 27.0
  let b61 = 1631.0 / 55296.0
  let b62 = 175.0 / 512.0
  let b63 = 575.0 / 13824.0
  let b64 = 44275.0 / 110592.0
  let b65 = 253.0 / 4096.0
  let c1 = 37.0 / 378.0
  let c3 = 250.0 / 621.0
  let c4 = 125.0 / 594.0
  let c6 = 512.0 / 1771.0
  let dc1 = c1 - 2825.0 / 27648.0
  let dc3 = c3 - 18575.0 / 48384.0
  let dc4 = c4 - 13525.0 / 55296.0
  let dc5 = -277.0 / 14336.0
  let dc6 = c6 - 0.25

  let ytemp = Array::makei(n, i => y[i] + OdeValue::scale(dydx[i], 0.2 * h))
  let ak2 = rk_derivative(ode, x + 0.2 * h, ytemp)
  for i in 0..<n {
    let stage = OdeValue::scale(dydx[i], b31) + OdeValue::scale(ak2[i], b32)
    ytemp[i] = y[i] + OdeValue::scale(stage, h)
  }
  let ak3 = rk_derivative(ode, x + 0.3 * h, ytemp)
  for i in 0..<n {
    let stage = OdeValue::scale(dydx[i], 0.3) +
      OdeValue::scale(ak2[i], -0.9) +
      OdeValue::scale(ak3[i], 1.2)
    ytemp[i] = y[i] + OdeValue::scale(stage, h)
  }
  let ak4 = rk_derivative(ode, x + 0.6 * h, ytemp)
  for i in 0..<n {
    let stage = OdeValue::scale(dydx[i], b51) +
      OdeValue::scale(ak2[i], 2.5) +
      OdeValue::scale(ak3[i], b53) +
      OdeValue::scale(ak4[i], b54)
    ytemp[i] = y[i] + OdeValue::scale(stage, h)
  }
  let ak5 = rk_derivative(ode, x + h, ytemp)
  for i in 0..<n {
    let stage = OdeValue::scale(dydx[i], b61) +
      OdeValue::scale(ak2[i], b62) +
      OdeValue::scale(ak3[i], b63) +
      OdeValue::scale(ak4[i], b64) +
      OdeValue::scale(ak5[i], b65)
    ytemp[i] = y[i] + OdeValue::scale(stage, h)
  }
  let ak6 = rk_derivative(ode, x + 0.875 * h, ytemp)
  let yerr = Array(capacity=n)
  for i in 0..<n {
    let solution = OdeValue::scale(dydx[i], c1) +
      OdeValue::scale(ak3[i], c3) +
      OdeValue::scale(ak4[i], c4) +
      OdeValue::scale(ak6[i], c6)
    ytemp[i] = y[i] + OdeValue::scale(solution, h)
    let error = OdeValue::scale(dydx[i], dc1) +
      OdeValue::scale(ak3[i], dc3) +
      OdeValue::scale(ak4[i], dc4) +
      OdeValue::scale(ak5[i], dc5) +
      OdeValue::scale(ak6[i], dc6)
    yerr.push(OdeValue::scale(error, h))
  }
  (ytemp, yerr)
}
