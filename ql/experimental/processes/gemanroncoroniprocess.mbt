// Ported from QuantLib v1.44 ql/experimental/processes/gemanroncoroniprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/processes/gemanroncoroniprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Mean-reverting electricity price process with seasonal drift and jumps.
pub struct GemanRoncoroniProcess {
  priv base : @stochastic.StochasticProcess1DBase
  priv initial_value : Double
  priv alpha : Double
  priv beta : Double
  priv gamma : Double
  priv delta : Double
  priv eps : Double
  priv zeta : Double
  priv d : Double
  priv k : Double
  priv tau : Double
  priv sig2 : Double
  priv a : Double
  priv b : Double
  priv theta1 : Double
  priv theta2 : Double
  priv theta3 : Double
  priv psi : Double
  priv mut rng : @randomnumbers.MersenneTwisterUniformRng?
}

///|
pub fn GemanRoncoroniProcess::new(
  x0 : Double,
  alpha : Double,
  beta : Double,
  gamma : Double,
  delta : Double,
  eps : Double,
  zeta : Double,
  d : Double,
  k : Double,
  tau : Double,
  sig2 : Double,
  a : Double,
  b : Double,
  theta1 : Double,
  theta2 : Double,
  theta3 : Double,
  psi : Double,
) -> GemanRoncoroniProcess {
  {
    base: @stochastic.StochasticProcess1DBase::new(
      discretization=Some(@core.EulerDiscretization::new()),
    ),
    initial_value: x0,
    alpha,
    beta,
    gamma,
    delta,
    eps,
    zeta,
    d,
    k,
    tau,
    sig2,
    a,
    b,
    theta1,
    theta2,
    theta3,
    psi,
    rng: None,
  }
}

///|
pub fn GemanRoncoroniProcess::x0(self : GemanRoncoroniProcess) -> Double {
  self.initial_value
}

///|
fn GemanRoncoroniProcess::seasonal_mean(
  self : GemanRoncoroniProcess,
  t : Double,
) -> Double {
  self.alpha +
  self.beta * t +
  self.gamma * @core_math.cos(self.eps + 2.0 * @base.M_PI * t) +
  self.delta * @core_math.cos(self.zeta + 4.0 * @base.M_PI * t)
}

///|
fn GemanRoncoroniProcess::instantaneous_variance(
  self : GemanRoncoroniProcess,
  t : Double,
) -> Double {
  let seasonality = @core_math.cos(@base.M_PI * t + self.b)
  self.sig2 + self.a * (seasonality * seasonality)
}

///|
pub impl @observe.Observable for GemanRoncoroniProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @stochastic.StochasticProcess1D for GemanRoncoroniProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @stochastic.StochasticProcess1D for GemanRoncoroniProcess with fn x0(
  self,
) raise {
  self.x0()
}

///|
pub impl @stochastic.StochasticProcess1D for GemanRoncoroniProcess with fn drift(
  self,
  t,
  x,
) raise {
  let mean = self.seasonal_mean(t)
  let mean_derivative = self.beta -
    self.gamma *
    2.0 *
    @base.M_PI *
    @core_math.sin(self.eps + 2.0 * @base.M_PI * t) -
    self.delta *
    4.0 *
    @base.M_PI *
    @core_math.sin(self.zeta + 4.0 * @base.M_PI * t)
  mean_derivative + self.theta1 * (mean - x)
}

///|
pub impl @stochastic.StochasticProcess1D for GemanRoncoroniProcess with fn diffusion(
  self,
  t,
  _x,
) raise {
  self.instantaneous_variance(t).sqrt()
}

///|
pub impl @stochastic.StochasticProcess1D for GemanRoncoroniProcess with fn std_deviation(
  self,
  t0,
  _x0,
  dt,
) raise {
  let variance = self.instantaneous_variance(t0)
  (variance /
  (2.0 * self.theta1) *
  (1.0 - @core_math.exp(-2.0 * self.theta1 * dt))).sqrt()
}

///|
pub impl @stochastic.StochasticProcess1D for GemanRoncoroniProcess with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  let rng = match self.rng {
    Some(rng) => rng
    None => {
      let seed = (1234.0 * dw + 56789.0).to_uint64()
      let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed~)
      self.rng = Some(rng)
      rng
    }
  }
  let du = @linear_algebra.QlArray::from_iter(
    [rng.nextReal(), rng.nextReal()].iter(),
  )
  self.evolve_with_uniforms(t0, x0, dt, dw, du)
}

///|
/// Evolves with supplied uniforms for the interarrival time and jump size.
pub fn GemanRoncoroniProcess::evolve_with_uniforms(
  self : GemanRoncoroniProcess,
  t0 : Double,
  x0 : Double,
  dt : Double,
  dw : Double,
  du : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  let t = t0 + 0.5 * dt
  let mean = self.seasonal_mean(t)
  let jump = -1.0 /
    self.theta3 *
    @core_math.ln(
      1.0 + du.get_checked(1) * (@core_math.exp(-self.theta3 * self.psi) - 1.0),
    )
  if x0 <= mean + self.d {
    let process : &@stochastic.StochasticProcess1D = self
    // The base evolution calls the virtual expectation and standard deviation.
    let evolved = process.apply(
      process.expectation(t, x0, dt),
      process.std_deviation(t, x0, dt) * dw,
    )
    let intensity = self.theta2 *
      (
        2.0 / (1.0 + @core_math.sin(@base.M_PI * (t - self.tau) / self.k).abs()) -
        1.0
      )
    let interarrival = -1.0 / intensity * @core_math.ln(du.get_checked(0))
    if interarrival < dt {
      evolved + jump
    } else {
      evolved
    }
  } else {
    x0 - jump
  }
}
