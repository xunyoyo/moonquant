// Ported from QuantLib v1.44 ql/processes/endeulerdiscretization.hpp.
// Ported from QuantLib v1.44 ql/processes/endeulerdiscretization.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Frank Hövermann

///|
/// Euler end-point discretization for stochastic processes.
pub struct EndEulerDiscretization(Unit)

///|
pub fn EndEulerDiscretization::new() -> EndEulerDiscretization {
  EndEulerDiscretization(())
}

///|
pub impl @processes.StochasticProcessDiscretization for EndEulerDiscretization with fn drift(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.drift(t0 + dt, x0).mul_scalar(dt)
}

///|
pub impl @processes.StochasticProcessDiscretization for EndEulerDiscretization with fn diffusion(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.diffusion(t0 + dt, x0).mul_scalar(dt.sqrt())
}

///|
pub impl @processes.StochasticProcessDiscretization for EndEulerDiscretization with fn covariance(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  let sigma = process.diffusion(t0 + dt, x0)
  sigma.mul_checked(@linear_algebra.transpose(sigma)).mul_scalar(dt)
}

///|
pub impl @processes.StochasticProcess1DDiscretization for EndEulerDiscretization with fn drift(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.drift(t0 + dt, x0) * dt
}

///|
pub impl @processes.StochasticProcess1DDiscretization for EndEulerDiscretization with fn diffusion(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  process.diffusion(t0 + dt, x0) * dt.sqrt()
}

///|
pub impl @processes.StochasticProcess1DDiscretization for EndEulerDiscretization with fn variance(
  _self,
  process,
  t0,
  x0,
  dt,
) raise {
  let sigma = process.diffusion(t0 + dt, x0)
  sigma * sigma * dt
}
