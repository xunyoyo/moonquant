// Ported from QuantLib v1.44 ql/processes/eulerdiscretization.hpp.
// Ported from QuantLib v1.44 ql/processes/eulerdiscretization.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
/// Euler discretization for stochastic processes.
pub struct EulerDiscretization(Unit)

///|
pub fn EulerDiscretization::new() -> EulerDiscretization {
  EulerDiscretization(())
}

///|
pub impl @processes.StochasticProcessDiscretization for EulerDiscretization with fn drift(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.drift(t0, x0).mul_scalar(dt)
}

///|
pub impl @processes.StochasticProcessDiscretization for EulerDiscretization with fn diffusion(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.diffusion(t0, x0).mul_scalar(dt.sqrt())
}

///|
pub impl @processes.StochasticProcessDiscretization for EulerDiscretization with fn covariance(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  let sigma = process.diffusion(t0, x0)
  sigma.mul_checked(@linear_algebra.transpose(sigma)).mul_scalar(dt)
}

///|
pub impl @processes.StochasticProcess1DDiscretization for EulerDiscretization with fn drift(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.drift(t0, x0) * dt
}

///|
pub impl @processes.StochasticProcess1DDiscretization for EulerDiscretization with fn diffusion(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.diffusion(t0, x0) * dt.sqrt()
}

///|
pub impl @processes.StochasticProcess1DDiscretization for EulerDiscretization with fn variance(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  let sigma = process.diffusion(t0, x0)
  sigma * sigma * dt
}
