// Ported from QuantLib v1.44 ql/math/integrals/gausslobattointegral.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/gausslobattointegral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Klaus Spanderen

///|
let lobatto_alpha : Double = (2.0 / 3.0).sqrt()

///|
// Round the reciprocal before multiplying by the half-width, as in QuantLib.
let lobatto_beta : Double = 1.0 / 5.0.sqrt()

///|
let lobatto_x1 : Double = 0.94288241569547971906

///|
let lobatto_x2 : Double = 0.64185334234578130578

///|
let lobatto_x3 : Double = 0.23638319966214988028

///|
/// Adaptive Gauss–Lobatto quadrature following Gander and Gautschi.
pub struct GaussLobattoIntegral {
  priv state : IntegratorBase
  priv relative_accuracy : Double
  priv use_convergence_estimate : Bool
}

///|
pub fn GaussLobattoIntegral::new(
  max_iterations : @base.Size,
  absolute_accuracy : Double,
  relative_accuracy~ : Double = @base.null(),
  use_convergence_estimate~ : Bool = true,
) -> GaussLobattoIntegral raise @base.QlError {
  {
    state: IntegratorBase::new(absolute_accuracy, max_iterations),
    relative_accuracy,
    use_convergence_estimate,
  }
}

///|
pub impl Integrator for GaussLobattoIntegral with fn base(self) {
  self.state
}

///|
pub impl Integrator for GaussLobattoIntegral with fn integrate(self, f, a, b) {
  self.state.set_number_of_evaluations(0)
  let tolerance = self.calculate_abs_tolerance(f, a, b)
  self.state.increase_number_of_evaluations(2)
  let fa = f(a)
  let fb = f(b)
  self.adaptive_gauss_lobatto_step(f, a, b, fa, fb, tolerance)
}

///|
/// Estimates the absolute tolerance from the initial 13 samples.
/// Protected in C++ and exposed for integrator implementations per K0016.
pub fn GaussLobattoIntegral::calculate_abs_tolerance(
  self : GaussLobattoIntegral,
  f : (Double) -> Double raise,
  a : Double,
  b : Double,
) -> Double raise {
  let rel_tol = if self.relative_accuracy < @base.QL_EPSILON {
    @base.QL_EPSILON
  } else {
    self.relative_accuracy
  }
  let m = (a + b) / 2.0
  let h = (b - a) / 2.0
  let y1 = f(a)
  let y3 = f(m - lobatto_alpha * h)
  let y5 = f(m - lobatto_beta * h)
  let y7 = f(m)
  let y9 = f(m + lobatto_beta * h)
  let y11 = f(m + lobatto_alpha * h)
  let y13 = f(b)
  let f1 = f(m - lobatto_x1 * h)
  let f2 = f(m + lobatto_x1 * h)
  let f3 = f(m - lobatto_x2 * h)
  let f4 = f(m + lobatto_x2 * h)
  let f5 = f(m - lobatto_x3 * h)
  let f6 = f(m + lobatto_x3 * h)
  let estimate = h *
    (
      0.0158271919734801831 * (y1 + y13) +
      0.0942738402188500455 * (f1 + f2) +
      0.1550719873365853963 * (y3 + y11) +
      0.1888215739601824544 * (f3 + f4) +
      0.1997734052268585268 * (y5 + y9) +
      0.2249264653333395270 * (f5 + f6) +
      0.2426110719014077338 * y7
    )
  self.state.increase_number_of_evaluations(13)
  if estimate == 0.0 &&
    (f1 != 0.0 || f2 != 0.0 || f3 != 0.0 || f4 != 0.0 || f5 != 0.0 || f6 != 0.0) {
    return @base.ql_fail(
      "can not calculate absolute accuracy from relative accuracy",
    )
  }
  let mut r = 1.0
  if self.use_convergence_estimate {
    let integral2 = h / 6.0 * (y1 + y13 + 5.0 * (y5 + y9))
    let integral1 = h /
      1470.0 *
      (77.0 * (y1 + y13) + 432.0 * (y3 + y11) + 625.0 * (y5 + y9) + 672.0 * y7)
    if (integral2 - estimate).abs() != 0.0 {
      r = (integral1 - estimate).abs() / (integral2 - estimate).abs()
    }
    if r == 0.0 || r > 1.0 {
      r = 1.0
    }
  }
  let absolute_accuracy = Integrator::absolute_accuracy(self)
  if @base.is_null(self.relative_accuracy) {
    absolute_accuracy / (r * @base.QL_EPSILON)
  } else {
    let relative_target = estimate * rel_tol
    let target = if relative_target < absolute_accuracy {
      relative_target
    } else {
      absolute_accuracy
    }
    target / (r * @base.QL_EPSILON)
  }
}

///|
/// Refines an interval using its previously sampled endpoints.
/// Protected in C++ and exposed for integrator implementations per K0016.
pub fn GaussLobattoIntegral::adaptive_gauss_lobatto_step(
  self : GaussLobattoIntegral,
  f : (Double) -> Double raise,
  a : Double,
  b : Double,
  fa : Double,
  fb : Double,
  tolerance : Double,
) -> Double raise {
  @base.ql_require(
    Integrator::number_of_evaluations(self) < Integrator::max_evaluations(self),
    "max number of iterations reached",
  )
  let h = (b - a) / 2.0
  let m = (a + b) / 2.0
  let mll = m - lobatto_alpha * h
  let ml = m - lobatto_beta * h
  let mr = m + lobatto_beta * h
  let mrr = m + lobatto_alpha * h
  let fmll = f(mll)
  let fml = f(ml)
  let fm = f(m)
  let fmr = f(mr)
  let fmrr = f(mrr)
  self.state.increase_number_of_evaluations(5)
  let integral2 = h / 6.0 * (fa + fb + 5.0 * (fml + fmr))
  let integral1 = h /
    1470.0 *
    (
      77.0 * (fa + fb) +
      432.0 * (fmll + fmrr) +
      625.0 * (fml + fmr) +
      672.0 * fm
    )
  let dist = tolerance + (integral1 - integral2)
  if dist == tolerance || mll <= a || b <= mrr {
    @base.ql_require(m > a && b > m, "Interval contains no more machine number")
    integral1
  } else {
    self.adaptive_gauss_lobatto_step(f, a, mll, fa, fmll, tolerance) +
    self.adaptive_gauss_lobatto_step(f, mll, ml, fmll, fml, tolerance) +
    self.adaptive_gauss_lobatto_step(f, ml, m, fml, fm, tolerance) +
    self.adaptive_gauss_lobatto_step(f, m, mr, fm, fmr, tolerance) +
    self.adaptive_gauss_lobatto_step(f, mr, mrr, fmr, fmrr, tolerance) +
    self.adaptive_gauss_lobatto_step(f, mrr, b, fmrr, fb, tolerance)
  }
}
