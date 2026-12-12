// Ported from QuantLib v1.44 ql/experimental/swaptions/irregularswaption.hpp.
// Ported from QuantLib v1.44 ql/experimental/swaptions/irregularswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2007 StatPro Italia srl
// Copyright (C) 2010 Andre Miemiec

///|
/// Namespace for irregular-swaption settlement information.
pub struct IrregularSettlement {}

///|
/// Settlement form for an irregular swaption.
#alias(Type)
#derive(Eq)
pub(all) enum IrregularSettlementType {
  Physical
  Cash
}

///|
pub impl Show for IrregularSettlementType with fn to_string(self) {
  match self {
    Physical => "Delivery"
    Cash => "Cash"
  }
}

///|
/// Arguments for an irregular swaption pricing engine.
pub(all) struct IrregularSwaptionArguments {
  mut legs : Array[@core.Leg]
  mut payer : Array[Double]
  mut type_ : @swapbase.SwapType
  mut fixed_reset_dates : Array[@time.Date]
  mut fixed_pay_dates : Array[@time.Date]
  mut fixed_coupons : Array[Double]
  mut fixed_nominals : Array[Double]
  mut floating_reset_dates : Array[@time.Date]
  mut floating_fixing_dates : Array[@time.Date]
  mut floating_pay_dates : Array[@time.Date]
  mut floating_accrual_times : Array[Double]
  mut floating_nominals : Array[Double]
  mut floating_spreads : Array[Double]
  mut floating_coupons : Array[Double]
  mut payoff : &@valuation.Payoff?
  mut exercise : &@valuation.Exercise?
  mut swap : IrregularSwap?
  mut settlement_type : IrregularSettlementType
}

///|
pub fn IrregularSwaptionArguments::new() -> Self {
  {
    legs: [],
    payer: [],
    type_: @swapbase.Receiver,
    fixed_reset_dates: [],
    fixed_pay_dates: [],
    fixed_coupons: [],
    fixed_nominals: [],
    floating_reset_dates: [],
    floating_fixing_dates: [],
    floating_pay_dates: [],
    floating_accrual_times: [],
    floating_nominals: [],
    floating_spreads: [],
    floating_coupons: [],
    payoff: None,
    exercise: None,
    swap: None,
    settlement_type: Physical,
  }
}

///|
pub fn IrregularSwaptionArguments::validate(
  self : Self,
) -> Unit raise @base.QlError {
  let swap_arguments : IrregularSwapArguments = {
    legs: self.legs,
    payer: self.payer,
    type_: self.type_,
    fixed_reset_dates: self.fixed_reset_dates,
    fixed_pay_dates: self.fixed_pay_dates,
    fixed_coupons: self.fixed_coupons,
    fixed_nominals: self.fixed_nominals,
    floating_reset_dates: self.floating_reset_dates,
    floating_fixing_dates: self.floating_fixing_dates,
    floating_pay_dates: self.floating_pay_dates,
    floating_accrual_times: self.floating_accrual_times,
    floating_nominals: self.floating_nominals,
    floating_spreads: self.floating_spreads,
    floating_coupons: self.floating_coupons,
  }
  @base.ql_wrap(fn() raise {
    @valuation.PricingEngineArguments::validate(swap_arguments)
  })
  @base.ql_require(self.swap is Some(_), "Irregular swap not set")
  @base.ql_require(self.exercise is Some(_), "exercise not set")
}

///|
pub impl @valuation.PricingEngineArguments for IrregularSwaptionArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
pub using @valuation {type InstrumentResults as IrregularSwaptionResults}

///|
/// The typed engine family corresponding to C++ IrregularSwaption::engine.
pub(open) trait IrregularSwaptionEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    IrregularSwaptionArguments,
    IrregularSwaptionResults,
  ]
}

///|
/// An option on an irregular fixed-versus-floating swap.
pub struct IrregularSwaption {
  instrument : @valuation.InstrumentBase
  swap : IrregularSwap
  exercise_value : &@valuation.Exercise
  settlement_type_value : IrregularSettlementType
}

///|
pub fn IrregularSwaption::new(
  swap : IrregularSwap,
  exercise : &@valuation.Exercise,
  delivery~ : IrregularSettlementType = Physical,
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
  }
}

///|
pub fn IrregularSwaption::isExpired(self : Self) -> Bool raise @base.QlError {
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(
      @valuation.Exercise::last_date(self.exercise_value),
    ),
  )
}

///|
pub fn IrregularSwaption::settlementType(
  self : Self,
) -> IrregularSettlementType {
  self.settlement_type_value
}

///|
pub fn IrregularSwaption::type_(self : Self) -> @swapbase.SwapType {
  self.swap.type_()
}

///|
pub fn IrregularSwaption::underlyingSwap(self : Self) -> IrregularSwap {
  self.swap
}

///|
pub fn IrregularSwaption::exercise(self : Self) -> &@valuation.Exercise {
  self.exercise_value
}

///|
pub fn IrregularSwaption::payoff(_self : Self) -> &@valuation.Payoff? {
  None
}

///|
/// In QuantLib v1.44, IrregularImpliedVolHelper passes the Black engine's
/// regular Swaption::arguments to IrregularSwaption::setupArguments. The cast
/// to IrregularSwaption::arguments fails before NewtonSafe can run (K0078).
pub fn IrregularSwaption::impliedVolatility(
  self : Self,
  _price : Double,
  _discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  _guess : Double,
  accuracy~ : Double = 1.0e-4,
  max_evaluations~ : UInt32 = 100,
  min_vol~ : Double = 1.0e-7,
  max_vol~ : Double = 4.0,
) -> Double raise @base.QlError {
  let _ = (accuracy, max_evaluations, min_vol, max_vol)
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(!self.isExpired(), "instrument expired")
  @base.ql_fail("wrong argument type")
}

///|
pub fn IrregularSwaption::setupArguments(
  self : Self,
  arguments : IrregularSwaptionArguments,
) -> Unit raise @base.QlError {
  let swap_arguments = IrregularSwapArguments::new()
  @base.ql_wrap(fn() raise { self.swap.setup_arguments(swap_arguments) })
  arguments.legs = swap_arguments.legs
  arguments.payer = swap_arguments.payer
  arguments.type_ = swap_arguments.type_
  arguments.fixed_reset_dates = swap_arguments.fixed_reset_dates
  arguments.fixed_pay_dates = swap_arguments.fixed_pay_dates
  arguments.fixed_coupons = swap_arguments.fixed_coupons
  arguments.fixed_nominals = swap_arguments.fixed_nominals
  arguments.floating_reset_dates = swap_arguments.floating_reset_dates
  arguments.floating_fixing_dates = swap_arguments.floating_fixing_dates
  arguments.floating_pay_dates = swap_arguments.floating_pay_dates
  arguments.floating_accrual_times = swap_arguments.floating_accrual_times
  arguments.floating_nominals = swap_arguments.floating_nominals
  arguments.floating_spreads = swap_arguments.floating_spreads
  arguments.floating_coupons = swap_arguments.floating_coupons
  arguments.swap = Some(self.swap)
  arguments.settlement_type = self.settlement_type_value
  arguments.exercise = Some(self.exercise_value)
}

///|
pub impl @observe.Observable for IrregularSwaption with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for IrregularSwaption with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for IrregularSwaption with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub fn IrregularSwaption::set_pricing_engine(
  self : Self,
  engine : &IrregularSwaptionEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    IrregularSwaptionEngine::core(engine),
    fn(arguments) raise { self.setupArguments(arguments) },
    fn(_results) {  },
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}
