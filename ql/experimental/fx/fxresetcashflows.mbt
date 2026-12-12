// Ported from QuantLib v1.44 ql/experimental/fx/fxresetcashflows.hpp.
// Ported from QuantLib v1.44 ql/experimental/fx/fxresetcashflows.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
pub struct FxReset {
  fixing_date_ : @time.Date
  value_date_ : @time.Date
}

///|
pub fn FxReset::new(
  fixing_date : @time.Date,
  value_date : @time.Date,
) -> FxReset raise @base.QlError {
  @base.ql_require(!@base.is_null(fixing_date), "null FX reset fixing date")
  @base.ql_require(!@base.is_null(value_date), "null FX reset value date")
  @base.ql_require(
    fixing_date <= value_date,
    "FX reset fixing date cannot be after its value date",
  )
  { fixing_date_: fixing_date, value_date_: value_date, }
}

///|
pub fn FxReset::fixingDate(self : FxReset) -> @time.Date {
  self.fixing_date_
}

///|
pub fn FxReset::valueDate(self : FxReset) -> @time.Date {
  self.value_date_
}

///|
pub struct FxResetConvention {
  fixing_days_ : Int32
  fixing_calendar_ : @time.Calendar
}

///|
pub fn FxResetConvention::new(
  fixing_days~ : Int32 = 0,
  fixing_calendar~ : @time.Calendar = @time.Calendar::new(),
) -> FxResetConvention {
  { fixing_days_: fixing_days, fixing_calendar_: fixing_calendar, }
}

///|
pub fn FxResetConvention::reset(
  self : FxResetConvention,
  value_date : @time.Date,
) -> FxReset raise @base.QlError {
  @base.ql_require(!@base.is_null(value_date), "null FX reset value date")
  @base.ql_require(
    self.fixing_days_ == 0 || !self.fixing_calendar_.empty(),
    "an FX reset fixing calendar is required when fixing days are non-zero",
  )
  let fixing_date = if self.fixing_days_ == 0 {
    value_date
  } else {
    self.fixing_calendar_.advance(value_date, -self.fixing_days_, @time.Days)
  }
  FxReset::new(fixing_date, value_date)
}

///|
pub fn FxResetConvention::valueDate(
  self : FxResetConvention,
  fixing_date : @time.Date,
) -> @time.Date raise @base.QlError {
  @base.ql_require(!@base.is_null(fixing_date), "null FX fixing date")
  @base.ql_require(
    self.fixing_days_ == 0 || !self.fixing_calendar_.empty(),
    "an FX reset fixing calendar is required when fixing days are non-zero",
  )
  if self.fixing_days_ == 0 {
    fixing_date
  } else {
    self.fixing_calendar_.advance(fixing_date, self.fixing_days_, @time.Days)
  }
}

///|
pub fn FxResetConvention::fixingDays(self : FxResetConvention) -> Int32 {
  self.fixing_days_
}

///|
pub fn FxResetConvention::fixingCalendar(
  self : FxResetConvention,
) -> @time.Calendar {
  self.fixing_calendar_
}

///|
pub(open) trait FxResetPricer: @observe.Observable {
  fn fxRate(Self, FxReset) -> Double raise @base.QlError
  fn update(Self) -> Unit = _
}

///|
impl FxResetPricer with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|
pub struct DiscountingFxResetPricer {
  constant_leg_currency_ : @currency.Currency
  resettable_leg_currency_ : @currency.Currency
  constant_leg_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  resettable_leg_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  spot_fx_ : @observe.Handle[&@quotes.Quote]
  spot_is_resettable_per_constant_ : Bool
  spot_fx_settle_date_ : @time.Date
  node : @observe.Node
}

///|
pub fn DiscountingFxResetPricer::new(
  constant_leg_currency : @currency.Currency,
  resettable_leg_currency : @currency.Currency,
  constant_leg_curve : @observe.Handle[&@yield.YieldTermStructure],
  resettable_leg_curve : @observe.Handle[&@yield.YieldTermStructure],
  spot_fx : @observe.Handle[&@quotes.Quote],
  spot_is_resettable_per_constant : Bool,
  spot_fx_settle_date~ : @time.Date = @base.null(),
) -> DiscountingFxResetPricer raise @base.QlError {
  @base.ql_require(
    !constant_leg_curve.empty() && !resettable_leg_curve.empty(),
    "Discounting term structure handle is empty.",
  )
  @base.ql_require(!spot_fx.empty(), "FX spot quote handle is empty.")
  let node = @observe.Node::new()
  ignore(
    node.register_with_observables(
      @observe.Observable::node(constant_leg_curve),
    ),
  )
  ignore(
    node.register_with_observables(
      @observe.Observable::node(resettable_leg_curve),
    ),
  )
  ignore(node.register_with_observables(@observe.Observable::node(spot_fx)))
  {
    constant_leg_currency_: constant_leg_currency,
    resettable_leg_currency_: resettable_leg_currency,
    constant_leg_curve_: constant_leg_curve,
    resettable_leg_curve_: resettable_leg_curve,
    spot_fx_: spot_fx,
    spot_is_resettable_per_constant_: spot_is_resettable_per_constant,
    spot_fx_settle_date_: spot_fx_settle_date,
    node,
  }
}

///|
pub impl @observe.Observable for DiscountingFxResetPricer with fn node(self) {
  self.node
}

///|
pub fn DiscountingFxResetPricer::fxRate(
  self : DiscountingFxResetPricer,
  reset : FxReset,
) -> Double raise @base.QlError {
  let resettable_curve = self.resettable_leg_curve_.get()
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let fixing_date = reset.fixingDate()
  if fixing_date < today ||
    (
      fixing_date == today &&
      @observe.Settings::current().enforces_todays_historic_fixings()
    ) {
    return self.historicalRate(fixing_date)
  }
  if fixing_date == today {
    let today_fixing : Double? = Some(self.historicalRate(fixing_date)) catch {
      _ => None
    }
    match today_fixing {
      Some(rate) => return rate
      None => ()
    }
  }
  let mut spot = @quotes.Quote::value(self.spot_fx_.get())
  if !self.spot_is_resettable_per_constant_ {
    @base.ql_require(spot != 0.0, "FX spot quote cannot be zero")
    spot = 1.0 / spot
  }
  let settle_date = if @base.is_null(self.spot_fx_settle_date_) {
    @curvebase.TermStructure::reference_date(resettable_curve)
  } else {
    self.spot_fx_settle_date_
  }
  let constant_curve = self.constant_leg_curve_.get()
  let constant_settle_discount = constant_curve.discount(settle_date)
  @base.ql_require(
    constant_settle_discount != 0.0,
    "Discount factor for constant-leg currency at settlement date cannot be zero",
  )
  let reference_date_fx = spot *
    resettable_curve.discount(settle_date) /
    constant_settle_discount
  let resettable_reset_discount = resettable_curve.discount(reset.valueDate())
  @base.ql_require(
    resettable_reset_discount != 0.0,
    "Discount factor for resettable-leg currency at reset value date cannot be zero",
  )
  reference_date_fx *
  constant_curve.discount(reset.valueDate()) /
  resettable_reset_discount
}

///|
fn DiscountingFxResetPricer::historicalRate(
  self : DiscountingFxResetPricer,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  let exchange_rate = @money.ExchangeRateManager::instance().lookup(
    self.constant_leg_currency_,
    self.resettable_leg_currency_,
    date=fixing_date,
  )
  let fx = exchange_rate
    .exchange(@money.Money::new(self.constant_leg_currency_, 1.0))
    .value()
  @base.ql_require(fx > 0.0, "FX fixing must be positive")
  fx
}

///|
pub fn DiscountingFxResetPricer::constantLegCurrency(
  self : DiscountingFxResetPricer,
) -> @currency.Currency {
  self.constant_leg_currency_
}

///|
pub fn DiscountingFxResetPricer::resettableLegCurrency(
  self : DiscountingFxResetPricer,
) -> @currency.Currency {
  self.resettable_leg_currency_
}

///|
pub struct FxResetCoupon {
  floating : @coupons_swaps.FloatingRateCouponBase
  underlying_ : &@coupons_swaps.FloatingRateCoupon
  constant_leg_notional_ : Double
  fx_reset_ : FxReset
  mut rate_ : Double
  mut fx_reset_pricer_ : &FxResetPricer?
}

///|
let fx_reset_coupon_slot : Ref[FxResetCoupon?] = Ref(None)

///|
pub fn FxResetCoupon::new(
  underlying : &@coupons_swaps.FloatingRateCoupon,
  constant_leg_notional : Double,
  fx_reset : FxReset,
) -> FxResetCoupon raise @base.QlError {
  @base.ql_require(
    @core.Coupon::nominal(underlying) != 0.0,
    "underlying coupon nominal cannot be zero",
  )
  let floating = @coupons_swaps.FloatingRateCouponBase::new(
    @observe.Event::date(underlying),
    @core.Coupon::nominal(underlying),
    @core.Coupon::accrual_start_date(underlying),
    @core.Coupon::accrual_end_date(underlying),
    @coupons_swaps.FloatingRateCoupon::fixingDays(underlying),
    @coupons_swaps.FloatingRateCoupon::index(underlying),
    gearing=@coupons_swaps.FloatingRateCoupon::gearing(underlying),
    spread=@coupons_swaps.FloatingRateCoupon::spread(underlying),
    reference_period_start=@core.Coupon::reference_period_start(underlying),
    reference_period_end=@core.Coupon::reference_period_end(underlying),
    day_counter=@core.Coupon::day_counter(underlying),
    is_in_arrears=@coupons_swaps.FloatingRateCoupon::isInArrears(underlying),
    ex_coupon_date=@core.CashFlow::ex_coupon_date(underlying),
    fixing_convention=@coupons_swaps.FloatingRateCoupon::fixingConvention(
      underlying,
    ),
  )
  ignore(
    @observe.Observable::node(floating).register_with(
      @observe.Observable::node(underlying),
    ),
  )
  {
    floating,
    underlying_: underlying,
    constant_leg_notional_: constant_leg_notional,
    fx_reset_: fx_reset,
    rate_: @base.null(),
    fx_reset_pricer_: None,
  }
}

///|
pub fn as_fx_reset_coupon(cashflow : &@core.CashFlow) -> FxResetCoupon? {
  fx_reset_coupon_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = fx_reset_coupon_slot.val
  fx_reset_coupon_slot.val = None
  result
}

///|
pub fn FxResetCoupon::nominal_checked(
  self : FxResetCoupon,
) -> Double raise @base.QlError {
  let pricer = match self.fx_reset_pricer_ {
    Some(pricer) => pricer
    None =>
      @base.ql_fail(
        "no FX reset pricer set; the coupon nominal is available only after assigning an FX reset pricer",
      )
  }
  self.constant_leg_notional_ * pricer.fxRate(self.fx_reset_)
}

///|
pub fn FxResetCoupon::nominal(self : FxResetCoupon) -> Double {
  // The inherited Coupon::nominal slot cannot raise. K0059 keeps its C++
  // precondition in nominal_checked and uses abort only for that trait slot.
  self.nominal_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn FxResetCoupon::rate(self : FxResetCoupon) -> Double raise @base.QlError {
  @observe.LazyObjectBehavior::calculate(self) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  self.rate_
}

///|
pub fn FxResetCoupon::amount(
  self : FxResetCoupon,
) -> Double raise @base.QlError {
  @observe.LazyObjectBehavior::calculate(self) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  @core.CashFlow::amount(self.underlying_) * self.nominalScale()
}

///|
pub fn FxResetCoupon::accruedAmount(
  self : FxResetCoupon,
  date : @time.Date,
) -> Double raise @base.QlError {
  @observe.LazyObjectBehavior::calculate(self) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  self.underlying_.accruedAmount(date) * self.nominalScale()
}

///|
fn FxResetCoupon::nominalScale(
  self : FxResetCoupon,
) -> Double raise @base.QlError {
  self.nominal_checked() / @core.Coupon::nominal(self.underlying_)
}

///|
pub fn FxResetCoupon::fixingDate(
  self : FxResetCoupon,
) -> @time.Date raise @base.QlError {
  self.underlying_.fixingDate()
}

///|
pub fn FxResetCoupon::indexFixing(
  self : FxResetCoupon,
) -> Double raise @base.QlError {
  self.underlying_.indexFixing()
}

///|
pub fn FxResetCoupon::setPricer(
  self : FxResetCoupon,
  pricer : &@coupons_swaps.FloatingRateCouponPricer,
) -> Unit raise @base.QlError {
  @coupons_swaps.FloatingRateCoupon::setPricer(self.underlying_, pricer)
  @coupons_swaps.FloatingRateCoupon::setPricer(self.floating, pricer)
}

///|
pub fn FxResetCoupon::performCalculations(
  self : FxResetCoupon,
) -> Unit raise @base.QlError {
  self.rate_ = @coupons_swaps.FloatingRateCoupon::rate(self.underlying_)
}

///|
pub fn FxResetCoupon::underlying(
  self : FxResetCoupon,
) -> &@coupons_swaps.FloatingRateCoupon {
  self.underlying_
}

///|
pub fn FxResetCoupon::constantLegNotional(self : FxResetCoupon) -> Double {
  self.constant_leg_notional_
}

///|
pub fn FxResetCoupon::fxReset(self : FxResetCoupon) -> FxReset {
  self.fx_reset_
}

///|
pub fn FxResetCoupon::fxResetDate(self : FxResetCoupon) -> @time.Date {
  self.fx_reset_.fixingDate()
}

///|
pub fn FxResetCoupon::fxResetValueDate(self : FxResetCoupon) -> @time.Date {
  self.fx_reset_.valueDate()
}

///|
pub fn FxResetCoupon::fxResetPricer(self : FxResetCoupon) -> &FxResetPricer? {
  self.fx_reset_pricer_
}

///|
pub fn FxResetCoupon::setFxResetPricer(
  self : FxResetCoupon,
  pricer : &FxResetPricer?,
) -> Unit raise @base.QlError {
  match self.fx_reset_pricer_ {
    Some(previous) =>
      ignore(
        @observe.Observable::node(self).unregister_with(
          @observe.Observable::node(previous),
        ),
      )
    None => ()
  }
  self.fx_reset_pricer_ = pricer
  match pricer {
    Some(value) =>
      ignore(
        @observe.Observable::node(self).register_with(
          @observe.Observable::node(value),
        ),
      )
    None => ()
  }
  @observe.LazyObjectBehavior::update(self)
}

///|
pub fn FxResetCoupon::deepUpdate(self : FxResetCoupon) -> Unit raise {
  @observe.LazyObjectBehavior::update(self)
  @observe.LazyObjectBehavior::deep_update(self.underlying_)
}

///|
pub fn FxResetCoupon::accept(
  self : FxResetCoupon,
  visitor : @observe.Visitor[FxResetCoupon],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub struct FxResetNotionalExchange {
  cashflow : @core.CashFlowBase
  payment_date_ : @time.Date
  constant_leg_notional_ : Double
  previous_reset_ : FxReset?
  current_reset_ : FxReset?
  mut fx_reset_pricer_ : &FxResetPricer?
}

///|
let fx_reset_exchange_slot : Ref[FxResetNotionalExchange?] = Ref(None)

///|
pub fn FxResetNotionalExchange::new(
  payment_date : @time.Date,
  constant_leg_notional : Double,
  previous_reset : FxReset?,
  current_reset : FxReset?,
) -> FxResetNotionalExchange raise @base.QlError {
  @base.ql_require(!@base.is_null(payment_date), "null payment date")
  @base.ql_require(
    previous_reset is Some(_) || current_reset is Some(_),
    "at least one of the reset dates must be given",
  )
  {
    cashflow: @core.CashFlowBase::new(),
    payment_date_: payment_date,
    constant_leg_notional_: constant_leg_notional,
    previous_reset_: previous_reset,
    current_reset_: current_reset,
    fx_reset_pricer_: None,
  }
}

///|
pub fn as_fx_reset_notional_exchange(
  cashflow : &@core.CashFlow,
) -> FxResetNotionalExchange? {
  fx_reset_exchange_slot.val = None
  @core.CashFlow::publish_self(cashflow)
  let result = fx_reset_exchange_slot.val
  fx_reset_exchange_slot.val = None
  result
}

///|
pub fn FxResetNotionalExchange::date(
  self : FxResetNotionalExchange,
) -> @time.Date {
  self.payment_date_
}

///|
pub fn FxResetNotionalExchange::amount(
  self : FxResetNotionalExchange,
) -> Double raise @base.QlError {
  let pricer = match self.fx_reset_pricer_ {
    Some(pricer) => pricer
    None =>
      @base.ql_fail(
        "no FX reset pricer set; the exchange amount is available only after assigning an FX reset pricer",
      )
  }
  let previous_amount = match self.previous_reset_ {
    Some(reset) => self.constant_leg_notional_ * pricer.fxRate(reset)
    None => 0.0
  }
  let current_amount = match self.current_reset_ {
    Some(reset) => self.constant_leg_notional_ * pricer.fxRate(reset)
    None => 0.0
  }
  previous_amount - current_amount
}

///|
pub fn FxResetNotionalExchange::constantLegNotional(
  self : FxResetNotionalExchange,
) -> Double {
  self.constant_leg_notional_
}

///|
pub fn FxResetNotionalExchange::previousReset(
  self : FxResetNotionalExchange,
) -> FxReset? {
  self.previous_reset_
}

///|
pub fn FxResetNotionalExchange::currentReset(
  self : FxResetNotionalExchange,
) -> FxReset? {
  self.current_reset_
}

///|
pub fn FxResetNotionalExchange::fxResetPricer(
  self : FxResetNotionalExchange,
) -> &FxResetPricer? {
  self.fx_reset_pricer_
}

///|
pub fn FxResetNotionalExchange::setFxResetPricer(
  self : FxResetNotionalExchange,
  pricer : &FxResetPricer?,
) -> Unit raise @base.QlError {
  match self.fx_reset_pricer_ {
    Some(previous) =>
      ignore(
        @observe.Observable::node(self).unregister_with(
          @observe.Observable::node(previous),
        ),
      )
    None => ()
  }
  self.fx_reset_pricer_ = pricer
  match pricer {
    Some(value) =>
      ignore(
        @observe.Observable::node(self).register_with(
          @observe.Observable::node(value),
        ),
      )
    None => ()
  }
  @observe.LazyObjectBehavior::update(self)
}

///|
pub fn FxResetNotionalExchange::accept(
  self : FxResetNotionalExchange,
  visitor : @observe.Visitor[FxResetNotionalExchange],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn setFxResetPricer(
  leg : @core.Leg,
  pricer : &FxResetPricer?,
) -> Unit raise @base.QlError {
  for cashflow in leg {
    match as_fx_reset_coupon(cashflow) {
      Some(coupon) => coupon.setFxResetPricer(pricer)
      None =>
        match as_fx_reset_notional_exchange(cashflow) {
          Some(exchange) => exchange.setFxResetPricer(pricer)
          None => ()
        }
    }
  }
}

///|
pub impl @observe.Observable for FxResetCoupon with fn node(self) {
  @observe.Observable::node(self.floating)
}

///|
pub impl @observe.Event for FxResetCoupon with fn date(self) {
  @core.Coupon::date(self)
}

///|
pub impl @observe.LazyObjectBehavior for FxResetCoupon with fn base(self) {
  @observe.LazyObjectBehavior::base(self.floating)
}

///|
pub impl @observe.LazyObjectBehavior for FxResetCoupon with fn perform_calculations(
  self,
) raise {
  self.performCalculations()
}

///|
pub impl @core.CashFlow for FxResetCoupon with fn cashflow_base(self) {
  @core.CashFlow::cashflow_base(self.floating)
}

///|
pub impl @core.CashFlow for FxResetCoupon with fn amount(self) raise @base.QlError {
  FxResetCoupon::amount(self)
}

///|
pub impl @core.CashFlow for FxResetCoupon with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for FxResetCoupon with fn publish_self(self) {
  fx_reset_coupon_slot.val = Some(self)
}

///|
pub impl @core.Coupon for FxResetCoupon with fn coupon_base(self) {
  @core.Coupon::coupon_base(self.floating)
}

///|
pub impl @core.Coupon for FxResetCoupon with fn day_counter(self) {
  @core.Coupon::day_counter(self.floating)
}

///|
pub impl @core.Coupon for FxResetCoupon with fn nominal(self) {
  FxResetCoupon::nominal(self)
}

///|
pub impl @core.Coupon for FxResetCoupon with fn rate(self) raise @base.QlError {
  FxResetCoupon::rate(self)
}

///|
pub impl @core.Coupon for FxResetCoupon with fn accrued_amount(self, date) raise @base.QlError {
  FxResetCoupon::accruedAmount(self, date)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn fixingDate(
  self,
) raise @base.QlError {
  FxResetCoupon::fixingDate(self)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn indexFixing(
  self,
) raise @base.QlError {
  FxResetCoupon::indexFixing(self)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn rate(self) raise @base.QlError {
  FxResetCoupon::rate(self)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn accruedAmount(
  self,
  date,
) raise @base.QlError {
  FxResetCoupon::accruedAmount(self, date)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn setPricer(
  self,
  pricer,
) raise @base.QlError {
  FxResetCoupon::setPricer(self, pricer)
}

///|
pub impl @coupons_swaps.FloatingRateCoupon for FxResetCoupon with fn accept(
  self,
  visitor,
) raise {
  (visitor.visit)(self)
}

///|
pub impl @observe.Observable for FxResetNotionalExchange with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for FxResetNotionalExchange with fn date(self) {
  self.payment_date_
}

///|
pub impl @observe.LazyObjectBehavior for FxResetNotionalExchange with fn base(
  self,
) {
  self.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for FxResetNotionalExchange with fn perform_calculations(
  _self,
) raise {

}

///|
pub impl @core.CashFlow for FxResetNotionalExchange with fn cashflow_base(self) {
  self.cashflow
}

///|
pub impl @core.CashFlow for FxResetNotionalExchange with fn amount(self) raise @base.QlError {
  FxResetNotionalExchange::amount(self)
}

///|
pub impl @core.CashFlow for FxResetNotionalExchange with fn publish_self(self) {
  fx_reset_exchange_slot.val = Some(self)
}
