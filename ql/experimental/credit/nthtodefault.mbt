// Ported from QuantLib v1.44 ql/experimental/credit/nthtodefault.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/nthtodefault.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Engine arguments for an NthToDefault contract.
pub(all) struct NthToDefaultArguments {
  mut basket : Basket?
  mut side : @base.Side?
  mut premium_leg : Array[&@core.CashFlow]
  mut ntd_order : Int32?
  mut settle_premium_accrual : Bool
  mut notional : Double?
  mut premium_rate : Double?
  mut upfront_rate : Double?
}

///|
pub fn NthToDefaultArguments::new() -> Self {
  {
    basket: None,
    side: None,
    premium_leg: [],
    ntd_order: None,
    settle_premium_accrual: false,
    notional: None,
    premium_rate: None,
    upfront_rate: None,
  }
}

///|
pub fn NthToDefaultArguments::validate(self : Self) -> Unit raise @base.QlError {
  @base.ql_require(
    self.basket is Some(basket) && basket.names().length() > 0,
    "no basket given",
  )
  @base.ql_require(self.side is Some(_), "side not set")
  @base.ql_require(
    self.premium_rate is Some(value) && !@base.is_null(value),
    "no premium rate given",
  )
  @base.ql_require(
    self.upfront_rate is Some(value) && !@base.is_null(value),
    "no upfront rate given",
  )
  @base.ql_require(
    self.notional is Some(value) && !@base.is_null(value),
    "no notional given",
  )
  @base.ql_require(
    self.ntd_order is Some(value) && !@base.is_null(value),
    "no NTD order given",
  )
}

///|
pub impl @valuation.PricingEngineArguments for NthToDefaultArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
/// Engine results for an NthToDefault contract.
pub(all) struct NthToDefaultResults {
  mut instrument_results : @valuation.InstrumentResults
  mut premium_value : Double?
  mut protection_value : Double?
  mut upfront_premium_value : Double?
  mut fair_premium : Double?
  mut error_estimate : Double?
}

///|
pub fn NthToDefaultResults::new() -> Self {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    premium_value: None,
    protection_value: None,
    upfront_premium_value: None,
    fair_premium: None,
    error_estimate: None,
  }
}

///|
pub fn NthToDefaultResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.instrument_results)
  self.premium_value = None
  self.protection_value = None
  self.upfront_premium_value = None
  self.fair_premium = None
  self.error_estimate = None
}

///|
pub impl @valuation.PricingEngineResults for NthToDefaultResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for NthToDefaultResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
pub(open) trait NthToDefaultEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    NthToDefaultArguments,
    NthToDefaultResults,
  ]
}

///|
/// N-th to default swap instrument.
pub struct NthToDefault {
  priv instrument : @valuation.InstrumentBase
  priv basket_ : Basket
  priv n_ : Int32
  priv side_ : @base.Side
  priv nominal_ : Double
  priv premium_schedule : @schedules.Schedule
  priv premium_rate : Double
  priv upfront_rate : Double
  priv day_counter_ : @time.DayCounter
  priv settle_premium_accrual : Bool
  priv premium_leg : Array[&@core.CashFlow]
  priv mut premium_value : Double?
  priv mut protection_value : Double?
  priv mut upfront_premium_value : Double?
  priv mut fair_premium : Double?
  priv mut error_estimate : Double?
}

///|
pub fn NthToDefault::new(
  basket : Basket,
  n : Int32,
  side : @base.Side,
  premium_schedule : @schedules.Schedule,
  upfront_rate : Double,
  premium_rate : Double,
  day_counter : @time.DayCounter,
  nominal : Double,
  settle_premium_accrual : Bool,
) -> Self raise @base.QlError {
  @base.ql_require(
    n <= basket.size(),
    "NTD order provided is larger than the basket size.",
  )
  @base.ql_require(
    basket.refDate() <= @schedules.Schedule::start_date(premium_schedule),
    "Basket did not exist before contract start.",
  )
  let premium_leg = @core.FixedRateLeg::new(premium_schedule)
    .with_notional(nominal)
    .with_coupon_rate(premium_rate, day_counter)
    .with_payment_adjustment(@time.Unadjusted)
    .build()
  let instrument = @valuation.InstrumentBase::new()
  instrument.node().register_with(@observe.Observable::node(basket))
  {
    instrument,
    basket_: basket,
    n_: n,
    side_: side,
    nominal_: nominal,
    premium_schedule,
    premium_rate,
    upfront_rate,
    day_counter_: day_counter,
    settle_premium_accrual,
    premium_leg,
    premium_value: None,
    protection_value: None,
    upfront_premium_value: None,
    fair_premium: None,
    error_estimate: None,
  }
}

///|
pub fn NthToDefault::isExpired(self : Self) -> Bool raise @base.QlError {
  @base.ql_require(self.premium_leg.length() > 0, "premium leg is empty")
  @observe.Event::has_occurred(self.premium_leg[self.premium_leg.length() - 1])
}

///|
pub fn NthToDefault::premium(self : Self) -> Double {
  self.premium_rate
}

///|
pub fn NthToDefault::nominal(self : Self) -> Double {
  self.nominal_
}

///|
pub fn NthToDefault::dayCounter(self : Self) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn NthToDefault::side(self : Self) -> @base.Side {
  self.side_
}

///|
pub fn NthToDefault::rank(self : Self) -> Int32 {
  self.n_
}

///|
pub fn NthToDefault::basketSize(self : Self) -> Int32 {
  self.basket_.size()
}

///|
pub fn NthToDefault::maturity(self : Self) -> @time.Date raise @base.QlError {
  @schedules.Schedule::end_date(self.premium_schedule)
}

///|
pub fn NthToDefault::basket(self : Self) -> Basket {
  self.basket_
}

///|
pub fn NthToDefault::fairPremium(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(
    self.fair_premium is Some(value) && !@base.is_null(value),
    "fair premium not available",
  )
  self.fair_premium.unwrap()
}

///|
pub fn NthToDefault::premiumLegNPV(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(
    self.premium_value is Some(value) && !@base.is_null(value),
    "premium leg not available",
  )
  @base.ql_require(
    self.upfront_premium_value is Some(value) && !@base.is_null(value),
    "upfront value not available",
  )
  self.premium_value.unwrap() + self.upfront_premium_value.unwrap()
}

///|
pub fn NthToDefault::protectionLegNPV(
  self : Self,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(
    self.protection_value is Some(value) && !@base.is_null(value),
    "protection leg not available",
  )
  self.protection_value.unwrap()
}

///|
pub fn NthToDefault::errorEstimate(self : Self) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
  @base.ql_require(
    self.error_estimate is Some(value) && !@base.is_null(value),
    "error estimate not available",
  )
  self.error_estimate.unwrap()
}

///|
pub fn NthToDefault::setupArguments(
  self : Self,
  arguments : NthToDefaultArguments,
) -> Unit {
  arguments.basket = Some(self.basket_)
  arguments.side = Some(self.side_)
  arguments.premium_leg = self.premium_leg.copy()
  arguments.ntd_order = Some(self.n_)
  arguments.settle_premium_accrual = self.settle_premium_accrual
  arguments.notional = Some(self.nominal_)
  arguments.premium_rate = Some(self.premium_rate)
  arguments.upfront_rate = Some(self.upfront_rate)
}

///|
pub fn NthToDefault::fetchResults(
  self : Self,
  results : NthToDefaultResults,
) -> Unit {
  self.instrument.set_results(results.instrument_results)
  self.premium_value = results.premium_value
  self.protection_value = results.protection_value
  self.upfront_premium_value = results.upfront_premium_value
  self.fair_premium = results.fair_premium
  self.error_estimate = results.error_estimate
}

///|
pub fn NthToDefault::set_pricing_engine(
  self : Self,
  engine : &NthToDefaultEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    NthToDefaultEngine::core(engine),
    arguments => self.setupArguments(arguments),
    results => self.fetchResults(results),
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for NthToDefault with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for NthToDefault with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for NthToDefault with fn is_expired(self) raise {
  self.isExpired()
}

///|
pub impl @valuation.Instrument for NthToDefault with fn setup_expired(self) {
  self.instrument.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
  self.premium_value = Some(0.0)
  self.protection_value = Some(0.0)
  self.upfront_premium_value = Some(0.0)
  self.fair_premium = Some(0.0)
  self.error_estimate = Some(0.0)
}
