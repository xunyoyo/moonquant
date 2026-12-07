// Ported from QuantLib v1.44 ql/processes/coxingersollrossprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/coxingersollrossprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao
// Copyright (C) 2021 Magnus Mencke

///|
/// Cox-Ingersoll-Ross process using the Quadratic Exponential scheme.
pub struct CoxIngersollRossProcess {
  base : @processes.StochasticProcess1DBase
  x0 : Double
  speed : Double
  level : Double
  volatility : Double
}

///|
pub fn CoxIngersollRossProcess::new(
  speed : Double,
  volatility : Double,
  x0~ : Double = 0.0,
  level~ : Double = 0.0,
) -> CoxIngersollRossProcess raise @base.QlError {
  @base.ql_require(volatility >= 0.0, "negative volatility given")
  {
    base: @processes.StochasticProcess1DBase::new(),
    x0,
    speed,
    level,
    volatility,
  }
}

///|
pub fn CoxIngersollRossProcess::x0(self : CoxIngersollRossProcess) -> Double {
  self.x0
}

///|
pub fn CoxIngersollRossProcess::speed(self : CoxIngersollRossProcess) -> Double {
  self.speed
}

///|
pub fn CoxIngersollRossProcess::volatility(
  self : CoxIngersollRossProcess,
) -> Double {
  self.volatility
}

///|
pub fn CoxIngersollRossProcess::level(self : CoxIngersollRossProcess) -> Double {
  self.level
}

///|
pub impl @observe.Observable for CoxIngersollRossProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn x0(
  self,
) raise {
  self.x0
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn drift(
  self,
  _t,
  x,
) raise {
  self.speed * (self.level - x)
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn diffusion(
  self,
  _t,
  _x,
) raise {
  self.volatility
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn expectation(
  self,
  _t0,
  x0,
  dt,
) raise {
  self.level + (x0 - self.level) * @math.exp(-self.speed * dt)
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn variance(
  self,
  _t0,
  _x0,
  dt,
) raise {
  let exponent1 = @math.exp(-self.speed * dt)
  let exponent2 = @math.exp(-2.0 * self.speed * dt)
  let fraction = self.volatility * self.volatility / self.speed
  self.x0 * fraction * (exponent1 - exponent2) +
  self.level * fraction * (1.0 - exponent1) * (1.0 - exponent1)
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn std_deviation(
  self,
  t,
  x0,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self, t, x0, dt).sqrt()
}

///|
pub impl @processes.StochasticProcess1D for CoxIngersollRossProcess with fn evolve(
  self,
  _t0,
  x0,
  dt,
  dw,
) raise {
  let ex = @math.exp(-self.speed * dt)
  let m = self.level + (x0 - self.level) * ex
  let s2 = x0 * self.volatility * self.volatility * ex / self.speed * (1.0 - ex) +
    self.level *
    self.volatility *
    self.volatility /
    (2.0 * self.speed) *
    (1.0 - ex) *
    (1.0 - ex)
  let psi = s2 / (m * m)
  if psi <= 1.5 {
    let b2 = 2.0 / psi - 1.0 + (2.0 / psi * (2.0 / psi - 1.0)).sqrt()
    let b = b2.sqrt()
    let a = m / (1.0 + b2)
    a * (b + dw) * (b + dw)
  } else {
    let p = (psi - 1.0) / (psi + 1.0)
    let beta = (1.0 - p) / m
    let u = @distributions.CumulativeNormalDistribution::new().evaluate(dw)
    if u <= p {
      0.0
    } else {
      @math.ln((1.0 - p) / (1.0 - u)) / beta
    }
  }
}
