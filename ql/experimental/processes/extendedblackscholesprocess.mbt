// Ported from QuantLib v1.44 ql/experimental/processes/extendedblackscholesprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/processes/extendedblackscholesprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Frank Hövermann

///|
/// Evolution schemes for ExtendedBlackScholesMertonProcess.
pub(all) enum ExtendedBlackScholesDiscretization {
  Euler
  Milstein
  PredictorCorrector
}

///|
/// Black-Scholes-Merton process with Black volatility and a selectable evolution scheme.
pub struct ExtendedBlackScholesMertonProcess {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv evolution_discretization : ExtendedBlackScholesDiscretization
}

///|
pub fn ExtendedBlackScholesMertonProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  discretization? : &@stochastic.StochasticProcess1DDiscretization,
  evolution_discretization~ : ExtendedBlackScholesDiscretization = Milstein,
) -> ExtendedBlackScholesMertonProcess raise @base.QlError {
  {
    process: @equity.GeneralizedBlackScholesProcess::new(
      x0,
      dividend_yield,
      risk_free_rate,
      black_volatility,
      discretization?,
    ),
    evolution_discretization,
  }
}

///|
fn black_scholes_forward_spread(
  process : @equity.GeneralizedBlackScholesProcess,
  start : Double,
  end : Double,
) -> Double raise @base.QlError {
  process
  .risk_free_rate()
  .get()
  .forward_rate_times(
    start,
    end,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  )
  .rate() -
  process
  .dividend_yield()
  .get()
  .forward_rate_times(
    start,
    end,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  )
  .rate()
}

///|
// In the discretized branch, the discretization must receive the derived
// process so it can call the overridden drift and diffusion.
fn black_scholes_step_discretization(
  process : @equity.GeneralizedBlackScholesProcess,
) -> &@stochastic.StochasticProcess1DDiscretization? raise @base.QlError {
  ignore(process.local_volatility())
  let black_vol = process.black_volatility().get()
  if black_vol.as_black_constant_vol() is Some(_) ||
    black_vol.as_black_variance_curve() is Some(_) {
    None
  } else {
    match process.base_1d().discretization {
      Some(discretization) => Some(discretization)
      None => @base.ql_fail("stochastic process discretization is not set")
    }
  }
}

///|
pub impl @observe.Observable for ExtendedBlackScholesMertonProcess with fn node(
  self,
) {
  @observe.Observable::node(self.process)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn base_1d(
  self,
) {
  self.process.base_1d()
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn publish_self(
  self,
) {
  // 按 D0311 登记：转换结果不转发 diffusion/evolve 覆写，原文 extendedblackscholesprocess.cpp:54-59
  @equity.publish_generalized_black_scholes_process(self.process)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn x0(
  self,
) raise {
  @stochastic.StochasticProcess1D::x0(self.process)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn drift(
  self,
  time,
  underlying,
) raise {
  let sigma = @stochastic.StochasticProcess1D::diffusion(self, time, underlying)
  black_scholes_forward_spread(self.process, time, time + 0.0001) -
  0.5 * sigma * sigma
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn diffusion(
  self,
  time,
  underlying,
) raise {
  self
  .black_volatility()
  .get()
  .black_vol_time(time, underlying, extrapolate=true)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn expectation(
  self,
  time,
  underlying,
  dt,
) raise {
  @stochastic.StochasticProcess1D::expectation(
    self.process,
    time,
    underlying,
    dt,
  )
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn std_deviation(
  self,
  time,
  underlying,
  dt,
) raise {
  match black_scholes_step_discretization(self.process) {
    Some(discretization) => discretization.diffusion(self, time, underlying, dt)
    None =>
      @stochastic.StochasticProcess1D::std_deviation(
        self.process,
        time,
        underlying,
        dt,
      )
  }
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn variance(
  self,
  time,
  underlying,
  dt,
) raise {
  match black_scholes_step_discretization(self.process) {
    Some(discretization) => discretization.variance(self, time, underlying, dt)
    None =>
      @stochastic.StochasticProcess1D::variance(
        self.process,
        time,
        underlying,
        dt,
      )
  }
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn apply(
  self,
  underlying,
  dx,
) {
  @stochastic.StochasticProcess1D::apply(self.process, underlying, dx)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn evolve(
  self,
  time,
  underlying,
  dt,
  dw,
) raise {
  let process : &@stochastic.StochasticProcess1D = self
  match self.evolution_discretization {
    Milstein => {
      let drift = process.drift(time, underlying)
      let sigma = process.diffusion(time, underlying)
      process.apply(
        underlying,
        drift * dt +
        0.5 * (sigma * sigma) * (dw * dw - 1.0) * dt +
        process.diffusion(time, underlying) * dt.sqrt() * dw,
      )
    }
    Euler =>
      process.apply(
        process.expectation(time, underlying, dt),
        process.std_deviation(time, underlying, dt) * dw,
      )
    PredictorCorrector => {
      let predictor = process.apply(
        process.expectation(time, underlying, dt),
        process.std_deviation(time, underlying, dt) * dw,
      )
      let time1 = time + 0.0001
      let sigma0 = process.diffusion(time, underlying)
      let sigma1 = process.diffusion(time + dt, predictor)
      let rate0 = black_scholes_forward_spread(self.process, time, time1) -
        0.5 * (sigma0 * sigma0)
      let rate1 = black_scholes_forward_spread(
          self.process,
          time + dt,
          time1 + dt,
        ) -
        0.5 * (sigma1 * sigma1)
      let drift_term = 0.5 * rate1 + 0.5 * rate0
      let diffusion_term = 0.5 * (sigma1 + sigma0)
      process.apply(
        underlying,
        drift_term * dt + diffusion_term * dt.sqrt() * dw,
      )
    }
  }
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn time(
  self,
  date,
) raise {
  @stochastic.StochasticProcess1D::time(self.process, date)
}

///|
pub impl @stochastic.StochasticProcess1D for ExtendedBlackScholesMertonProcess with fn update(
  self,
) {
  @stochastic.StochasticProcess1D::update(self.process)
}

///|
pub fn ExtendedBlackScholesMertonProcess::state_variable(
  self : ExtendedBlackScholesMertonProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.process.state_variable()
}

///|
pub fn ExtendedBlackScholesMertonProcess::dividend_yield(
  self : ExtendedBlackScholesMertonProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.dividend_yield()
}

///|
pub fn ExtendedBlackScholesMertonProcess::risk_free_rate(
  self : ExtendedBlackScholesMertonProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.risk_free_rate()
}

///|
pub fn ExtendedBlackScholesMertonProcess::black_volatility(
  self : ExtendedBlackScholesMertonProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.process.black_volatility()
}

///|
pub fn ExtendedBlackScholesMertonProcess::local_volatility(
  self : ExtendedBlackScholesMertonProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  self.process.local_volatility()
}
