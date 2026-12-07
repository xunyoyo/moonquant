// Ported from QuantLib v1.44 ql/processes/geometricbrownianprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/geometricbrownianprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
/// Geometric Brownian-motion process.
pub struct GeometricBrownianMotionProcess {
  base : @processes.StochasticProcess1DBase
  initial_value : Double
  mue : Double
  sigma : Double
}

///|
pub fn GeometricBrownianMotionProcess::new(
  initial_value : Double,
  mue : Double,
  sigma : Double,
) -> GeometricBrownianMotionProcess {
  {
    base: @processes.StochasticProcess1DBase::new(
      discretization=Some(EulerDiscretization::new()),
    ),
    initial_value,
    mue,
    sigma,
  }
}

///|
pub impl @observe.Observable for GeometricBrownianMotionProcess with fn node(
  self,
) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess1D for GeometricBrownianMotionProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess1D for GeometricBrownianMotionProcess with fn x0(
  self,
) raise {
  self.initial_value
}

///|
pub impl @processes.StochasticProcess1D for GeometricBrownianMotionProcess with fn drift(
  self,
  _t,
  x,
) raise {
  self.mue * x
}

///|
pub impl @processes.StochasticProcess1D for GeometricBrownianMotionProcess with fn diffusion(
  self,
  _t,
  x,
) raise {
  self.sigma * x
}
