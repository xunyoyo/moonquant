// Ported from QuantLib v1.44 ql/instruments/nonstandardswaption.hpp.
// Ported from QuantLib v1.44 ql/instruments/nonstandardswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2018 Peter Caspers

///|
/// Arguments for a nonstandard swaption engine.
pub(all) struct NonstandardSwaptionArguments {
  mut swap_arguments : @swaps.NonstandardSwapArguments
  mut swap : @swaps.NonstandardSwap?
  mut exercise : &@valuation.Exercise?
  mut settlement_type : @rates_options.SettlementType
  mut settlement_method : @rates_options.SettlementMethod?
}

///|
pub fn NonstandardSwaptionArguments::new() -> Self {
  {
    swap_arguments: @swaps.NonstandardSwapArguments::new(),
    swap: None,
    exercise: None,
    settlement_type: @rates_options.Physical,
    settlement_method: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for NonstandardSwaptionArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.swap_arguments)
  @base.ql_require(self.swap is Some(_), "underlying non standard swap not set")
  @base.ql_require(self.exercise is Some(_), "exercise not set")
  let method = match self.settlement_method {
    Some(method) => method
    None => @base.ql_fail("settlement method not set")
  }
  @rates_options.Settlement::checkTypeAndMethodConsistency(
    self.settlement_type,
    method,
  )
}

///|
/// An option on a nonstandard swap.
pub struct NonstandardSwaption {
  instrument : @valuation.InstrumentBase
  swap : @swaps.NonstandardSwap
  exercise_value : &@valuation.Exercise
  settlement_type_value : @rates_options.SettlementType
  settlement_method_value : @rates_options.SettlementMethod
}

///|
pub fn NonstandardSwaption::new(
  swap : @swaps.NonstandardSwap,
  exercise : &@valuation.Exercise,
  delivery~ : @rates_options.SettlementType = @rates_options.Physical,
  settlement_method~ : @rates_options.SettlementMethod = @rates_options.PhysicalOTC,
) -> Self raise @base.QlError {
  let instrument = @valuation.InstrumentBase::new()
  @observe.Node::register_with(
    instrument.node(),
    @observe.Observable::node(swap),
  )
  @valuation.Instrument::always_forward_notifications(swap)
  {
    instrument,
    swap,
    exercise_value: exercise,
    settlement_type_value: delivery,
    settlement_method_value: settlement_method,
  }
}

///|
/// Copies a standard swaption's underlying swap into nonstandard form.
pub fn NonstandardSwaption::from_swaption(
  source : @rates_options.Swaption,
) -> Self raise {
  NonstandardSwaption::new(
    @swaps.NonstandardSwap::from_vanilla(
      @rates_options.Swaption::underlying(source),
    ),
    @rates_options.Swaption::exercise(source),
    delivery=@rates_options.Swaption::settlementType(source),
    settlement_method=@rates_options.Swaption::settlementMethod(source),
  )
}

///|
pub fn NonstandardSwaption::isExpired(self : Self) -> Bool raise @base.QlError {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(
      @valuation.Exercise::last_date(self.exercise_value),
    ),
  )
}

///|
pub fn NonstandardSwaption::exercise(self : Self) -> &@valuation.Exercise {
  self.exercise_value
}

///|
pub fn NonstandardSwaption::settlementType(
  self : Self,
) -> @rates_options.SettlementType {
  self.settlement_type_value
}

///|
pub fn NonstandardSwaption::settlementMethod(
  self : Self,
) -> @rates_options.SettlementMethod {
  self.settlement_method_value
}

///|
pub fn NonstandardSwaption::type_(self : Self) -> @swapbase.SwapType {
  @swaps.NonstandardSwap::type_(self.swap)
}

///|
pub fn NonstandardSwaption::underlyingSwap(
  self : Self,
) -> @swaps.NonstandardSwap {
  self.swap
}

///|
pub fn NonstandardSwaption::setupArguments(
  self : Self,
  arguments : NonstandardSwaptionArguments,
) -> Unit raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @swaps.NonstandardSwap::setup_arguments(self.swap, arguments.swap_arguments)
  })
  arguments.swap = Some(self.swap)
  arguments.exercise = Some(self.exercise_value)
  arguments.settlement_type = self.settlement_type_value
  arguments.settlement_method = Some(self.settlement_method_value)
}

///|
/// The typed engine family corresponding to QuantLib's NonstandardSwaption::engine.
pub(open) trait NonstandardSwaptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    NonstandardSwaptionArguments,
    @valuation.InstrumentResults,
  ]
}

///|
pub fn NonstandardSwaption::set_pricing_engine(
  self : Self,
  engine : &NonstandardSwaptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    NonstandardSwaptionEngine::core(engine),
    fn(arguments) raise { self.setupArguments(arguments) },
    fn(_) {  },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub fn NonstandardSwaption::calibrationBasket(
  self : Self,
  standard_swap_base : &@coupons_swaps.SwapIndex,
  swaption_volatility : &@swaption.SwaptionVolatilityStructure,
  basket_type~ : CalibrationBasketType = MaturityStrikeByDeltaGamma,
) -> Array[&@models.BlackCalibrationHelper] raise {
  let engine = bound_basket_generating_engine(self)
  self.instrument.setup_engine_arguments()
  engine.calibration_basket(
    self.exercise_value,
    standard_swap_base,
    swaption_volatility,
    basket_type~,
  )
}

///|
pub impl @observe.Observable for NonstandardSwaption with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for NonstandardSwaption with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for NonstandardSwaption with fn is_expired(self) raise {
  self.isExpired()
}
