// Ported from QuantLib v1.44 ql/instruments/holderextensibleoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/holderextensibleoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct HolderExtensibleOption {
  option : @instruments.OneAssetOption
  premium : Double
  second_expiry_date : @time.Date
  second_strike : Double
}

///|
pub struct HolderExtensibleOptionArguments {
  mut payoff : &@instruments.StrikedTypePayoff?
  mut exercise : &@valuation.Exercise?
  mut premium : Double?
  mut second_expiry_date : @time.Date?
  mut second_strike : Double?
}

///|
pub fn HolderExtensibleOptionArguments::new() -> Self {
  {
    payoff: None,
    exercise: None,
    premium: None,
    second_expiry_date: None,
    second_strike: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for HolderExtensibleOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  let exercise = match self.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    self.premium.unwrap_or(0.0) > 0.0,
    "negative premium not allowed",
  )
  let expiry = match self.second_expiry_date {
    Some(date) => date
    None => @base.ql_fail("no extending date given")
  }
  @base.ql_require(
    expiry >= @valuation.Exercise::last_date(exercise),
    "extended date is earlier than or equal to first maturity date",
  )
}

///|
pub fn HolderExtensibleOption::new(
  option_type : @valuation.OptionType,
  premium : Double,
  second_expiry_date : @time.Date,
  second_strike : Double,
  payoff : &@instruments.StrikedTypePayoff,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  {
    option: @instruments.OneAssetOption::new(payoff, exercise),
    premium,
    second_expiry_date,
    second_strike,
  }
}

///|
pub fn HolderExtensibleOption::setup_arguments(
  self : Self,
  args : HolderExtensibleOptionArguments,
) -> Unit {
  args.payoff = @instruments.as_striked_type_payoff(
    @valuation.OptionInstrument::payoff(self.option),
  )
  args.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  args.premium = Some(self.premium)
  args.second_expiry_date = Some(self.second_expiry_date)
  args.second_strike = Some(self.second_strike)
}

///|
pub impl @observe.Observable for HolderExtensibleOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for HolderExtensibleOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for HolderExtensibleOption with fn is_expired(
  self,
) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for HolderExtensibleOption with fn setup_expired(
  self,
) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for HolderExtensibleOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}

///|
pub(open) trait HolderExtensibleOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    HolderExtensibleOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn HolderExtensibleOption::set_pricing_engine(
  self : Self,
  engine : &HolderExtensibleOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    HolderExtensibleOptionEngine::core(engine),
    fn(args) { self.setup_arguments(args) },
    fn(results) {
      @instruments.OneAssetOption::fetch_results(self.option, results)
    },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
