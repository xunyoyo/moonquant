// Ported from QuantLib v1.44 ql/processes/ornsteinuhlenbeckprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/ornsteinuhlenbeckprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Ornstein-Uhlenbeck process with constant speed, level, and volatility.
pub struct OrnsteinUhlenbeckProcess {
  base : @processes.StochasticProcess1DBase
  x0 : Double
  speed : Double
  level : Double
  volatility : Double
}

///|
pub fn OrnsteinUhlenbeckProcess::new(
  speed : Double,
  volatility : Double,
  x0~ : Double = 0.0,
  level~ : Double = 0.0,
) -> OrnsteinUhlenbeckProcess raise @base.QlError {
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
pub fn OrnsteinUhlenbeckProcess::x0(self : OrnsteinUhlenbeckProcess) -> Double {
  self.x0
}

///|
pub fn OrnsteinUhlenbeckProcess::speed(
  self : OrnsteinUhlenbeckProcess,
) -> Double {
  self.speed
}

///|
pub fn OrnsteinUhlenbeckProcess::volatility(
  self : OrnsteinUhlenbeckProcess,
) -> Double {
  self.volatility
}

///|
pub fn OrnsteinUhlenbeckProcess::level(
  self : OrnsteinUhlenbeckProcess,
) -> Double {
  self.level
}

///|
pub impl @observe.Observable for OrnsteinUhlenbeckProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn x0(
  self,
) raise {
  self.x0
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn drift(
  self,
  _t,
  x,
) raise {
  self.speed * (self.level - x)
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn diffusion(
  self,
  _t,
  _x,
) raise {
  self.volatility
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn expectation(
  self,
  _t0,
  x0,
  dt,
) raise {
  self.level + (x0 - self.level) * @math.exp(-self.speed * dt)
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn variance(
  self,
  _t0,
  _x0,
  dt,
) raise {
  if self.speed.abs() < @base.QL_EPSILON.sqrt() {
    self.volatility * self.volatility * dt
  } else {
    0.5 *
    self.volatility *
    self.volatility /
    self.speed *
    (1.0 - @math.exp(-2.0 * self.speed * dt))
  }
}

///|
pub impl @processes.StochasticProcess1D for OrnsteinUhlenbeckProcess with fn std_deviation(
  self,
  t,
  x0,
  dt,
) raise {
  @processes.StochasticProcess1D::variance(self, t, x0, dt).sqrt()
}
