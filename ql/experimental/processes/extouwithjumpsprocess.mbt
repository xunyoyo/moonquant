// Ported from QuantLib v1.44 ql/experimental/processes/extouwithjumpsprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/processes/extouwithjumpsprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Ornstein-Uhlenbeck process with exponentially distributed positive jumps.
pub struct ExtOUWithJumpsProcess {
  priv base : @stochastic.StochasticProcessBase
  priv process : ExtendedOrnsteinUhlenbeckProcess
  priv y0 : Double
  priv beta : Double
  priv jump_intensity : Double
  priv eta : Double
  priv cumulative_normal : @distributions.CumulativeNormalDistribution
}

///|
pub fn ExtOUWithJumpsProcess::new(
  process : ExtendedOrnsteinUhlenbeckProcess,
  y0 : Double,
  beta : Double,
  jump_intensity : Double,
  eta : Double,
) -> ExtOUWithJumpsProcess raise @base.QlError {
  {
    base: @stochastic.StochasticProcessBase::new(),
    process,
    y0,
    beta,
    jump_intensity,
    eta,
    cumulative_normal: @distributions.CumulativeNormalDistribution::new(),
  }
}

///|
pub fn ExtOUWithJumpsProcess::beta(self : ExtOUWithJumpsProcess) -> Double {
  self.beta
}

///|
pub fn ExtOUWithJumpsProcess::eta(self : ExtOUWithJumpsProcess) -> Double {
  self.eta
}

///|
pub fn ExtOUWithJumpsProcess::jump_intensity(
  self : ExtOUWithJumpsProcess,
) -> Double {
  self.jump_intensity
}

///|
pub fn ExtOUWithJumpsProcess::get_extended_ornstein_uhlenbeck_process(
  self : ExtOUWithJumpsProcess,
) -> ExtendedOrnsteinUhlenbeckProcess {
  self.process
}

///|
pub impl @observe.Observable for ExtOUWithJumpsProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn base(
  self,
) {
  self.base
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn size(
  _self,
) {
  2
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn factors(
  _self,
) {
  3
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn initial_values(
  self,
) raise {
  @linear_algebra.QlArray::from_iter([self.process.x0(), self.y0].iter())
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn drift(
  self,
  time,
  x,
) raise {
  @linear_algebra.QlArray::from_iter(
    [
      @stochastic.StochasticProcess1D::drift(
        self.process,
        time,
        x.get_checked(0),
      ),
      -self.beta * x.get_checked(1),
    ].iter(),
  )
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn diffusion(
  self,
  time,
  x,
) raise {
  let result = @linear_algebra.Matrix::new(2, 2)
  result.set(
    (0, 0),
    @stochastic.StochasticProcess1D::diffusion(
      self.process,
      time,
      x.get_checked(0),
    ),
  )
  result
}

///|
pub impl @stochastic.StochasticProcess for ExtOUWithJumpsProcess with fn evolve(
  self,
  time,
  x,
  dt,
  dw,
) raise {
  let result = @linear_algebra.QlArray::new(2)
  result.set(
    0,
    @stochastic.StochasticProcess1D::evolve(
      self.process,
      time,
      x.get_checked(0),
      dt,
      dw.get_checked(0),
    ),
  )
  result.set(1, x.get_checked(1) * @core_math.exp(-self.beta * dt))

  let epsilon = @base.QL_EPSILON
  let lower = epsilon
  let upper = 1.0 - epsilon
  let raw_interarrival_uniform = self.cumulative_normal.evaluate(
    dw.get_checked(1),
  )
  let bounded_interarrival_uniform = if raw_interarrival_uniform < lower {
    lower
  } else if raw_interarrival_uniform > upper {
    upper
  } else {
    raw_interarrival_uniform
  }
  let interarrival = -1.0 /
    self.jump_intensity *
    @core_math.ln(bounded_interarrival_uniform)
  if interarrival < dt {
    let raw_jump_uniform = self.cumulative_normal.evaluate(dw.get_checked(2))
    let bounded_jump_uniform = if raw_jump_uniform < lower {
      lower
    } else if raw_jump_uniform > upper {
      upper
    } else {
      raw_jump_uniform
    }
    let jump_size = -1.0 / self.eta * @core_math.ln(bounded_jump_uniform)
    result.set(1, result.get_checked(1) + jump_size)
  }
  result
}
