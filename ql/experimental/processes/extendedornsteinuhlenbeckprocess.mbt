// Ported from QuantLib v1.44 ql/experimental/processes/extendedornsteinuhlenbeckprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/processes/extendedornsteinuhlenbeckprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Integration schemes for the time-dependent mean. Trapezodial keeps the
/// spelling of the QuantLib enumerator.
pub(all) enum ExtendedOrnsteinUhlenbeckDiscretization {
  MidPoint
  Trapezodial
  GaussLobatto
}

///|
/// Ornstein-Uhlenbeck process with a time-dependent mean level.
pub struct ExtendedOrnsteinUhlenbeckProcess {
  priv base : @stochastic.StochasticProcess1DBase
  priv process : @core.OrnsteinUhlenbeckProcess
  priv level : (Double) -> Double raise
  priv integration_accuracy : Double
  priv discretization : ExtendedOrnsteinUhlenbeckDiscretization
}

///|
pub fn ExtendedOrnsteinUhlenbeckProcess::new(
  speed : Double,
  volatility : Double,
  x0 : Double,
  level : (Double) -> Double raise,
  discretization~ : ExtendedOrnsteinUhlenbeckDiscretization = MidPoint,
  integration_accuracy~ : Double = 1.0e-4,
) -> ExtendedOrnsteinUhlenbeckProcess raise @base.QlError {
  let process = @core.OrnsteinUhlenbeckProcess::new(speed, volatility, x0~)
  @base.ql_require(speed >= 0.0, "negative a given")
  {
    base: @stochastic.StochasticProcess1DBase::new(),
    process,
    level,
    integration_accuracy,
    discretization,
  }
}

///|
pub fn ExtendedOrnsteinUhlenbeckProcess::x0(
  self : ExtendedOrnsteinUhlenbeckProcess,
) -> Double {
  self.process.x0()
}

///|
pub fn ExtendedOrnsteinUhlenbeckProcess::speed(
  self : ExtendedOrnsteinUhlenbeckProcess,
) -> Double {
  self.process.speed()
}

///|
pub fn ExtendedOrnsteinUhlenbeckProcess::volatility(
  self : ExtendedOrnsteinUhlenbeckProcess,
) -> Double {
  self.process.volatility()
}

///|
pub impl @observe.Observable for ExtendedOrnsteinUhlenbeckProcess with fn node(
  self,
) {
  self.base.node()
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn base_1d(
  self,
) {
  self.base
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn x0(
  self,
) raise {
  self.x0()
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn drift(
  self,
  time,
  x,
) raise {
  let drift = @stochastic.StochasticProcess1D::drift(self.process, time, x)
  // Narrow callback errors at the process trait boundary per K0057.
  drift + self.speed() * @base.ql_wrap(() => (self.level)(time))
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn diffusion(
  self,
  time,
  x,
) raise {
  @stochastic.StochasticProcess1D::diffusion(self.process, time, x)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn std_deviation(
  self,
  time,
  x0,
  dt,
) raise {
  @stochastic.StochasticProcess1D::std_deviation(self.process, time, x0, dt)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn variance(
  self,
  time,
  x0,
  dt,
) raise {
  @stochastic.StochasticProcess1D::variance(self.process, time, x0, dt)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedOrnsteinUhlenbeckProcess with fn expectation(
  self,
  time,
  x0,
  dt,
) raise {
  let speed = self.speed()
  let end = time + dt
  // Narrow callback and integration errors at the process trait boundary per K0057.
  @base.ql_wrap(() => {
    match self.discretization {
      MidPoint => {
        let mean = @stochastic.StochasticProcess1D::expectation(
          self.process,
          time,
          x0,
          dt,
        )
        mean +
        (self.level)(time + 0.5 * dt) * (1.0 - @core_math.exp(-speed * dt))
      }
      Trapezodial => {
        let end_level = (self.level)(end)
        let start_level = (self.level)(time)
        let decay = @core_math.exp(-speed * dt)
        let mean = @stochastic.StochasticProcess1D::expectation(
          self.process,
          time,
          x0,
          dt,
        )
        mean +
        end_level -
        decay * start_level -
        (end_level - start_level) / (speed * dt) * (1.0 - decay)
      }
      GaussLobatto => {
        let mean = @stochastic.StochasticProcess1D::expectation(
          self.process,
          time,
          x0,
          dt,
        )
        let integrator = @integrals.GaussLobattoIntegral::new(
          100000,
          self.integration_accuracy,
        )
        mean +
        speed *
        @core_math.exp(-speed * end) *
        @integrals.Integrator::call(
          integrator,
          x => (self.level)(x) * @core_math.exp(speed * x),
          time,
          end,
        )
      }
    }
  })
}
