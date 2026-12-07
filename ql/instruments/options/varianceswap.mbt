// Ported from QuantLib v1.44 ql/instruments/varianceswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/varianceswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2008 StatPro Italia srl

///|
pub struct VarianceSwap {
  instrument_base : @valuation.InstrumentBase
  swap_position : @valuation.Position
  swap_strike : Double
  swap_notional : Double
  swap_start_date : @time.Date
  swap_maturity_date : @time.Date
  mut variance_value : Double?
}

///|
pub fn VarianceSwap::new(
  position : @valuation.Position,
  strike : Double,
  notional : Double,
  start_date : @time.Date,
  maturity_date : @time.Date,
) -> Self raise @base.QlError {
  {
    instrument_base: @valuation.InstrumentBase::new(),
    swap_position: position,
    swap_strike: strike,
    swap_notional: notional,
    swap_start_date: start_date,
    swap_maturity_date: maturity_date,
    variance_value: None,
  }
}

///|
pub fn VarianceSwap::strike(self : Self) -> Double {
  self.swap_strike
}

///|
pub fn VarianceSwap::position(self : Self) -> @valuation.Position {
  self.swap_position
}

///|
pub fn VarianceSwap::start_date(self : Self) -> @time.Date {
  self.swap_start_date
}

///|
pub fn VarianceSwap::maturity_date(self : Self) -> @time.Date {
  self.swap_maturity_date
}

///|
pub fn VarianceSwap::notional(self : Self) -> Double {
  self.swap_notional
}

///|
pub fn VarianceSwap::variance(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.variance_value {
    Some(value) => value
    None => @base.ql_fail("result not available")
  }
}

///|
pub struct VarianceSwapArguments {
  mut position : @valuation.Position?
  mut strike : Double?
  mut notional : Double?
  mut start_date : @time.Date?
  mut maturity_date : @time.Date?
}

///|
pub fn VarianceSwapArguments::new() -> Self {
  {
    position: None,
    strike: None,
    notional: None,
    start_date: None,
    maturity_date: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for VarianceSwapArguments with fn validate(
  self,
) raise {
  let strike = self.strike.unwrap_or(0.0)
  @base.ql_require(self.strike is Some(_), "no strike given")
  @base.ql_require(strike > 0.0, "negative or null strike given")
  let notional = self.notional.unwrap_or(0.0)
  @base.ql_require(self.notional is Some(_), "no notional given")
  @base.ql_require(notional > 0.0, "negative or null notional given")
  @base.ql_require(self.start_date is Some(_), "null start date given")
  @base.ql_require(self.maturity_date is Some(_), "null maturity date given")
}

///|
pub struct VarianceSwapResults {
  base_results : @valuation.InstrumentResults
  mut variance : Double?
}

///|
pub fn VarianceSwapResults::new() -> Self {
  { base_results: @valuation.InstrumentResults::new(), variance: None, }
}

///|
pub fn VarianceSwapResults::set_variance(
  self : Self,
  variance : Double,
) -> Unit {
  self.variance = Some(variance)
}

///|
pub fn VarianceSwapResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.base_results)
  self.variance = None
}

///|
pub impl @valuation.InstrumentEngineResults for VarianceSwapResults with fn instrument_results(
  self,
) {
  self.base_results
}

///|
pub impl @valuation.PricingEngineResults for VarianceSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub fn VarianceSwap::setup_arguments(
  self : Self,
  args : VarianceSwapArguments,
) -> Unit {
  args.position = Some(self.swap_position)
  args.strike = Some(self.swap_strike)
  args.notional = Some(self.swap_notional)
  args.start_date = Some(self.swap_start_date)
  args.maturity_date = Some(self.swap_maturity_date)
}

///|
pub fn VarianceSwap::fetch_results(
  self : Self,
  results : VarianceSwapResults,
) -> Unit {
  @valuation.InstrumentBase::set_results(
    self.instrument_base,
    results.base_results,
  )
  self.variance_value = results.variance
}

///|
pub impl @observe.Observable for VarianceSwap with fn node(self) {
  @valuation.InstrumentBase::node(self.instrument_base)
}

///|
pub impl @valuation.Instrument for VarianceSwap with fn base(self) {
  self.instrument_base
}

///|
pub impl @valuation.Instrument for VarianceSwap with fn is_expired(self) raise {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(self.swap_maturity_date),
  )
}

///|
pub impl @valuation.Instrument for VarianceSwap with fn setup_expired(self) raise {
  self.variance_value = None
  @valuation.InstrumentBase::set_results(
    self.instrument_base,
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
}

///|
pub(open) trait VarianceSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    VarianceSwapArguments,
    VarianceSwapResults,
  ]
}

///|
pub fn VarianceSwap::set_pricing_engine(
  self : Self,
  engine : &VarianceSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    VarianceSwapEngine::core(engine),
    fn(args) { self.setup_arguments(args) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
