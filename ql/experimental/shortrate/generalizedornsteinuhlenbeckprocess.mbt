// Ported from QuantLib v1.44 ql/experimental/shortrate/generalizedornsteinuhlenbeckprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/shortrate/generalizedornsteinuhlenbeckprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 SunTrust Bank
// Copyright (C) 2010 Cavit Hafizoglu

///|
/// Ornstein-Uhlenbeck process with time-dependent speed and volatility.
/// Each transition evaluates its coefficients at the start of the step.
pub struct GeneralizedOrnsteinUhlenbeckProcess {
  priv base : @processes.StochasticProcess1DBase
  priv x0 : Double
  priv level : Double
  priv speed : (Double) -> Double raise
  priv volatility : (Double) -> Double raise
}

///|
pub fn GeneralizedOrnsteinUhlenbeckProcess::new(
  speed : (Double) -> Double raise,
  volatility : (Double) -> Double raise,
  x0~ : Double = 0.0,
  level~ : Double = 0.0,
) -> GeneralizedOrnsteinUhlenbeckProcess raise @base.QlError {
  @base.ql_require(x0 >= 0.0, "negative initial data given")
  @base.ql_require(level >= 0.0, "negative level given")
  {
    base: @processes.StochasticProcess1DBase::new(),
    x0,
    level,
    speed,
    volatility,
  }
}

///|
pub fn GeneralizedOrnsteinUhlenbeckProcess::x0(
  self : GeneralizedOrnsteinUhlenbeckProcess,
) -> Double {
  self.x0
}

///|
pub fn GeneralizedOrnsteinUhlenbeckProcess::speed(
  self : GeneralizedOrnsteinUhlenbeckProcess,
  t : Double,
) -> Double raise {
  (self.speed)(t)
}

///|
pub fn GeneralizedOrnsteinUhlenbeckProcess::volatility(
  self : GeneralizedOrnsteinUhlenbeckProcess,
  t : Double,
) -> Double raise {
  (self.volatility)(t)
}

///|
pub fn GeneralizedOrnsteinUhlenbeckProcess::level(
  self : GeneralizedOrnsteinUhlenbeckProcess,
) -> Double {
  self.level
}

///|
pub impl @observe.Observable for GeneralizedOrnsteinUhlenbeckProcess with fn node(
  self,
) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub extend GeneralizedOrnsteinUhlenbeckProcess with @processes.StochasticProcess1D::{
  drift,
  diffusion,
  expectation,
  std_deviation,
  variance,
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn x0(
  self,
) raise {
  self.x0()
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn drift(
  self,
  t,
  x,
) raise {
  let speed = @base.ql_wrap(() => self.speed(t))
  speed * (self.level - x)
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn diffusion(
  self,
  t,
  _x,
) raise {
  @base.ql_wrap(() => self.volatility(t))
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn expectation(
  self,
  t,
  x0,
  dt,
) raise {
  let speed = @base.ql_wrap(() => self.speed(t))
  self.level + (x0 - self.level) * @math.exp(-speed * dt)
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn std_deviation(
  self,
  t,
  x0,
  dt,
) raise {
  self.variance(t, x0, dt).sqrt()
}

///|
pub impl @processes.StochasticProcess1D for GeneralizedOrnsteinUhlenbeckProcess with fn variance(
  self,
  t,
  _x,
  dt,
) raise {
  let (speed, vol) = @base.ql_wrap(() => {
    let speed = self.speed(t)
    let vol = self.volatility(t)
    (speed, vol)
  })
  if speed < @base.QL_EPSILON.sqrt() {
    // Algebraic limit for small speed.
    vol * vol * dt
  } else {
    0.5 * vol * vol / speed * (1.0 - @math.exp(-2.0 * speed * dt))
  }
}
