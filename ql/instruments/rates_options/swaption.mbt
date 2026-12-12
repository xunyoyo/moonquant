// Ported from QuantLib v1.44 ql/instruments/swaption.hpp.
// Ported from QuantLib v1.44 ql/instruments/swaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2014 Ferdinando Ametrano
// Copyright (C) 2016, 2018 Peter Caspers

///|
/// The delivery form for a swaption settlement.
#derive(Eq)
pub(all) enum SettlementType {
  Physical
  Cash
}

///|
/// The method used to settle a swaption.
#derive(Eq)
pub(all) enum SettlementMethod {
  PhysicalOTC
  PhysicalCleared
  CollateralizedCashPrice
  ParYieldCurve
}

///|
/// Settlement consistency checks shared by swaption arguments and callers.
pub struct Settlement {}

///|
pub fn Settlement::checkTypeAndMethodConsistency(
  settlement_type : SettlementType,
  settlement_method : SettlementMethod,
) -> Unit raise @base.QlError {
  match settlement_type {
    Physical =>
      @base.ql_require(
        settlement_method == PhysicalOTC || settlement_method == PhysicalCleared,
        "invalid settlement method for physical settlement",
      )
    Cash =>
      @base.ql_require(
        settlement_method == CollateralizedCashPrice ||
        settlement_method == ParYieldCurve,
        "invalid settlement method for cash settlement",
      )
  }
}

///|
pub impl Show for SettlementType with fn to_string(self) {
  match self {
    Physical => "Delivery"
    Cash => "Cash"
  }
}

///|
pub impl Show for SettlementMethod with fn to_string(self) {
  match self {
    PhysicalOTC => "PhysicalOTC"
    PhysicalCleared => "PhysicalCleared"
    CollateralizedCashPrice => "CollateralizedCashPrice"
    ParYieldCurve => "ParYieldCurve"
  }
}

///|
/// Price convention for swaption values.
#derive(Eq)
pub(all) enum PriceType {
  Spot
  Forward
}

///|
/// Swaption pricing arguments, including the inherited fixed versus floating
/// swap and option argument data.
pub(all) struct SwaptionArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut swap_type : @swapbase.SwapType
  mut nominal : Double
  mut fixed_nominals : Array[Double]
  mut fixed_reset_dates : Array[@time.Date]
  mut fixed_pay_dates : Array[@time.Date]
  mut floating_nominals : Array[Double]
  mut floating_accrual_times : Array[Double]
  mut floating_reset_dates : Array[@time.Date]
  mut floating_fixing_dates : Array[@time.Date]
  mut floating_pay_dates : Array[@time.Date]
  mut fixed_coupons : Array[Double]
  mut floating_spreads : Array[Double]
  mut floating_coupons : Array[Double]
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut swap : &@swapbase.FixedVsFloatingSwap?
  mut settlement_type : SettlementType
  mut settlement_method : SettlementMethod?
}

///|
pub fn SwaptionArguments::new() -> Self {
  {
    legs: [],
    payer: [],
    swap_type: @swapbase.Receiver,
    nominal: @base.null(),
    fixed_nominals: [],
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    floating_nominals: [],
    floating_accrual_times: [],
    floating_reset_dates: [],
    floating_fixing_dates: [],
    floating_pay_dates: [],
    fixed_coupons: [],
    floating_spreads: [],
    floating_coupons: [],
    payoff: None,
    exercise: None,
    swap: None,
    settlement_type: Physical,
    settlement_method: None,
  }
}

///|
pub impl @valuation.PricingEngineArguments for SwaptionArguments with fn validate(
  self,
) raise {
  let base_arguments : @swapbase.FixedVsFloatingSwapArguments = {
    legs: self.legs,
    payer: self.payer,
    swap_type: self.swap_type,
    nominal: self.nominal,
    fixed_nominals: self.fixed_nominals,
    fixed_reset_dates: self.fixed_reset_dates,
    fixed_pay_dates: self.fixed_pay_dates,
    floating_nominals: self.floating_nominals,
    floating_accrual_times: self.floating_accrual_times,
    floating_reset_dates: self.floating_reset_dates,
    floating_fixing_dates: self.floating_fixing_dates,
    floating_pay_dates: self.floating_pay_dates,
    fixed_coupons: self.fixed_coupons,
    floating_spreads: self.floating_spreads,
    floating_coupons: self.floating_coupons,
  }
  @base.ql_wrap(fn() raise {
    @valuation.PricingEngineArguments::validate(base_arguments)
  })
  @base.ql_require(self.swap is Some(_), "swap not set")
  @base.ql_require(self.exercise is Some(_), "exercise not set")
  let settlement_method = match self.settlement_method {
    Some(settlement) => settlement
    None => @base.ql_fail("settlement method not set")
  }
  Settlement::checkTypeAndMethodConsistency(
    self.settlement_type,
    settlement_method,
  )
}

///|
/// Swaption results use the standard instrument result set.
pub type SwaptionResults = @valuation.InstrumentResults

///|
/// An option on a fixed versus floating swap.
pub struct Swaption {
  instrument : @valuation.InstrumentBase
  swap : &@swapbase.FixedVsFloatingSwap
  exercise_value : &@valuation.Exercise
  settlement_type_value : SettlementType
  settlement_method_value : SettlementMethod
}

///|
pub fn Swaption::new(
  swap : &@swapbase.FixedVsFloatingSwap,
  exercise : &@valuation.Exercise,
  delivery~ : SettlementType = Physical,
  settlement_method~ : SettlementMethod = PhysicalOTC,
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
pub fn Swaption::deepUpdate(self : Self) -> Unit {
  @swapbase.Swap::deep_update_swap(self.swap)
  @valuation.Instrument::update(self)
}

///|
pub fn Swaption::isExpired(self : Self) -> Bool raise @base.QlError {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(
      @valuation.Exercise::last_date(self.exercise_value),
    ),
  )
}

///|
pub fn Swaption::settlementType(self : Self) -> SettlementType {
  self.settlement_type_value
}

///|
pub fn Swaption::settlementMethod(self : Self) -> SettlementMethod {
  self.settlement_method_value
}

///|
pub fn Swaption::exercise(self : Self) -> &@valuation.Exercise {
  self.exercise_value
}

///|
pub fn Swaption::type_(self : Self) -> @swapbase.SwapType {
  @swapbase.FixedVsFloatingSwap::type_(self.swap)
}

///|
pub fn Swaption::underlying(self : Self) -> &@swapbase.FixedVsFloatingSwap {
  self.swap
}

///|
pub fn Swaption::setupArguments(
  self : Self,
  arguments : SwaptionArguments,
) -> Unit raise @base.QlError {
  let fixed_arguments = @swapbase.FixedVsFloatingSwapArguments::new()
  @base.ql_wrap(fn() raise {
    @swapbase.FixedVsFloatingSwap::setup_fixed_vs_floating_arguments(
      self.swap,
      fixed_arguments,
    )
  })
  arguments.legs = fixed_arguments.legs
  arguments.payer = fixed_arguments.payer
  arguments.swap_type = fixed_arguments.swap_type
  arguments.nominal = fixed_arguments.nominal
  arguments.fixed_nominals = fixed_arguments.fixed_nominals
  arguments.fixed_reset_dates = fixed_arguments.fixed_reset_dates
  arguments.fixed_pay_dates = fixed_arguments.fixed_pay_dates
  arguments.floating_nominals = fixed_arguments.floating_nominals
  arguments.floating_accrual_times = fixed_arguments.floating_accrual_times
  arguments.floating_reset_dates = fixed_arguments.floating_reset_dates
  arguments.floating_fixing_dates = fixed_arguments.floating_fixing_dates
  arguments.floating_pay_dates = fixed_arguments.floating_pay_dates
  arguments.fixed_coupons = fixed_arguments.fixed_coupons
  arguments.floating_spreads = fixed_arguments.floating_spreads
  arguments.floating_coupons = fixed_arguments.floating_coupons
  arguments.swap = Some(self.swap)
  arguments.settlement_type = self.settlement_type_value
  arguments.settlement_method = Some(self.settlement_method_value)
  arguments.exercise = Some(self.exercise_value)
}

///|
pub impl @observe.Observable for Swaption with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for Swaption with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for Swaption with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for Swaption with fn deep_update(self) {
  self.deepUpdate()
}

///|
/// The typed engine family corresponding to C++ Swaption::engine.
pub(open) trait SwaptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    SwaptionArguments,
    @valuation.InstrumentResults,
  ]
}

///|
let swaption_engine_slot : Ref[&SwaptionEngine?] = Ref(None)

///|
/// Publishes a swaption engine for cross-package dynamic conversion.
pub fn publish_swaption_engine(engine : &SwaptionEngine) -> Unit {
  swaption_engine_slot.val = Some(engine)
}

///|
/// Converts an erased pricing engine to the swaption engine family.
pub fn as_swaption_engine(
  engine : &@valuation.AbstractPricingEngine,
) -> &SwaptionEngine? {
  swaption_engine_slot.val = None
  @valuation.AbstractPricingEngine::publish_self(engine)
  let result = swaption_engine_slot.val
  swaption_engine_slot.val = None
  result
}

///|
/// Binds a swaption engine using SwaptionArguments and standard instrument
/// results.
pub fn Swaption::set_pricing_engine(
  self : Self,
  engine : &SwaptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    SwaptionEngine::core(engine),
    fn(arguments) raise { self.setupArguments(arguments) },
    fn(_results) {  },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
