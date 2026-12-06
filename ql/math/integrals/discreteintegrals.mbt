// Ported from QuantLib v1.44 ql/math/integrals/discreteintegrals.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/discreteintegrals.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Klaus Spanderen

///|
/// The trapezoid rule for samples on a nonuniform grid.
pub struct DiscreteTrapezoidIntegral(Unit)

///|
pub fn DiscreteTrapezoidIntegral::new() -> DiscreteTrapezoidIntegral {
  DiscreteTrapezoidIntegral(())
}

///|
pub fn DiscreteTrapezoidIntegral::call(
  _ : DiscreteTrapezoidIntegral,
  x : @linear_algebra.QlArray,
  f : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  let n = f.length()
  @base.ql_require(n == x.length(), "inconsistent size")
  if n < 2 {
    return 0.0
  }
  let mut sum = 0.0
  for i in 0..<(n - 1) {
    sum += (x[i + 1] - x[i]) * (f[i] + f[i + 1])
  }
  0.5 * sum
}

///|
/// Simpson's rule for samples on a nonuniform grid.
pub struct DiscreteSimpsonIntegral(Unit)

///|
pub fn DiscreteSimpsonIntegral::new() -> DiscreteSimpsonIntegral {
  DiscreteSimpsonIntegral(())
}

///|
pub fn DiscreteSimpsonIntegral::call(
  _ : DiscreteSimpsonIntegral,
  x : @linear_algebra.QlArray,
  f : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  let n = f.length()
  @base.ql_require(n == x.length(), "inconsistent size")
  if n < 2 {
    return 0.0
  }
  let mut sum = 0.0
  for j = 0; j < n - 2; j = j + 2 {
    let dx = x[j + 1] - x[j]
    let next_dx = x[j + 2] - x[j + 1]
    let alpha = next_dx * (2.0 * dx - next_dx)
    let width = dx + next_dx
    let scale = width / (6.0 * next_dx * dx)
    let beta = width * width
    let gamma = dx * (2.0 * next_dx - dx)
    sum += scale * (alpha * f[j] + beta * f[j + 1] + gamma * f[j + 2])
  }
  if (n & 1) == 0 {
    sum += 0.5 * (x[n - 1] - x[n - 2]) * (f[n - 1] + f[n - 2])
  }
  sum
}

///|
/// The trapezoid rule with a fixed evaluation count.
pub struct DiscreteTrapezoidIntegrator {
  priv state : IntegratorBase
}

///|
pub fn DiscreteTrapezoidIntegrator::new(
  evaluations : @base.Size,
) -> DiscreteTrapezoidIntegrator raise @base.QlError {
  { state: IntegratorBase::new(@base.null(), evaluations), }
}

///|
pub impl Integrator for DiscreteTrapezoidIntegrator with fn base(self) {
  self.state
}

///|
pub impl Integrator for DiscreteTrapezoidIntegrator with fn integrate(
  self,
  f,
  a,
  b,
) {
  let n = Integrator::max_evaluations(self) - 1
  let d = (b - a) / n.to_double()
  let mut sum = f(a) * 0.5
  for i = 0, x = a + d; i < n - 1; i = i + 1, x = x + d {
    sum += f(x)
  }
  sum += f(b) * 0.5
  self.state.increase_number_of_evaluations(Integrator::max_evaluations(self))
  d * sum
}

///|
/// Simpson's rule with a fixed evaluation count.
pub struct DiscreteSimpsonIntegrator {
  priv state : IntegratorBase
}

///|
pub fn DiscreteSimpsonIntegrator::new(
  evaluations : @base.Size,
) -> DiscreteSimpsonIntegrator raise @base.QlError {
  { state: IntegratorBase::new(@base.null(), evaluations), }
}

///|
pub impl Integrator for DiscreteSimpsonIntegrator with fn base(self) {
  self.state
}

///|
pub impl Integrator for DiscreteSimpsonIntegrator with fn integrate(
  self,
  f,
  a,
  b,
) {
  let n = Integrator::max_evaluations(self) - 1
  let d = (b - a) / n.to_double()
  let d2 = d * 2.0
  let mut sum = 0.0
  for i = 1, x = a + d; i < n; i = i + 2, x = x + d2 {
    sum += f(x)
  }
  sum *= 2.0
  for i = 2, x = a + d2; i < n - 1; i = i + 2, x = x + d2 {
    sum += f(x)
  }
  sum *= 2.0
  sum += f(a)
  if (n & 1) != 0 {
    sum += 1.5 * f(b) + 2.5 * f(b - d)
  } else {
    sum += f(b)
  }
  self.state.increase_number_of_evaluations(Integrator::max_evaluations(self))
  d / 3.0 * sum
}
