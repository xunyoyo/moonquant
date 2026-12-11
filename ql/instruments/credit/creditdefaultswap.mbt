// Ported from QuantLib v1.44 ql/instruments/creditdefaultswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/creditdefaultswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 Jose Aparicio
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum PricingModel {
  Midpoint
  ISDA
}

///|
/// Arguments supplied to a CDS pricing engine.
pub(all) struct CreditDefaultSwapArguments {
  mut side : @base.Side?
  mut notional : Double?
  mut upfront : Double?
  mut spread : Double?
  mut leg : Array[&@core.CashFlow]
  mut upfront_payment : @core.SimpleCashFlow?
  mut accrual_rebate : @core.SimpleCashFlow?
  mut settles_accrual : Bool
  mut pays_at_default_time : Bool
  mut claim : &Claim?
  mut protection_start : @time.Date
  mut maturity : @time.Date
}

///|
pub fn CreditDefaultSwapArguments::new() -> Self {
  {
    side: None,
    notional: None,
    upfront: None,
    spread: None,
    leg: [],
    upfront_payment: None,
    accrual_rebate: None,
    settles_accrual: true,
    pays_at_default_time: true,
    claim: None,
    protection_start: Default::default(),
    maturity: Default::default(),
  }
}

///|
pub fn CreditDefaultSwapArguments::validate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(self.side is Some(_), "side not set")
  @base.ql_require(
    self.notional is Some(value) && value != 0.0,
    "null notional set",
  )
  @base.ql_require(self.spread is Some(_), "spread not set")
  @base.ql_require(!self.leg.is_empty(), "coupons not set")
  @base.ql_require(self.upfront_payment is Some(_), "upfront payment not set")
  @base.ql_require(self.claim is Some(_), "claim not set")
  @base.ql_require(
    self.protection_start != Default::default(),
    "protection start date not set",
  )
  @base.ql_require(self.maturity != Default::default(), "maturity date not set")
}

///|
pub impl @valuation.PricingEngineArguments for CreditDefaultSwapArguments with fn validate(
  self,
) raise {
  self.validate()
}

///|
/// Results supplied by a CDS pricing engine.
pub(all) struct CreditDefaultSwapResults {
  mut instrument_results : @valuation.InstrumentResults
  mut fair_spread : Double?
  mut fair_upfront : Double?
  mut coupon_leg_bps : Double?
  mut coupon_leg_npv : Double?
  mut default_leg_npv : Double?
  mut upfront_bps : Double?
  mut upfront_npv : Double?
  mut accrual_rebate_npv : Double?
}

///|
pub fn CreditDefaultSwapResults::new() -> Self {
  {
    instrument_results: @valuation.InstrumentResults::new(),
    fair_spread: None,
    fair_upfront: None,
    coupon_leg_bps: None,
    coupon_leg_npv: None,
    default_leg_npv: None,
    upfront_bps: None,
    upfront_npv: None,
    accrual_rebate_npv: None,
  }
}

///|
pub fn CreditDefaultSwapResults::reset(self : Self) -> Unit {
  @valuation.PricingEngineResults::reset(self.instrument_results)
  self.fair_spread = None
  self.fair_upfront = None
  self.coupon_leg_bps = None
  self.coupon_leg_npv = None
  self.default_leg_npv = None
  self.upfront_bps = None
  self.upfront_npv = None
  self.accrual_rebate_npv = None
}

///|
pub impl @valuation.PricingEngineResults for CreditDefaultSwapResults with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl @valuation.InstrumentEngineResults for CreditDefaultSwapResults with fn instrument_results(
  self,
) {
  self.instrument_results
}

///|
/// Engine family implemented by the CDS pricing engines.
pub(open) trait CreditDefaultSwapEngine: @valuation.AbstractPricingEngine {
  fn core(Self) -> @valuation.GenericEngine[
    CreditDefaultSwapArguments,
    CreditDefaultSwapResults,
  ]
}

///|
/// Credit default swap instrument state.
pub struct CreditDefaultSwap {
  priv instrument : @valuation.InstrumentBase
  priv side_ : @base.Side
  priv notional_ : Double
  priv upfront_ : Double?
  priv running_spread_ : Double
  priv settles_accrual_ : Bool
  priv pays_at_default_time_ : Bool
  priv claim_ : &Claim
  priv leg_ : Array[&@core.CashFlow]
  priv upfront_payment_ : @core.SimpleCashFlow
  priv accrual_rebate_ : @core.SimpleCashFlow?
  priv protection_start_ : @time.Date
  priv trade_date_ : @time.Date
  priv cash_settlement_days_ : Int32
  priv maturity_ : @time.Date
  mut fair_upfront_ : Double?
  mut fair_spread_ : Double?
  mut coupon_leg_bps_ : Double?
  mut coupon_leg_npv_ : Double?
  mut upfront_bps_ : Double?
  mut upfront_npv_ : Double?
  mut default_leg_npv_ : Double?
  mut accrual_rebate_npv_ : Double?
}

///|
/// Constructs a running-spread CDS.
pub fn CreditDefaultSwap::new(
  side : @base.Side,
  notional : Double,
  spread : Double,
  schedule : @schedules.Schedule,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  settles_accrual~ : Bool = true,
  pays_at_default_time~ : Bool = true,
  protection_start~ : @time.Date = Default::default(),
  claim? : &Claim,
  last_period_day_counter? : @time.DayCounter,
  rebates_accrual~ : Bool = true,
  trade_date~ : @time.Date = Default::default(),
  cash_settlement_days~ : Int32 = 3,
) -> Self raise @base.QlError {
  CreditDefaultSwap::build(
    side,
    notional,
    None,
    spread,
    schedule,
    payment_convention,
    day_counter,
    settles_accrual,
    pays_at_default_time,
    protection_start,
    None,
    claim,
    last_period_day_counter,
    rebates_accrual,
    trade_date,
    cash_settlement_days,
  )
}

///|
/// Constructs a CDS quoted with an upfront amount and running spread.
pub fn CreditDefaultSwap::with_upfront(
  side : @base.Side,
  notional : Double,
  upfront : Double,
  spread : Double,
  schedule : @schedules.Schedule,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  settles_accrual~ : Bool = true,
  pays_at_default_time~ : Bool = true,
  protection_start~ : @time.Date = Default::default(),
  upfront_date~ : @time.Date = Default::default(),
  claim? : &Claim,
  last_period_day_counter? : @time.DayCounter,
  rebates_accrual~ : Bool = true,
  trade_date~ : @time.Date = Default::default(),
  cash_settlement_days~ : Int32 = 3,
) -> Self raise @base.QlError {
  CreditDefaultSwap::build(
    side,
    notional,
    Some(upfront),
    spread,
    schedule,
    payment_convention,
    day_counter,
    settles_accrual,
    pays_at_default_time,
    protection_start,
    Some(upfront_date),
    claim,
    last_period_day_counter,
    rebates_accrual,
    trade_date,
    cash_settlement_days,
  )
}

///|
fn CreditDefaultSwap::build(
  side : @base.Side,
  notional : Double,
  upfront : Double?,
  spread : Double,
  schedule : @schedules.Schedule,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  settles_accrual : Bool,
  pays_at_default_time : Bool,
  protection_start : @time.Date,
  upfront_date : @time.Date?,
  claim : &Claim?,
  last_period_day_counter : @time.DayCounter?,
  rebates_accrual : Bool,
  trade_date : @time.Date,
  cash_settlement_days : Int32,
) -> Self raise @base.QlError {
  @base.ql_require(
    !schedule.empty(),
    "CreditDefaultSwap needs a non-empty schedule.",
  )
  @base.ql_require(notional != 0.0, "null notional set")
  let start = if protection_start == Default::default() {
    schedule[0]
  } else {
    protection_start
  }
  let rule = if schedule.has_rule() { Some(schedule.rule()) } else { None }
  let post_big_bang = match rule {
    Some(@time.CDS | @time.CDS2015) => true
    _ => false
  }
  if !post_big_bang {
    @base.ql_require(
      start <= schedule[0],
      "protection can not start after accrual",
    )
  }
  let leg = @core.FixedRateLeg::new(schedule)
    .with_notional(notional)
    .with_coupon_rate(spread, day_counter)
    .with_payment_adjustment(payment_convention)
    .with_last_period_day_counter(
      last_period_day_counter.unwrap_or(day_counter),
    )
    .build()
  let trade_date = if trade_date == Default::default() {
    if post_big_bang {
      start
    } else {
      start.sub_days(1)
    }
  } else {
    trade_date
  }
  let effective_date = match upfront_date {
    Some(date) if date != Default::default() => date
    _ =>
      schedule
      .calendar()
      .advance(
        trade_date,
        cash_settlement_days,
        @time.Days,
        convention=payment_convention,
      )
  }
  @base.ql_require(
    effective_date >= start,
    "The cash settlement date must not be before the protection start date.",
  )
  let upfront_amount = match upfront {
    Some(value) => value * notional
    None => 0.0
  }
  let upfront_payment = @core.SimpleCashFlow::new(
    upfront_amount, effective_date,
  )
  let maturity = schedule.dates()[schedule.size() - 1]
  let accrual_rebate = if rebates_accrual {
    let mut rebate_amount = 0.0
    let reference_date = trade_date.add_days(1)
    if trade_date >= schedule.front() {
      for i in 0..<leg.length() {
        let cashflow = leg[i]
        let coupon = match @core.CashFlow::as_coupon(cashflow) {
          Some(value) => value
          None => @base.ql_fail("non-coupon cashflow in CDS leg")
        }
        let payment_date = @core.Coupon::date(coupon)
        if reference_date > payment_date {
          continue
        }
        if reference_date == payment_date {
          if i == leg.length() - 1 {
            rebate_amount = @core.CashFlow::amount(cashflow)
          }
          break
        }
        rebate_amount = @core.Coupon::accrued_amount(coupon, reference_date)
        break
      }
    }
    Some(@core.SimpleCashFlow::new(rebate_amount, effective_date))
  } else {
    None
  }
  let claim = match claim {
    Some(value) => value
    None => {
      let value : &Claim = FaceValueClaim::new()
      value
    }
  }
  let instrument = @valuation.InstrumentBase::new()
  for flow in leg {
    @observe.Node::register_with(
      instrument.node(),
      @observe.Observable::node(flow),
    )
  }
  @observe.Node::register_with(
    instrument.node(),
    @observe.Observable::node(claim),
  )
  {
    instrument,
    side_: side,
    notional_: notional,
    upfront_: upfront,
    running_spread_: spread,
    settles_accrual_: settles_accrual,
    pays_at_default_time_: pays_at_default_time,
    claim_: claim,
    leg_: leg,
    upfront_payment_: upfront_payment,
    accrual_rebate_: accrual_rebate,
    protection_start_: start,
    trade_date_: trade_date,
    cash_settlement_days_: cash_settlement_days,
    maturity_: maturity,
    fair_upfront_: None,
    fair_spread_: None,
    coupon_leg_bps_: None,
    coupon_leg_npv_: None,
    upfront_bps_: None,
    upfront_npv_: None,
    default_leg_npv_: None,
    accrual_rebate_npv_: None,
  }
}

///|
pub fn CreditDefaultSwap::side(self : Self) -> @base.Side {
  self.side_
}

///|
pub fn CreditDefaultSwap::notional(self : Self) -> Double {
  self.notional_
}

///|
pub fn CreditDefaultSwap::runningSpread(self : Self) -> Double {
  self.running_spread_
}

///|
pub fn CreditDefaultSwap::upfront(self : Self) -> Double? {
  self.upfront_
}

///|
pub fn CreditDefaultSwap::settlesAccrual(self : Self) -> Bool {
  self.settles_accrual_
}

///|
pub fn CreditDefaultSwap::paysAtDefaultTime(self : Self) -> Bool {
  self.pays_at_default_time_
}

///|
pub fn CreditDefaultSwap::coupons(self : Self) -> Array[&@core.CashFlow] {
  self.leg_.copy()
}

///|
pub fn CreditDefaultSwap::protectionStartDate(self : Self) -> @time.Date {
  self.protection_start_
}

///|
pub fn CreditDefaultSwap::protectionEndDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.leg_.is_empty(), "no coupons")
  @core.Coupon::accrual_end_date(
    @core.CashFlow::as_coupon(self.leg_[self.leg_.length() - 1]).unwrap(),
  )
}

///|
pub fn CreditDefaultSwap::rebatesAccrual(self : Self) -> Bool {
  self.accrual_rebate_ is Some(_)
}

///|
pub fn CreditDefaultSwap::upfrontPayment(self : Self) -> @core.SimpleCashFlow {
  self.upfront_payment_
}

///|
pub fn CreditDefaultSwap::accrualRebate(self : Self) -> @core.SimpleCashFlow? {
  self.accrual_rebate_
}

///|
pub fn CreditDefaultSwap::tradeDate(self : Self) -> @time.Date {
  self.trade_date_
}

///|
pub fn CreditDefaultSwap::cashSettlementDays(self : Self) -> Int32 {
  self.cash_settlement_days_
}

///|
/// C++ member implementations are moved to ql/pricingengines/credit per pkgplan.toml.
/// Original source locations are creditdefaultswap.cpp:340 and creditdefaultswap.cpp:383.

///|
pub fn CreditDefaultSwap::setupArguments(
  self : Self,
  arguments : CreditDefaultSwapArguments,
) -> Unit {
  arguments.side = Some(self.side_)
  arguments.notional = Some(self.notional_)
  arguments.upfront = self.upfront_
  arguments.spread = Some(self.running_spread_)
  arguments.leg = self.leg_.copy()
  arguments.upfront_payment = Some(self.upfront_payment_)
  arguments.accrual_rebate = self.accrual_rebate_
  arguments.settles_accrual = self.settles_accrual_
  arguments.pays_at_default_time = self.pays_at_default_time_
  arguments.claim = Some(self.claim_)
  arguments.protection_start = self.protection_start_
  arguments.maturity = self.maturity_
}

///|
pub fn CreditDefaultSwap::fetchResults(
  self : Self,
  results : CreditDefaultSwapResults,
) -> Unit {
  self.instrument.set_results(results.instrument_results)
  self.fair_spread_ = results.fair_spread
  self.fair_upfront_ = results.fair_upfront
  self.coupon_leg_bps_ = results.coupon_leg_bps
  self.coupon_leg_npv_ = results.coupon_leg_npv
  self.default_leg_npv_ = results.default_leg_npv
  self.upfront_bps_ = results.upfront_bps
  self.upfront_npv_ = results.upfront_npv
  self.accrual_rebate_npv_ = results.accrual_rebate_npv
}

///|
fn required_cds_result(value : Double?, message : String) -> Double raise {
  @base.ql_require(value is Some(result) && !@base.is_null(result), message)
  value.unwrap()
}

///|
pub fn CreditDefaultSwap::fairUpfront(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.fair_upfront_, "fair upfront not available")
}

///|
pub fn CreditDefaultSwap::fairSpread(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.fair_spread_, "fair spread not available")
}

///|
pub fn CreditDefaultSwap::couponLegBPS(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.coupon_leg_bps_, "coupon-leg BPS not available")
}

///|
pub fn CreditDefaultSwap::upfrontBPS(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.upfront_bps_, "upfront BPS not available")
}

///|
pub fn CreditDefaultSwap::couponLegNPV(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.coupon_leg_npv_, "coupon-leg NPV not available")
}

///|
pub fn CreditDefaultSwap::defaultLegNPV(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.default_leg_npv_, "default-leg NPV not available")
}

///|
pub fn CreditDefaultSwap::upfrontNPV(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(self.upfront_npv_, "upfront NPV not available")
}

///|
pub fn CreditDefaultSwap::accrualRebateNPV(self : Self) -> Double raise {
  @valuation.Instrument::calculate(self)
  required_cds_result(
    self.accrual_rebate_npv_,
    "accrual Rebate NPV not available",
  )
}

///|
pub fn CreditDefaultSwap::set_pricing_engine(
  self : Self,
  engine : &CreditDefaultSwapEngine,
) -> Unit raise @base.QlError {
  let binding = @valuation.EngineBinding::new(
    engine,
    CreditDefaultSwapEngine::core(engine),
    arguments => self.setupArguments(arguments),
    results => self.fetchResults(results),
  )
  @valuation.Instrument::set_pricing_engine(self, Some(binding))
}

///|
pub impl @observe.Observable for CreditDefaultSwap with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for CreditDefaultSwap with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for CreditDefaultSwap with fn is_expired(self) raise {
  for i = self.leg_.length() - 1; i >= 0; i = i - 1 {
    if !@core.CashFlow::has_occurred(self.leg_[i]) {
      return false
    }
  }
  true
}

///|
pub fn CreditDefaultSwap::isExpired(self : Self) -> Bool raise {
  @valuation.Instrument::is_expired(self)
}

///|
pub impl @valuation.Instrument for CreditDefaultSwap with fn setup_expired(self) {
  self.fair_spread_ = Some(0.0)
  self.fair_upfront_ = Some(0.0)
  self.coupon_leg_bps_ = Some(0.0)
  self.upfront_bps_ = Some(0.0)
  self.coupon_leg_npv_ = Some(0.0)
  self.default_leg_npv_ = Some(0.0)
  self.upfront_npv_ = Some(0.0)
  self.instrument.set_results(
    @valuation.InstrumentResults::new(value=0.0, error_estimate=0.0),
  )
}

///|
/// Returns the CDS maturity for CDS2015, CDS or OldCDS schedules.
pub fn cdsMaturity(
  trade_date : @time.Date,
  tenor : @time.Period,
  rule : @time.DateGeneration,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    rule == @time.CDS2015 || rule == @time.CDS || rule == @time.OldCDS,
    "cdsMaturity should only be used with date generation rule CDS2015, CDS or OldCDS",
  )
  @base.ql_require(
    tenor.units() == @time.Years ||
    (tenor.units() == @time.Months && tenor.length() % 3 == 0),
    "cdsMaturity expects a tenor that is a multiple of 3 months.",
  )
  if rule == @time.OldCDS {
    @base.ql_require(
      tenor.length() != 0,
      "A tenor of 0M is not supported for OldCDS.",
    )
  }
  let mut anchor = @schedules.previous_twentieth(trade_date, rule)
  if rule == @time.CDS2015 &&
    (
      (anchor.day() == 20 && anchor.month() == 12) ||
      (anchor.day() == 20 && anchor.month() == 6)
    ) {
    if tenor.length() == 0 {
      return Default::default()
    }
    anchor = anchor.sub_period(@time.Period::new(3, @time.Months))
  }
  let maturity = anchor
    .add_period(tenor)
    .add_period(@time.Period::new(3, @time.Months))
  @base.ql_require(maturity > trade_date, "error calculating CDS maturity")
  maturity
}
