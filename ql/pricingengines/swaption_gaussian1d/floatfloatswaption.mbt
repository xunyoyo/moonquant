// Ported from QuantLib v1.44 ql/instruments/floatfloatswaption.hpp.
// Ported from QuantLib v1.44 ql/instruments/floatfloatswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2018 Peter Caspers

///|
/// Arguments for a float-float swaption engine.
pub(all) struct FloatFloatSwaptionArguments {
  mut swap_arguments : @swaps.FloatFloatSwapArguments
  mut swap : @swaps.FloatFloatSwap?
  mut exercise : &@valuation.Exercise?
  mut settlement_type : @rates_options.SettlementType
  mut settlement_method : @rates_options.SettlementMethod?
}

///|
pub fn FloatFloatSwaptionArguments::new() -> Self {
  {
    swap_arguments: @swaps.FloatFloatSwapArguments::new(),
    swap: None,
    exercise: None,
    settlement_type: @rates_options.Physical,
    settlement_method: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for FloatFloatSwaptionArguments with fn validate(
  self,
) raise {
  @valuation.PricingEngineArguments::validate(self.swap_arguments)
  @base.ql_require(self.swap is Some(_), "underlying cms swap not set")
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
/// An option on a float-float swap.
pub struct FloatFloatSwaption {
  instrument : @valuation.InstrumentBase
  swap : @swaps.FloatFloatSwap
  exercise_value : &@valuation.Exercise
  settlement_type_value : @rates_options.SettlementType
  settlement_method_value : @rates_options.SettlementMethod
}

///|
pub fn FloatFloatSwaption::new(
  swap : @swaps.FloatFloatSwap,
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
pub fn FloatFloatSwaption::isExpired(self : Self) -> Bool raise @base.QlError {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(
      @valuation.Exercise::last_date(self.exercise_value),
    ),
  )
}

///|
pub fn FloatFloatSwaption::exercise(self : Self) -> &@valuation.Exercise {
  self.exercise_value
}

///|
pub fn FloatFloatSwaption::settlementType(
  self : Self,
) -> @rates_options.SettlementType {
  self.settlement_type_value
}

///|
pub fn FloatFloatSwaption::settlementMethod(
  self : Self,
) -> @rates_options.SettlementMethod {
  self.settlement_method_value
}

///|
pub fn FloatFloatSwaption::type_(self : Self) -> @swapbase.SwapType {
  @swaps.FloatFloatSwap::type_(self.swap)
}

///|
pub fn FloatFloatSwaption::underlyingSwap(self : Self) -> @swaps.FloatFloatSwap {
  self.swap
}

///|
pub fn FloatFloatSwaption::setupArguments(
  self : Self,
  arguments : FloatFloatSwaptionArguments,
) -> Unit raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @swaps.FloatFloatSwap::setup_arguments(self.swap, arguments.swap_arguments)
  })
  arguments.swap = Some(self.swap)
  arguments.exercise = Some(self.exercise_value)
  arguments.settlement_type = self.settlement_type_value
  arguments.settlement_method = Some(self.settlement_method_value)
}

///|
/// The typed engine family corresponding to QuantLib's FloatFloatSwaption::engine.
pub(open) trait FloatFloatSwaptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    FloatFloatSwaptionArguments,
    @valuation.InstrumentResults,
  ]
}

///|
pub fn FloatFloatSwaption::set_pricing_engine(
  self : Self,
  engine : &FloatFloatSwaptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    FloatFloatSwaptionEngine::core(engine),
    fn(arguments) raise { self.setupArguments(arguments) },
    fn(_) {  },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub fn FloatFloatSwaption::calibrationBasket(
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
pub impl @observe.Observable for FloatFloatSwaption with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for FloatFloatSwaption with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for FloatFloatSwaption with fn is_expired(self) raise {
  self.isExpired()
}
