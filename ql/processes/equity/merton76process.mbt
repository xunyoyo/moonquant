// Ported from QuantLib v1.44 ql/processes/merton76process.hpp.
// Ported from QuantLib v1.44 ql/processes/merton76process.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
/// Merton-76 jump-diffusion process.
pub struct Merton76Process {
  priv base_ : @processes.StochasticProcess1DBase
  priv black_process_ : BlackScholesMertonProcess
  priv jump_intensity_ : @observe.Handle[&@quotes.Quote]
  priv log_mean_jump_ : @observe.Handle[&@quotes.Quote]
  priv log_jump_volatility_ : @observe.Handle[&@quotes.Quote]
}

///|
/// Constructs the process with the supplied jump parameters and discretization.
pub fn Merton76Process::new(
  state_variable : @observe.Handle[&@quotes.Quote],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  black_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
  jump_intensity : @observe.Handle[&@quotes.Quote],
  log_mean_jump : @observe.Handle[&@quotes.Quote],
  log_jump_volatility : @observe.Handle[&@quotes.Quote],
  discretization? : &@processes.StochasticProcess1DDiscretization,
) -> Merton76Process raise @base.QlError {
  let discretization = match discretization {
    Some(discretization) => discretization
    None => @core.EulerDiscretization::new()
  }
  let black_process = BlackScholesMertonProcess::new(
    state_variable,
    dividend_yield,
    risk_free_rate,
    black_volatility,
    discretization~,
  )
  let process = Merton76Process::{
    base_: @processes.StochasticProcess1DBase::new(
      discretization=Some(discretization),
    ),
    black_process_: black_process,
    jump_intensity_: jump_intensity,
    log_mean_jump_: log_mean_jump,
    log_jump_volatility_: log_jump_volatility,
  }
  let node = process.base_1d().node()
  node.register_with(@observe.Observable::node(black_process))
  node.register_with(@observe.Observable::node(jump_intensity))
  node.register_with(@observe.Observable::node(log_mean_jump))
  node.register_with(@observe.Observable::node(log_jump_volatility))
  process
}

///|
/// Returns the underlying process state.
pub fn Merton76Process::base_1d(
  self : Merton76Process,
) -> @processes.StochasticProcess1DBase {
  self.base_
}

///|
pub impl @observe.Observable for Merton76Process with fn node(self) {
  self.base_1d().node()
}

///|
pub impl @processes.StochasticProcess1D for Merton76Process with fn base_1d(
  self,
) {
  self.base_
}

///|
pub impl @processes.StochasticProcess1D for Merton76Process with fn x0(self) raise @base.QlError {
  @processes.StochasticProcess1D::x0(self.black_process_)
}

///|
pub impl @processes.StochasticProcess1D for Merton76Process with fn drift(
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("Merton76Process does not implement drift")
}

///|
pub impl @processes.StochasticProcess1D for Merton76Process with fn diffusion(
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("Merton76Process does not implement diffusion")
}

///|
pub impl @processes.StochasticProcess1D for Merton76Process with fn apply(
  _,
  _,
  _,
) raise @base.QlError {
  @base.ql_fail("Merton76Process does not implement apply")
}

///|
pub impl @processes.StochasticProcess1D for Merton76Process with fn time(
  self,
  date,
) raise @base.QlError {
  @processes.StochasticProcess1D::time(self.black_process_, date)
}

///|
pub fn Merton76Process::state_variable(
  self : Merton76Process,
) -> @observe.Handle[&@quotes.Quote] {
  self.black_process_.state_variable()
}

///|
pub fn Merton76Process::dividend_yield(
  self : Merton76Process,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.black_process_.dividend_yield()
}

///|
pub fn Merton76Process::risk_free_rate(
  self : Merton76Process,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.black_process_.risk_free_rate()
}

///|
pub fn Merton76Process::black_volatility(
  self : Merton76Process,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  self.black_process_.black_volatility()
}

///|
pub fn Merton76Process::jump_intensity(
  self : Merton76Process,
) -> @observe.Handle[&@quotes.Quote] {
  self.jump_intensity_
}

///|
pub fn Merton76Process::log_mean_jump(
  self : Merton76Process,
) -> @observe.Handle[&@quotes.Quote] {
  self.log_mean_jump_
}

///|
pub fn Merton76Process::log_jump_volatility(
  self : Merton76Process,
) -> @observe.Handle[&@quotes.Quote] {
  self.log_jump_volatility_
}
