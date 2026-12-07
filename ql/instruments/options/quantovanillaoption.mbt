// Ported from QuantLib v1.44 ql/instruments/quantovanillaoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/quantovanillaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub(all) struct QuantoOptionResults[R] {
  base_results : R
  mut qvega : Double?
  mut qrho : Double?
  mut qlambda : Double?
}

///|
pub fn[R : @valuation.PricingEngineResults] QuantoOptionResults::new(
  base_results : R,
) -> Self[R] {
  let results : QuantoOptionResults[R] = {
    base_results,
    qvega: None,
    qrho: None,
    qlambda: None,
  }
  results.reset()
  results
}

///|
pub fn[R : @valuation.PricingEngineResults] QuantoOptionResults::reset(
  self : Self[R],
) -> Unit {
  @valuation.PricingEngineResults::reset(self.base_results)
  self.qvega = None
  self.qrho = None
  self.qlambda = None
}

///|
pub impl[R : @valuation.InstrumentEngineResults] @valuation.InstrumentEngineResults for QuantoOptionResults[
  R,
] with fn instrument_results(self) {
  @valuation.InstrumentEngineResults::instrument_results(self.base_results)
}

///|
pub impl[R : @valuation.PricingEngineResults] @valuation.PricingEngineResults for QuantoOptionResults[
  R,
] with fn reset(self) {
  self.reset()
}

///|
pub struct QuantoVanillaOption {
  option : @instruments.OneAssetOption
  priv mut qvega_value : Double?
  priv mut qrho_value : Double?
  priv mut qlambda_value : Double?
}

///|
pub fn QuantoVanillaOption::new(
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    qvega_value: None,
    qrho_value: None,
    qlambda_value: None,
  }
}

///|
pub fn QuantoVanillaOption::qvega(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qvega_value {
    Some(value) => value
    None => @base.ql_fail("exchange rate vega calculation failed")
  }
}

///|
pub fn QuantoVanillaOption::qrho(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qrho_value {
    Some(value) => value
    None => @base.ql_fail("foreign interest rate rho calculation failed")
  }
}

///|
pub fn QuantoVanillaOption::qlambda(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qlambda_value {
    Some(value) => value
    None => @base.ql_fail("quanto correlation sensitivity calculation failed")
  }
}

///|
pub fn QuantoVanillaOption::fetch_results(
  self : Self,
  results : QuantoOptionResults[@instruments.OneAssetOptionResults],
) -> Unit {
  @instruments.OneAssetOption::fetch_results(self.option, results.base_results)
  self.qrho_value = results.qrho
  self.qvega_value = results.qvega
  self.qlambda_value = results.qlambda
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait QuantoVanillaOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    @valuation.OptionArguments,
    QuantoOptionResults[@instruments.OneAssetOptionResults],
  ]
}

///|
pub fn QuantoVanillaOption::set_pricing_engine(
  self : Self,
  engine : &QuantoVanillaOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    QuantoVanillaOptionEngine::core(engine),
    fn(arguments) {
      @valuation.OptionInstrument::setup_arguments(self.option, arguments)
    },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for QuantoVanillaOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for QuantoVanillaOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for QuantoVanillaOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for QuantoVanillaOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
  self.qvega_value = Some(0.0)
  self.qrho_value = Some(0.0)
  self.qlambda_value = Some(0.0)
}

///|
pub impl @valuation.OptionInstrument for QuantoVanillaOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}
