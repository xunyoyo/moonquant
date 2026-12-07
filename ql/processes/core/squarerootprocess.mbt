// Ported from QuantLib v1.44 ql/processes/squarerootprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/squarerootprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
/// Square-root process governed by `dx = a (b - x) dt + sigma sqrt(x) dW`.
pub struct SquareRootProcess {
  base : @processes.StochasticProcess1DBase
  x0 : Double
  mean : Double
  speed : Double
  volatility : Double
}

///|
pub fn SquareRootProcess::new(
  b : Double,
  a : Double,
  sigma : Double,
  x0~ : Double = 0.0,
  discretization~ : &@processes.StochasticProcess1DDiscretization? = Some(
    EulerDiscretization::new(),
  ),
) -> SquareRootProcess {
  {
    base: @processes.StochasticProcess1DBase::new(discretization~),
    x0,
    mean: b,
    speed: a,
    volatility: sigma,
  }
}

///|
pub fn SquareRootProcess::a(self : SquareRootProcess) -> Double {
  self.speed
}

///|
pub fn SquareRootProcess::b(self : SquareRootProcess) -> Double {
  self.mean
}

///|
pub fn SquareRootProcess::sigma(self : SquareRootProcess) -> Double {
  self.volatility
}

///|
pub impl @observe.Observable for SquareRootProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for SquareRootProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for SquareRootProcess with fn x0(self) raise {
  self.x0
}

///|
pub impl @processes.StochasticProcess1D for SquareRootProcess with fn drift(
  self,
  _t,
  x,
) raise {
  self.speed * (self.mean - x)
}

///|
pub impl @processes.StochasticProcess1D for SquareRootProcess with fn diffusion(
  self,
  _t,
  x,
) raise {
  self.volatility * x.sqrt()
}
