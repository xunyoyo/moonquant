// Ported from QuantLib v1.44 ql/experimental/processes/vegastressedblackscholesprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/processes/vegastressedblackscholesprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Michael Heckl

///|
/// Generalized Black-Scholes process with an additive local volatility stress.
pub struct VegaStressedBlackScholesProcess {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut lower_time_border : Double
  priv mut upper_time_border : Double
  priv mut lower_asset_border : Double
  priv mut upper_asset_border : Double
  priv mut stress_level : Double
}

///|
pub fn VegaStressedBlackScholesProcess::new(
  x0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  lower_time_border_for_stress_test~ : Double = 0.0,
  upper_time_border_for_stress_test~ : Double = 1000000.0,
  lower_asset_border_for_stress_test~ : Double = 0.0,
  upper_asset_border_for_stress_test~ : Double = 1000000.0,
  stress_level~ : Double = 0.0,
  discretization? : &@stochastic.StochasticProcess1DDiscretization,
) -> VegaStressedBlackScholesProcess raise @base.QlError {
  {
    process: @equity.GeneralizedBlackScholesProcess::new(
      x0,
      dividend_yield,
      risk_free_rate,
      black_volatility,
      discretization?,
    ),
    lower_time_border: lower_time_border_for_stress_test,
    upper_time_border: upper_time_border_for_stress_test,
    lower_asset_border: lower_asset_border_for_stress_test,
    upper_asset_border: upper_asset_border_for_stress_test,
    stress_level,
  }
}

///|
pub fn VegaStressedBlackScholesProcess::get_lower_time_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
) -> Double {
  self.lower_time_border
}

///|
pub fn VegaStressedBlackScholesProcess::get_upper_time_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
) -> Double {
  self.upper_time_border
}

///|
pub fn VegaStressedBlackScholesProcess::get_lower_asset_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
) -> Double {
  self.lower_asset_border
}

///|
pub fn VegaStressedBlackScholesProcess::get_upper_asset_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
) -> Double {
  self.upper_asset_border
}

///|
pub fn VegaStressedBlackScholesProcess::get_stress_level(
  self : VegaStressedBlackScholesProcess,
) -> Double {
  self.stress_level
}

///|
pub fn VegaStressedBlackScholesProcess::set_lower_time_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
  border : Double,
) -> Unit {
  self.lower_time_border = border
  @stochastic.StochasticProcess1D::update(self)
}

///|
pub fn VegaStressedBlackScholesProcess::set_upper_time_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
  border : Double,
) -> Unit {
  self.upper_time_border = border
  @stochastic.StochasticProcess1D::update(self)
}

///|
pub fn VegaStressedBlackScholesProcess::set_lower_asset_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
  border : Double,
) -> Unit {
  self.lower_asset_border = border
  @stochastic.StochasticProcess1D::update(self)
}

///|
pub fn VegaStressedBlackScholesProcess::set_upper_asset_border_for_stress_test(
  self : VegaStressedBlackScholesProcess,
  border : Double,
) -> Unit {
  self.upper_asset_border = border
  @stochastic.StochasticProcess1D::update(self)
}

///|
pub fn VegaStressedBlackScholesProcess::set_stress_level(
  self : VegaStressedBlackScholesProcess,
  stress_level : Double,
) -> Unit {
  self.stress_level = stress_level
  @stochastic.StochasticProcess1D::update(self)
}

///|
pub impl @observe.Observable for VegaStressedBlackScholesProcess with fn node(
  self,
) {
  @observe.Observable::node(self.process)
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn base_1d(
  self,
) {
  self.process.base_1d()
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn publish_self(
  self,
) {
  // 按 D0311 登记：转换结果不转发 diffusion/evolve 覆写，原文 vegastressedblackscholesprocess.cpp:101-106
  @equity.publish_generalized_black_scholes_process(self.process)
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn x0(
  self,
) raise {
  @stochastic.StochasticProcess1D::x0(self.process)
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn drift(
  self,
  time,
  underlying,
) raise {
  let sigma = @stochastic.StochasticProcess1D::diffusion(self, time, underlying)
  black_scholes_forward_spread(self.process, time, time + 0.0001) -
  0.5 * sigma * sigma
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn diffusion(
  self,
  time,
  underlying,
) raise {
  let stressed = self.lower_time_border <= time &&
    time <= self.upper_time_border &&
    self.lower_asset_border <= underlying &&
    underlying <= self.upper_asset_border
  let sigma = @stochastic.StochasticProcess1D::diffusion(
    self.process,
    time,
    underlying,
  )
  if stressed {
    sigma + self.stress_level
  } else {
    sigma
  }
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn expectation(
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
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn std_deviation(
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
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn variance(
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
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn evolve(
  self,
  time,
  underlying,
  dt,
  dw,
) raise {
  match black_scholes_step_discretization(self.process) {
    None =>
      @stochastic.StochasticProcess1D::evolve(
        self.process,
        time,
        underlying,
        dt,
        dw,
      )
    Some(discretization) => {
      let drift = discretization.drift(self, time, underlying, dt)
      let diffusion = @stochastic.StochasticProcess1D::std_deviation(
        self, time, underlying, dt,
      )
      @stochastic.StochasticProcess1D::apply(
        self,
        underlying,
        drift + diffusion * dw,
      )
    }
  }
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn apply(
  self,
  underlying,
  dx,
) {
  @stochastic.StochasticProcess1D::apply(self.process, underlying, dx)
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn time(
  self,
  date,
) raise {
  @stochastic.StochasticProcess1D::time(self.process, date)
}

///|
pub impl @stochastic.StochasticProcess1D for VegaStressedBlackScholesProcess with fn update(
  self,
) {
  @stochastic.StochasticProcess1D::update(self.process)
}

///|
pub fn VegaStressedBlackScholesProcess::state_variable(
  self : VegaStressedBlackScholesProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.process.state_variable()
}

///|
pub fn VegaStressedBlackScholesProcess::dividend_yield(
  self : VegaStressedBlackScholesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.dividend_yield()
}

///|
pub fn VegaStressedBlackScholesProcess::risk_free_rate(
  self : VegaStressedBlackScholesProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.process.risk_free_rate()
}

///|
pub fn VegaStressedBlackScholesProcess::black_volatility(
  self : VegaStressedBlackScholesProcess,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.process.black_volatility()
}

///|
pub fn VegaStressedBlackScholesProcess::local_volatility(
  self : VegaStressedBlackScholesProcess,
) -> @observe.Handle[&@equityfx.LocalVolTermStructure] raise @base.QlError {
  self.process.local_volatility()
}
