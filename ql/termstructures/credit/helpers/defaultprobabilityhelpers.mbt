// Ported from QuantLib v1.44 ql/termstructures/credit/defaultprobabilityhelpers.hpp.
// Ported from QuantLib v1.44 ql/termstructures/credit/defaultprobabilityhelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 Jose Aparicio
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2023 Andrea Pellegatta

///|
pub type DefaultProbabilityHelper = &@termstructures.BootstrapHelper

///|
pub type RelativeDateDefaultProbabilityHelper = &@termstructures.RelativeDateBootstrapHelper

///|
/// Shared protected state of QuantLib's CdsHelper.
pub struct CdsHelperBase {
  priv mut engine_revision_ : UInt64
  helper_base_ : @termstructures.BootstrapHelperBase
  tenor_ : @time.Period
  settlement_days_ : Int32
  calendar_ : @time.Calendar
  frequency_ : @time.Frequency
  payment_convention_ : @time.BusinessDayConvention
  rule_ : @time.DateGeneration
  day_counter_ : @time.DayCounter
  recovery_rate_ : Double
  discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  settles_accrual_ : Bool
  pays_at_default_time_ : Bool
  last_period_day_counter_ : @time.DayCounter
  rebates_accrual_ : Bool
  model_ : @credit_inst.PricingModel
  mut schedule_ : @schedules.Schedule
  mut swap_ : @credit_inst.CreditDefaultSwap?
  probability_ : @observe.RelinkableHandle[
    &@credit_term.DefaultProbabilityTermStructure,
  ]
  mut protection_start_ : @time.Date
  start_date_ : @time.Date
  trade_date_ : @time.Date
}

///|
fn evaluation_date() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
/// Dispatches to BootstrapHelper's parent implementation of set_term_structure.
priv struct BootstrapParent(@termstructures.BootstrapHelperBase)

///|
impl @termstructures.BootstrapHelper for BootstrapParent with fn base(self) {
  self.0
}

///|
impl @observe.Observable for BootstrapParent with fn node(self) {
  self.0.node
}

///|
impl @termstructures.BootstrapHelper for BootstrapParent with fn implied_quote(
  _,
) raise {
  @base.ql_fail("abstract bootstrap helper")
}

///|
fn parent_default_curve(
  curve : &@credit_term.DefaultProbabilityTermStructure?,
) -> &@curvebase.TermStructure? {
  match curve {
    Some(value) => Some(value)
    None => None
  }
}

///|
pub fn CdsHelperBase::new(
  quote : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  frequency : @time.Frequency,
  payment_convention : @time.BusinessDayConvention,
  rule : @time.DateGeneration,
  day_counter : @time.DayCounter,
  recovery_rate : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  settles_accrual~ : Bool = true,
  pays_at_default_time~ : Bool = true,
  start_date~ : @time.Date = @base.null(),
  last_period_day_counter~ : @time.DayCounter = @time.DayCounter::new(),
  rebates_accrual~ : Bool = true,
  model~ : @credit_inst.PricingModel = @credit_inst.Midpoint,
  trade_date~ : @time.Date = @base.null(),
) -> CdsHelperBase raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(quote)
  helper_base.node.register_with(@observe.Observable::node(discount_curve))
  helper_base.node.register_with(@observe.Settings::node())
  let state = {
    engine_revision_: helper_base.node.verify(),
    helper_base_: helper_base,
    tenor_: tenor.copy(),
    settlement_days_: settlement_days,
    calendar_: calendar,
    frequency_: frequency,
    payment_convention_: payment_convention,
    rule_: rule,
    day_counter_: day_counter,
    recovery_rate_: recovery_rate,
    discount_curve_: discount_curve,
    settles_accrual_: settles_accrual,
    pays_at_default_time_: pays_at_default_time,
    last_period_day_counter_: last_period_day_counter,
    rebates_accrual_: rebates_accrual,
    model_: model,
    schedule_: @schedules.Schedule::empty_schedule(),
    swap_: None,
    probability_: @observe.Handle::new(@observe.Observable::node),
    protection_start_: @base.null(),
    start_date_: start_date,
    trade_date_: trade_date,
  }
  state.initialize_dates()
  state
}

///|
pub fn CdsHelperBase::initialize_dates(
  self : CdsHelperBase,
) -> Unit raise @base.QlError {
  let evaluation = evaluation_date()
  self.protection_start_ = evaluation.add_days(self.settlement_days_)
  let mut start_date = if @base.is_null(self.start_date_) {
    self.protection_start_
  } else {
    self.start_date_
  }
  if self.rule_ != @time.CDS && self.rule_ != @time.CDS2015 {
    start_date = self.calendar_.adjust(
      start_date,
      convention=self.payment_convention_,
    )
  }
  let end_date = if self.rule_ == @time.CDS2015 ||
    self.rule_ == @time.CDS ||
    self.rule_ == @time.OldCDS {
    let ref_date = if @base.is_null(self.start_date_) {
      evaluation
    } else {
      self.start_date_
    }
    @credit_inst.cdsMaturity(ref_date, self.tenor_, self.rule_)
  } else {
    let ref_date = if @base.is_null(self.start_date_) {
      self.protection_start_
    } else {
      self.start_date_.add_days(self.settlement_days_)
    }
    ref_date.add_period(self.tenor_)
  }
  self.schedule_ = @schedules.MakeSchedule::new()
    .from(start_date)
    .to(end_date)
    .with_frequency(self.frequency_)
    .with_calendar(self.calendar_)
    .with_convention(self.payment_convention_)
    .with_termination_date_convention(@time.Unadjusted)
    .with_rule(self.rule_)
    .build()
  self.helper_base_.set_earliest_date(self.schedule_.dates()[0])
  let latest = self.calendar_.adjust(
    self.schedule_.dates()[self.schedule_.dates().length() - 1],
    convention=self.payment_convention_,
  )
  self.helper_base_.set_latest_date(
    if self.model_ == @credit_inst.ISDA {
      latest.add_days(1)
    } else {
      latest
    },
  )
}

///|
pub fn CdsHelperBase::set_swap(
  self : Self,
  swap : @credit_inst.CreditDefaultSwap,
) -> Unit {
  self.swap_ = Some(swap)
  self.engine_revision_ = self.helper_base_.node.verify()
}

///|
/// Implement BootstrapHelper's update and set_term_structure slots by delegating
/// to update_cds and setTermStructure. reset_engine constructs the concrete CDS.
pub(open) trait CdsHelper: @termstructures.RelativeDateBootstrapHelper {
  fn cds_base(Self) -> CdsHelperBase
  fn reset_engine(Self) -> Unit raise @base.QlError
  fn update_cds(Self) -> Unit raise @base.QlError = _
  fn setTermStructure(Self, &@credit_term.DefaultProbabilityTermStructure?) -> Unit raise @base.QlError = _
  fn swap(Self) -> @credit_inst.CreditDefaultSwap? raise @base.QlError = _
}

///|
impl CdsHelper with fn update_cds(self) raise {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.cds_base().helper_base_.node.touch()
  self.reset_engine()
}

///|
impl CdsHelper with fn setTermStructure(self, curve) raise {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  let state = self.cds_base()
  @termstructures.BootstrapHelper::set_term_structure(
    BootstrapParent(state.helper_base_),
    parent_default_curve(curve),
  )
  state.probability_.link_to(curve, register_as_observer=false)
  self.reset_engine()
}

///|
impl CdsHelper with fn swap(self) raise {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  let state = self.cds_base()
  // Pull quote, discount-curve and relative-date notifications at access.
  if state.helper_base_.node.verify() > state.engine_revision_ {
    self.reset_engine()
    state.engine_revision_ = state.helper_base_.node.verify()
  }
  state.swap_
}

///|
fn checked_swap(
  helper : &CdsHelper,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  match helper.swap() {
    Some(swap) => swap
    None => @base.ql_fail("CDS swap has not been initialized")
  }
}

///|
fn set_bootstrap_curve(
  helper : &CdsHelper,
  curve : &@curvebase.TermStructure?,
) -> Unit raise @base.QlError {
  match curve {
    None => helper.setTermStructure(None)
    Some(curve) => {
      guard @credit_term.as_default_probability_term_structure(curve)
        is Some(default_curve) else {
        @base.ql_fail(
          "term structure is not a default-probability term structure",
        )
      }
      helper.setTermStructure(Some(default_curve))
    }
  }
}

///|
fn configure_engine(
  swap : @credit_inst.CreditDefaultSwap,
  probability : @observe.Handle[&@credit_term.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  model : @credit_inst.PricingModel,
) -> Unit raise @base.QlError {
  match model {
    @credit_inst.ISDA => {
      let engine = @credit_engine.IsdaCdsEngine::new(
        probability,
        recovery_rate,
        discount_curve,
        include_settlement_date_flows=false,
        numerical_fix=@credit_engine.Taylor,
        accrual_bias=@credit_engine.HalfDayBias,
        forwards_in_coupon_period=@credit_engine.Piecewise,
      )
      swap.set_pricing_engine(engine)
    }
    @credit_inst.Midpoint => {
      let engine = @credit_engine.MidPointCdsEngine::new(
        probability, recovery_rate, discount_curve,
      )
      swap.set_pricing_engine(engine)
    }
  }
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for SpreadCdsHelper with fn update(
  self,
) raise {
  self.update()
}

///|
pub struct SpreadCdsHelper {
  priv base_ : CdsHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
}

///|
pub fn SpreadCdsHelper::new(
  running_spread : @quotes.QuoteHandleInput,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  frequency : @time.Frequency,
  payment_convention : @time.BusinessDayConvention,
  rule : @time.DateGeneration,
  day_counter : @time.DayCounter,
  recovery_rate : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  settles_accrual~ : Bool = true,
  pays_at_default_time~ : Bool = true,
  start_date~ : @time.Date = @base.null(),
  last_period_day_counter? : @time.DayCounter,
  rebates_accrual~ : Bool = true,
  model~ : @credit_inst.PricingModel = @credit_inst.Midpoint,
  trade_date~ : @time.Date = @base.null(),
) -> SpreadCdsHelper raise @base.QlError {
  let base = CdsHelperBase::new(
    running_spread,
    tenor,
    settlement_days,
    calendar,
    frequency,
    payment_convention,
    rule,
    day_counter,
    recovery_rate,
    discount_curve,
    settles_accrual~,
    pays_at_default_time~,
    start_date~,
    last_period_day_counter?,
    rebates_accrual~,
    model~,
    trade_date~,
  )
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    base.helper_base_,
    () => base.initialize_dates(),
  )
  { base_: base, relative_base_: relative_base, }
}

///|
pub fn SpreadCdsHelper::impliedQuote(
  self : SpreadCdsHelper,
) -> Double raise @base.QlError {
  let swap = checked_swap(self)
  @base.ql_wrap(fn() raise {
    @valuation.Instrument::recalculate(swap)
    swap.fairSpread()
  })
}

///|
pub impl CdsHelper for SpreadCdsHelper with fn cds_base(self) {
  self.base_
}

///|
pub impl CdsHelper for SpreadCdsHelper with fn reset_engine(self) raise {
  let swap = @credit_inst.CreditDefaultSwap::new(
    @base.Buyer,
    100.0,
    0.01,
    self.base_.schedule_,
    self.base_.payment_convention_,
    self.base_.day_counter_,
    settles_accrual=self.base_.settles_accrual_,
    pays_at_default_time=self.base_.pays_at_default_time_,
    protection_start=self.base_.protection_start_,
    last_period_day_counter=self.base_.last_period_day_counter_,
    rebates_accrual=self.base_.rebates_accrual_,
    trade_date=self.base_.trade_date_,
  )
  configure_engine(
    swap,
    self.base_.probability_,
    self.base_.recovery_rate_,
    self.base_.discount_curve_,
    self.base_.model_,
  )
  self.base_.set_swap(swap)
}

///|
pub fn SpreadCdsHelper::setTermStructure(
  self : SpreadCdsHelper,
  curve : &@credit_term.DefaultProbabilityTermStructure?,
) -> Unit raise @base.QlError {
  CdsHelper::setTermStructure(self, curve)
}

///|
pub fn SpreadCdsHelper::swap(
  self : SpreadCdsHelper,
) -> @credit_inst.CreditDefaultSwap? raise @base.QlError {
  CdsHelper::swap(self)
}

///|
pub fn SpreadCdsHelper::update(
  self : SpreadCdsHelper,
) -> Unit raise @base.QlError {
  CdsHelper::update_cds(self)
}

///|
pub impl @observe.Observable for SpreadCdsHelper with fn node(self) {
  self.base_.helper_base_.node
}

///|
pub impl @termstructures.BootstrapHelper for SpreadCdsHelper with fn base(self) {
  self.base_.helper_base_
}

///|
pub impl @termstructures.BootstrapHelper for SpreadCdsHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for SpreadCdsHelper with fn set_term_structure(
  self,
  curve,
) raise {
  set_bootstrap_curve(self, curve)
}

///|
pub impl @termstructures.BootstrapHelper for SpreadCdsHelper with fn update(
  self,
) raise {
  self.update()
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for SpreadCdsHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for UpfrontCdsHelper with fn update(
  self,
) raise {
  self.update()
}

///|
pub struct UpfrontCdsHelper {
  priv base_ : CdsHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
  priv upfront_settlement_days_ : Int32
  priv running_spread_ : Double
}

///|
pub fn UpfrontCdsHelper::new(
  upfront : @quotes.QuoteHandleInput,
  running_spread : Double,
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  frequency : @time.Frequency,
  payment_convention : @time.BusinessDayConvention,
  rule : @time.DateGeneration,
  day_counter : @time.DayCounter,
  recovery_rate : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  upfront_settlement_days~ : Int32 = 3,
  settles_accrual~ : Bool = true,
  pays_at_default_time~ : Bool = true,
  start_date~ : @time.Date = @base.null(),
  last_period_day_counter? : @time.DayCounter,
  rebates_accrual~ : Bool = true,
  model~ : @credit_inst.PricingModel = @credit_inst.Midpoint,
  trade_date~ : @time.Date = @base.null(),
) -> UpfrontCdsHelper raise @base.QlError {
  let base = CdsHelperBase::new(
    upfront,
    tenor,
    settlement_days,
    calendar,
    frequency,
    payment_convention,
    rule,
    day_counter,
    recovery_rate,
    discount_curve,
    settles_accrual~,
    pays_at_default_time~,
    start_date~,
    last_period_day_counter?,
    rebates_accrual~,
    model~,
    trade_date~,
  )
  let helper = {
    base_: base,
    relative_base_: @termstructures.RelativeDateBootstrapHelperBase::new(
      base.helper_base_,
      () => base.initialize_dates(),
    ),
    upfront_settlement_days_: upfront_settlement_days,
    running_spread_: running_spread,
  }
  helper
}

///|
fn UpfrontCdsHelper::upfront_date(
  self : UpfrontCdsHelper,
) -> @time.Date raise @base.QlError {
  self.base_.calendar_.advance(
    evaluation_date(),
    self.upfront_settlement_days_,
    @time.Days,
    convention=self.base_.payment_convention_,
  )
}

///|
pub fn UpfrontCdsHelper::impliedQuote(
  self : UpfrontCdsHelper,
) -> Double raise @base.QlError {
  @base.ql_wrap(fn() raise {
    @observe.with_saved_settings(fn() raise {
      @observe.Settings::set(include_todays_cash_flows=Some(true))
      let swap = checked_swap(self)
      @valuation.Instrument::recalculate(swap)
      swap.fairUpfront()
    })
  })
}

///|
pub impl CdsHelper for UpfrontCdsHelper with fn cds_base(self) {
  self.base_
}

///|
pub impl CdsHelper for UpfrontCdsHelper with fn reset_engine(self) raise {
  let swap = @credit_inst.CreditDefaultSwap::with_upfront(
    @base.Buyer,
    100.0,
    0.01,
    self.running_spread_,
    self.base_.schedule_,
    self.base_.payment_convention_,
    self.base_.day_counter_,
    settles_accrual=self.base_.settles_accrual_,
    pays_at_default_time=self.base_.pays_at_default_time_,
    protection_start=self.base_.protection_start_,
    upfront_date=self.upfront_date(),
    last_period_day_counter=self.base_.last_period_day_counter_,
    rebates_accrual=self.base_.rebates_accrual_,
    trade_date=self.base_.trade_date_,
  )
  configure_engine(
    swap,
    self.base_.probability_,
    self.base_.recovery_rate_,
    self.base_.discount_curve_,
    self.base_.model_,
  )
  self.base_.set_swap(swap)
}

///|
pub fn UpfrontCdsHelper::setTermStructure(
  self : UpfrontCdsHelper,
  curve : &@credit_term.DefaultProbabilityTermStructure?,
) -> Unit raise @base.QlError {
  CdsHelper::setTermStructure(self, curve)
}

///|
pub fn UpfrontCdsHelper::swap(
  self : UpfrontCdsHelper,
) -> @credit_inst.CreditDefaultSwap? raise @base.QlError {
  CdsHelper::swap(self)
}

///|
pub fn UpfrontCdsHelper::update(
  self : UpfrontCdsHelper,
) -> Unit raise @base.QlError {
  CdsHelper::update_cds(self)
}

///|
pub impl @observe.Observable for UpfrontCdsHelper with fn node(self) {
  self.base_.helper_base_.node
}

///|
pub impl @termstructures.BootstrapHelper for UpfrontCdsHelper with fn base(self) {
  self.base_.helper_base_
}

///|
pub impl @termstructures.BootstrapHelper for UpfrontCdsHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for UpfrontCdsHelper with fn set_term_structure(
  self,
  curve,
) raise {
  set_bootstrap_curve(self, curve)
}

///|
pub impl @termstructures.BootstrapHelper for UpfrontCdsHelper with fn update(
  self,
) raise {
  self.update()
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for UpfrontCdsHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}
