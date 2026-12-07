// Ported from QuantLib v1.44 ql/instruments/vanillaoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/vanillaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct VanillaOption {
  option : @instruments.OneAssetOption
}

///|
pub fn VanillaOption::new(
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> VanillaOption raise @base.QlError {
  { option: @instruments.OneAssetOption::new(payoff, exercise), }
}

///|
pub impl @observe.Observable for VanillaOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for VanillaOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for VanillaOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for VanillaOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for VanillaOption with fn option_base(self) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub fn VanillaOption::set_pricing_engine(
  self : VanillaOption,
  engine : &@instruments.OneAssetOptionEngine,
) -> Unit raise @base.QlError {
  @instruments.OneAssetOption::set_pricing_engine(self.option, engine)
}
