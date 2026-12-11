// Ported from QuantLib v1.44 ql/experimental/variancegamma/variancegammaprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/variancegamma/variancegammaprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
/// Variance Gamma stochastic process.
pub struct VarianceGammaProcess {
  priv base_ : @processes.StochasticProcess1DBase
  priv s0_ : @observe.Handle[&@quotes.Quote]
  priv dividend_yield_ : @observe.Handle[&@yield.YieldTermStructure]
  priv risk_free_rate_ : @observe.Handle[&@yield.YieldTermStructure]
  priv sigma_ : Double
  priv nu_ : Double
  priv theta_ : Double
}

///|
/// Constructs the process and observes its spot and yield handles.
pub fn VarianceGammaProcess::new(
  s0 : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  sigma : Double,
  nu : Double,
  theta : Double,
) -> Self raise @base.QlError {
  let process = VarianceGammaProcess::{
    base_: @processes.StochasticProcess1DBase::new(
      discretization=Some(@core.EulerDiscretization::new()),
    ),
    s0_: s0,
    dividend_yield_: dividend_yield,
    risk_free_rate_: risk_free_rate,
    sigma_: sigma,
    nu_: nu,
    theta_: theta,
  }
  let node = process.base_1d().node()
  node.register_with(@observe.Observable::node(s0))
  node.register_with(@observe.Observable::node(dividend_yield))
  node.register_with(@observe.Observable::node(risk_free_rate))
  process
}

///|
pub fn VarianceGammaProcess::base_1d(
  self : VarianceGammaProcess,
) -> @processes.StochasticProcess1DBase {
  self.base_
}

///|
pub fn VarianceGammaProcess::sigma(self : VarianceGammaProcess) -> Double {
  self.sigma_
}

///|
pub fn VarianceGammaProcess::nu(self : VarianceGammaProcess) -> Double {
  self.nu_
}

///|
pub fn VarianceGammaProcess::theta(self : VarianceGammaProcess) -> Double {
  self.theta_
}

///|
pub fn VarianceGammaProcess::s0(
  self : VarianceGammaProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.s0_
}

///|
pub fn VarianceGammaProcess::dividend_yield(
  self : VarianceGammaProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.dividend_yield_
}

///|
pub fn VarianceGammaProcess::risk_free_rate(
  self : VarianceGammaProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free_rate_
}

///|
pub impl @observe.Observable for VarianceGammaProcess with fn node(self) {
  self.base_1d().node()
}

///|
pub impl @processes.StochasticProcess1D for VarianceGammaProcess with fn base_1d(
  self,
) {
  self.base_
}

///|
pub impl @processes.StochasticProcess1D for VarianceGammaProcess with fn x0(
  self,
) raise @base.QlError {
  self.s0_.get().value()
}

///|
pub impl @processes.StochasticProcess1D for VarianceGammaProcess with fn drift(
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("not implemented yet")
}

///|
pub impl @processes.StochasticProcess1D for VarianceGammaProcess with fn diffusion(
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("not implemented yet")
}
