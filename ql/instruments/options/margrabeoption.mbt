// Ported from QuantLib v1.44 ql/instruments/margrabeoption.hpp.
// Ported from QuantLib v1.44 ql/instruments/margrabeoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct MargrabeOption {
  option : @instruments.MultiAssetOption
  quantity1 : Int32
  quantity2 : Int32
  mut delta1_value : Double?
  mut delta2_value : Double?
  mut gamma1_value : Double?
  mut gamma2_value : Double?
}

///|
pub fn MargrabeOption::new(
  quantity1 : Int32,
  quantity2 : Int32,
  exercise : &@valuation.Exercise,
) -> Self raise @base.QlError {
  let payoff = @instruments.NullPayoff::new()
  {
    option: @instruments.MultiAssetOption::new(payoff, exercise),
    quantity1,
    quantity2,
    delta1_value: None,
    delta2_value: None,
    gamma1_value: None,
    gamma2_value: None,
  }
}

///|
pub(all) struct MargrabeOptionArguments {
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut quantity1 : Int32?
  mut quantity2 : Int32?
}

///|
pub fn MargrabeOptionArguments::new() -> Self {
  { payoff: None, exercise: None, quantity1: None, quantity2: None, }
}

///|
pub impl @valuation.PricingEngineArguments for MargrabeOptionArguments with fn validate(
  self,
) raise {
  @base.ql_require(self.payoff is Some(_), "no payoff given")
  @base.ql_require(self.exercise is Some(_), "no exercise given")
  let quantity1 = self.quantity1.unwrap_or(@base.null())
  let quantity2 = self.quantity2.unwrap_or(@base.null())
  @base.ql_require(
    !@base.is_null(quantity1),
    "unspecified quantity for asset 1",
  )
  @base.ql_require(
    !@base.is_null(quantity2),
    "unspecified quantity for asset 2",
  )
  @base.ql_require(quantity1 > 0, "quantity of asset 1 must be positive")
  @base.ql_require(quantity2 > 0, "quantity of asset 2 must be positive")
}

///|
pub(all) struct MargrabeOptionResults {
  base_results : @instruments.MultiAssetOptionResults
  mut delta1 : Double?
  mut delta2 : Double?
  mut gamma1 : Double?
  mut gamma2 : Double?
}

///|
pub fn MargrabeOptionResults::new() -> Self {
  {
    base_results: @instruments.MultiAssetOptionResults::new(),
    delta1: None,
    delta2: None,
    gamma1: None,
    gamma2: None,
  }
}

///|
pub fn MargrabeOptionResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.base_results)
  self.delta1 = None
  self.delta2 = None
  self.gamma1 = None
  self.gamma2 = None
}

///|
pub impl @valuation.InstrumentEngineResults for MargrabeOptionResults with fn instrument_results(
  self,
) {
  @valuation.InstrumentEngineResults::instrument_results(self.base_results)
}

///|
pub impl @valuation.PricingEngineResults for MargrabeOptionResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub fn MargrabeOption::setup_arguments(
  self : Self,
  arguments : MargrabeOptionArguments,
) -> Unit {
  arguments.payoff = Some(@valuation.OptionInstrument::payoff(self.option))
  arguments.exercise = Some(@valuation.OptionInstrument::exercise(self.option))
  arguments.quantity1 = Some(self.quantity1)
  arguments.quantity2 = Some(self.quantity2)
}

///|
pub fn MargrabeOption::delta1(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.delta1_value {
    Some(value) => value
    None => @base.ql_fail("delta1 not provided")
  }
}

///|
pub fn MargrabeOption::delta2(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.delta2_value {
    Some(value) => value
    None => @base.ql_fail("delta2 not provided")
  }
}

///|
pub fn MargrabeOption::gamma1(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.gamma1_value {
    Some(value) => value
    None => @base.ql_fail("gamma1 not provided")
  }
}

///|
pub fn MargrabeOption::gamma2(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  match self.gamma2_value {
    Some(value) => value
    None => @base.ql_fail("gamma2 not provided")
  }
}

///|
pub fn MargrabeOption::fetch_results(
  self : Self,
  results : MargrabeOptionResults,
) -> Unit {
  @instruments.MultiAssetOption::fetch_results(
    self.option,
    results.base_results,
  )
  self.delta1_value = results.delta1
  self.delta2_value = results.delta2
  self.gamma1_value = results.gamma1
  self.gamma2_value = results.gamma2
}

///|
/// The binding checks argument and result types at compile time (K0035).
pub(open) trait MargrabeOptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    MargrabeOptionArguments,
    MargrabeOptionResults,
  ]
}

///|
pub fn MargrabeOption::set_pricing_engine(
  self : Self,
  engine : &MargrabeOptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    MargrabeOptionEngine::core(engine),
    fn(arguments) { self.setup_arguments(arguments) },
    fn(results) { self.fetch_results(results) },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for MargrabeOption with fn node(self) {
  @observe.Observable::node(self.option)
}

///|
pub impl @valuation.Instrument for MargrabeOption with fn base(self) {
  @valuation.Instrument::base(self.option)
}

///|
pub impl @valuation.Instrument for MargrabeOption with fn is_expired(self) raise {
  @valuation.Instrument::is_expired(self.option)
}

///|
pub impl @valuation.Instrument for MargrabeOption with fn setup_expired(self) raise {
  @valuation.Instrument::setup_expired(self.option)
}

///|
pub impl @valuation.OptionInstrument for MargrabeOption with fn option_base(
  self,
) {
  @valuation.OptionInstrument::option_base(self.option)
}
