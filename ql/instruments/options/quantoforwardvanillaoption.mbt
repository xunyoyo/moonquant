// Ported from QuantLib v1.44 ql/instruments/quantoforwardvanillaoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/quantoforwardvanillaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct QuantoForwardVanillaOption {
  option : ForwardVanillaOption
  mut qvega_value : Double?
  mut qrho_value : Double?
  mut qlambda_value : Double?
}

///|
pub fn QuantoForwardVanillaOption::new(
  moneyness : Double,
  reset_date : @time.Date,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: ForwardVanillaOption::new(moneyness, reset_date, payoff, exercise),
    qvega_value: None,
    qrho_value: None,
    qlambda_value: None,
  }
}

///|
pub fn QuantoForwardVanillaOption::qvega(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qvega_value {
    Some(value) => value
    None => @base.ql_fail("exchange rate vega calculation failed")
  }
}

///|
pub fn QuantoForwardVanillaOption::qrho(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qrho_value {
    Some(value) => value
    None => @base.ql_fail("foreign interest rate rho calculation failed")
  }
}

///|
pub fn QuantoForwardVanillaOption::qlambda(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qlambda_value {
    Some(value) => value
    None => @base.ql_fail("quanto correlation sensitivity calculation failed")
  }
}

///|
pub fn QuantoForwardVanillaOption::fetch_results(
  self : Self,
  results : QuantoOptionResults[@instruments.OneAssetOptionResults],
) -> Unit {
  ForwardVanillaOption::fetch_results(self.option, results.base_results)
  self.qrho_value = results.qrho
  self.qvega_value = results.qvega
  self.qlambda_value = results.qlambda
}

///|
pub fn QuantoForwardVanillaOption::setup_arguments(
  self : Self,
  arguments : ForwardOptionArguments[@valuation.OptionArguments],
) -> Unit {
  ForwardVanillaOption::setup_arguments(self.option, arguments)
}

///|
pub impl @observe.Observable for QuantoForwardVanillaOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for QuantoForwardVanillaOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for QuantoForwardVanillaOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for QuantoForwardVanillaOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
  self.qrho_value = Some(0.0)
  self.qvega_value = Some(0.0)
  self.qlambda_value = Some(0.0)
}

///|
pub impl @valuation.OptionInstrument for QuantoForwardVanillaOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub(open) trait QuantoForwardVanillaOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    ForwardOptionArguments[@valuation.OptionArguments],
    QuantoOptionResults[@instruments.OneAssetOptionResults],
  ]
}

///|
pub fn QuantoForwardVanillaOption::set_pricing_engine(
  self : Self,
  engine : &QuantoForwardVanillaOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    QuantoForwardVanillaOptionEngine::core(engine),
    fn(args) { ForwardVanillaOption::setup_arguments(self.option, args) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
