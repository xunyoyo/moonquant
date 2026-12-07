// Ported from QuantLib v1.44 ql/instruments/quantobarrieroption.hpp.
// Ported from QuantLib v1.44 ql/instruments/quantobarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct QuantoBarrierOption {
  option : BarrierOption
  mut qvega_value : Double?
  mut qrho_value : Double?
  mut qlambda_value : Double?
}

///|
pub fn QuantoBarrierOption::new(
  barrier_type : @instruments.Barrier,
  barrier : Double,
  rebate : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: BarrierOption::new(barrier_type, barrier, rebate, payoff, exercise),
    qvega_value: None,
    qrho_value: None,
    qlambda_value: None,
  }
}

///|
pub fn QuantoBarrierOption::qvega(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qvega_value {
    Some(value) => value
    None => @base.ql_fail("exchange rate vega calculation failed")
  }
}

///|
pub fn QuantoBarrierOption::qrho(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qrho_value {
    Some(value) => value
    None => @base.ql_fail("foreign interest rate rho calculation failed")
  }
}

///|
pub fn QuantoBarrierOption::qlambda(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.qlambda_value {
    Some(value) => value
    None => @base.ql_fail("quanto correlation sensitivity calculation failed")
  }
}

///|
pub fn QuantoBarrierOption::fetch_results(
  self : Self,
  results : QuantoOptionResults[@instruments.OneAssetOptionResults],
) -> Unit {
  @instruments.OneAssetOption::fetch_results(
    self.option.option,
    results.base_results,
  )
  self.qvega_value = results.qvega
  self.qrho_value = results.qrho
  self.qlambda_value = results.qlambda
}

///|
pub fn QuantoBarrierOption::setup_arguments(
  self : Self,
  arguments : BarrierOptionArguments,
) -> Unit {
  self.option.setup_arguments(arguments)
}

///|
pub impl @observe.Observable for QuantoBarrierOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for QuantoBarrierOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for QuantoBarrierOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for QuantoBarrierOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
  self.qvega_value = Some(0.0)
  self.qrho_value = Some(0.0)
  self.qlambda_value = Some(0.0)
}

///|
pub impl @valuation.OptionInstrument for QuantoBarrierOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub(open) trait QuantoBarrierOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    BarrierOptionArguments,
    QuantoOptionResults[@instruments.OneAssetOptionResults],
  ]
}

///|
pub fn QuantoBarrierOption::set_pricing_engine(
  self : Self,
  engine : &QuantoBarrierOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    QuantoBarrierOptionEngine::core(engine),
    fn(args) { self.option.setup_arguments(args) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
