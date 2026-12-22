// Ported from QuantLib v1.44 ql/experimental/credit/riskyassetswap.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/riskyassetswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 Roland Lichters

///|
/// Risky asset-swap instrument.
pub struct RiskyAssetSwap {
  priv instrument : @valuation.InstrumentBase
  priv fixed_payer_ : Bool
  priv nominal_ : Double
  priv fixed_schedule_ : @schedules.Schedule
  priv float_schedule_ : @schedules.Schedule
  priv fixed_day_counter_ : @time.DayCounter
  priv float_day_counter_ : @time.DayCounter
  priv spread_ : Double
  priv recovery_rate_ : Double
  priv yield_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv default_curve_ : @observe.Handle[
    &@credit_ts.DefaultProbabilityTermStructure,
  ]
  priv mut coupon_ : Double
  priv mut fixed_annuity_ : Double
  priv mut float_annuity_ : Double
  priv mut par_coupon_ : Double
  priv mut recovery_value_ : Double
  priv mut risky_bond_price_ : Double
}

///|
pub fn RiskyAssetSwap::new(
  fixed_payer : Bool,
  nominal : Double,
  fixed_schedule : @schedules.Schedule,
  float_schedule : @schedules.Schedule,
  fixed_day_counter : @time.DayCounter,
  float_day_counter : @time.DayCounter,
  spread : Double,
  recovery_rate : Double,
  yield_curve : @observe.Handle[&@yield.YieldTermStructure],
  default_curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  coupon~ : Double = @base.null(),
) -> Self raise @base.QlError {
  let instrument = @valuation.InstrumentBase::new()
  instrument.node().register_with(@observe.Observable::node(yield_curve))
  instrument.node().register_with(@observe.Observable::node(default_curve))
  {
    instrument,
    fixed_payer_: fixed_payer,
    nominal_: nominal,
    fixed_schedule_: fixed_schedule,
    float_schedule_: float_schedule,
    fixed_day_counter_: fixed_day_counter,
    float_day_counter_: float_day_counter,
    spread_: spread,
    recovery_rate_: recovery_rate,
    yield_curve_: yield_curve,
    default_curve_: default_curve,
    coupon_: coupon,
    fixed_annuity_: 0.0,
    float_annuity_: 0.0,
    par_coupon_: 0.0,
    recovery_value_: 0.0,
    risky_bond_price_: 0.0,
  }
}

///|
pub fn RiskyAssetSwap::nominal(self : Self) -> Double {
  self.nominal_
}

///|
pub fn RiskyAssetSwap::spread(self : Self) -> Double {
  self.spread_
}

///|
pub fn RiskyAssetSwap::fixedPayer(self : Self) -> Bool {
  self.fixed_payer_
}

///|
pub fn RiskyAssetSwap::floatAnnuity(self : Self) -> Double raise @base.QlError {
  let dates = self.float_schedule_.dates()
  let mut annuity = 0.0
  for i in 1..<dates.length() {
    let dcf = @time.DayCounter::year_fraction(
      self.float_day_counter_,
      dates[i - 1],
      dates[i],
    )
    annuity += dcf *
      @yield.YieldTermStructure::discount(self.yield_curve_.get(), dates[i])
  }
  annuity
}

///|
pub fn RiskyAssetSwap::fairSpread(self : Self) -> Double raise @base.QlError {
  self.calculate()
  let dates = self.fixed_schedule_.dates()
  let mut value = 0.0
  for i in 1..<dates.length() {
    let dcf = @time.DayCounter::year_fraction(
      self.fixed_day_counter_,
      dates[i - 1],
      dates[i],
    )
    value += dcf *
      @yield.YieldTermStructure::discount(self.yield_curve_.get(), dates[i]) *
      @credit_ts.DefaultProbabilityTermStructure::default_probability(
        self.default_curve_.get(),
        dates[i],
        extrapolate=true,
      )
  }
  value *= self.coupon_
  let last = dates[dates.length() - 1]
  value += @yield.YieldTermStructure::discount(self.yield_curve_.get(), last) *
    @credit_ts.DefaultProbabilityTermStructure::default_probability(
      self.default_curve_.get(),
      last,
      extrapolate=true,
    )
  let initial_discount = @yield.YieldTermStructure::discount(
    self.yield_curve_.get(),
    dates[0],
  )
  (1.0 - initial_discount + value - self.recovery_value_) / self.fixed_annuity_
}

///|
fn RiskyAssetSwap::calculate(self : Self) -> Unit raise @base.QlError {
  @base.ql_wrap(fn() raise { @valuation.Instrument::calculate(self) })
}

///|
fn RiskyAssetSwap::perform_calculations(
  self : Self,
) -> Unit raise @base.QlError {
  let float_dates = self.float_schedule_.dates()
  let fixed_dates = self.fixed_schedule_.dates()
  self.float_annuity_ = 0.0
  for i in 1..<float_dates.length() {
    let dcf = @time.DayCounter::year_fraction(
      self.float_day_counter_,
      float_dates[i - 1],
      float_dates[i],
    )
    self.float_annuity_ += dcf *
      @yield.YieldTermStructure::discount(
        self.yield_curve_.get(),
        float_dates[i],
      )
  }
  self.fixed_annuity_ = 0.0
  // QuantLib's fixed-annuity loop intentionally follows floatSchedule_.
  for i in 1..<float_dates.length() {
    let dcf = @time.DayCounter::year_fraction(
      self.fixed_day_counter_,
      float_dates[i - 1],
      float_dates[i],
    )
    self.fixed_annuity_ += dcf *
      @yield.YieldTermStructure::discount(
        self.yield_curve_.get(),
        float_dates[i],
      )
  }
  self.par_coupon_ = (
      @yield.YieldTermStructure::discount(
        self.yield_curve_.get(),
        fixed_dates[0],
      ) -
      @yield.YieldTermStructure::discount(
        self.yield_curve_.get(),
        fixed_dates[fixed_dates.length() - 1],
      )
    ) /
    self.fixed_annuity_
  if @base.is_null(self.coupon_) {
    self.coupon_ = self.par_coupon_
  }
  self.recovery_value_ = self.recovery_value()
  self.risky_bond_price_ = self.risky_bond_price()
  let mut npv = self.risky_bond_price_ -
    self.coupon_ * self.fixed_annuity_ +
    @yield.YieldTermStructure::discount(self.yield_curve_.get(), fixed_dates[0]) -
    @yield.YieldTermStructure::discount(
      self.yield_curve_.get(),
      fixed_dates[fixed_dates.length() - 1],
    ) +
    self.spread_ * self.float_annuity_
  npv *= self.nominal_
  if !self.fixed_payer_ {
    npv *= -1.0
  }
  self.instrument.set_npv(npv)
}

///|
fn RiskyAssetSwap::recovery_value(self : Self) -> Double raise @base.QlError {
  let dates = self.fixed_schedule_.dates()
  let mut recovery_value = 0.0
  let null_calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let reference_date = @curvebase.TermStructure::reference_date(
    self.default_curve_.get(),
  )
  for i in 1..<dates.length() {
    let mut date = if dates[i - 1] >= reference_date {
      dates[i - 1]
    } else {
      reference_date
    }
    let mut previous_date = date
    while true {
      let discount = @yield.YieldTermStructure::discount(
        self.yield_curve_.get(),
        date,
      )
      let density = @credit_ts.DefaultProbabilityTermStructure::default_density(
        self.default_curve_.get(),
        date,
        extrapolate=true,
      )
      let dcf = @time.DayCounter::year_fraction(
        @curvebase.TermStructure::day_counter(self.default_curve_.get()),
        previous_date,
        date,
      )
      recovery_value += discount * density * dcf
      previous_date = date
      date = @time.Calendar::advance(
        null_calendar,
        previous_date,
        1,
        @time.Days,
        convention=@time.Unadjusted,
      )
      if date >= dates[i] {
        break
      }
    }
  }
  recovery_value * self.recovery_rate_
}

///|
fn RiskyAssetSwap::risky_bond_price(self : Self) -> Double raise @base.QlError {
  let dates = self.fixed_schedule_.dates()
  let mut value = 0.0
  for i in 1..<dates.length() {
    let dcf = @time.DayCounter::year_fraction(
      self.fixed_day_counter_,
      dates[i - 1],
      dates[i],
    )
    value += dcf *
      @yield.YieldTermStructure::discount(self.yield_curve_.get(), dates[i]) *
      @credit_ts.DefaultProbabilityTermStructure::survival_probability(
        self.default_curve_.get(),
        dates[i],
        extrapolate=true,
      )
  }
  value *= self.coupon_
  let last = dates[dates.length() - 1]
  value += @yield.YieldTermStructure::discount(self.yield_curve_.get(), last) *
    @credit_ts.DefaultProbabilityTermStructure::survival_probability(
      self.default_curve_.get(),
      last,
      extrapolate=true,
    )
  value + self.recovery_value_
}

///|
pub impl @observe.Observable for RiskyAssetSwap with fn node(self) {
  self.instrument.node()
}

///|
pub impl @valuation.Instrument for RiskyAssetSwap with fn base(self) {
  self.instrument
}

///|
pub impl @valuation.Instrument for RiskyAssetSwap with fn is_expired(self) raise {
  let dates = self.fixed_schedule_.dates()
  @observe.Event::has_occurred(
    @observe.SimpleEvent::new(dates[dates.length() - 1]),
    ref_date=@curvebase.TermStructure::reference_date(self.yield_curve_.get()),
  )
}

///|
pub impl @valuation.Instrument for RiskyAssetSwap with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
/// Shared protected state for the risky asset-swap bootstrap helper.
pub struct AssetSwapHelperBase {
  helper_base_ : @termstructures.BootstrapHelperBase
  tenor_ : @time.Period
  settlement_days_ : Int32
  calendar_ : @time.Calendar
  fixed_convention_ : @time.BusinessDayConvention
  fixed_period_ : @time.Period
  fixed_day_count_ : @time.DayCounter
  float_convention_ : @time.BusinessDayConvention
  float_period_ : @time.Period
  float_day_count_ : @time.DayCounter
  recovery_rate_ : Double
  yield_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  integration_step_size_ : @time.Period
  mut asset_swap_ : RiskyAssetSwap?
  probability_ : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure]
}

///|
pub struct AssetSwapHelper {
  priv base_ : AssetSwapHelperBase
  priv relative_base_ : @termstructures.RelativeDateBootstrapHelperBase
}

///|
pub fn AssetSwapHelper::new(
  spread : @observe.Handle[&@quotes.Quote],
  tenor : @time.Period,
  settlement_days : Int32,
  calendar : @time.Calendar,
  fixed_period : @time.Period,
  fixed_convention : @time.BusinessDayConvention,
  fixed_day_count : @time.DayCounter,
  float_period : @time.Period,
  float_convention : @time.BusinessDayConvention,
  float_day_count : @time.DayCounter,
  recovery_rate : Double,
  yield_curve : @observe.Handle[&@yield.YieldTermStructure],
  integration_step_size~ : @time.Period = @time.Period::new(0, @time.Days),
) -> Self raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(
    ExistingHandle(spread),
  )
  helper_base.node.register_with(@observe.Observable::node(yield_curve))
  let state = {
    helper_base_: helper_base,
    tenor_: tenor.copy(),
    settlement_days_: settlement_days,
    calendar_: calendar,
    fixed_convention_: fixed_convention,
    fixed_period_: fixed_period.copy(),
    fixed_day_count_: fixed_day_count,
    float_convention_: float_convention,
    float_period_: float_period.copy(),
    float_day_count_: float_day_count,
    recovery_rate_: recovery_rate,
    yield_curve_: yield_curve,
    integration_step_size_: integration_step_size.copy(),
    asset_swap_: None,
    probability_: @observe.Handle::new(@observe.Observable::node),
  }
  let helper = {
    base_: state,
    relative_base_: @termstructures.RelativeDateBootstrapHelperBase::new(
      helper_base,
      () => state.initialize_dates(),
    ),
  }
  helper.base_.initialize_dates()
  helper
}

///|
pub fn AssetSwapHelperBase::initialize_dates(
  self : AssetSwapHelperBase,
) -> Unit raise @base.QlError {
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let earliest = @time.Calendar::advance(
    self.calendar_,
    today,
    self.settlement_days_,
    @time.Days,
  )
  let maturity = @time.Date::add_period(earliest, self.tenor_)
  let latest = @time.Calendar::adjust(
    self.calendar_,
    maturity,
    convention=self.fixed_convention_,
  )
  let fixed_schedule = @schedules.Schedule::new(
    earliest,
    maturity,
    self.fixed_period_,
    self.calendar_,
    self.fixed_convention_,
    self.fixed_convention_,
    @time.Forward,
    false,
  )
  let float_schedule = @schedules.Schedule::new(
    earliest,
    maturity,
    self.float_period_,
    self.calendar_,
    self.float_convention_,
    self.float_convention_,
    @time.Forward,
    false,
  )
  self.helper_base_.set_earliest_date(earliest)
  self.helper_base_.set_latest_date(latest)
  self.asset_swap_ = Some(
    RiskyAssetSwap::new(
      true,
      100.0,
      fixed_schedule,
      float_schedule,
      self.fixed_day_count_,
      self.float_day_count_,
      0.01,
      self.recovery_rate_,
      self.yield_curve_,
      self.probability_,
    ),
  )
}

///|
pub fn AssetSwapHelper::impliedQuote(self : Self) -> Double raise @base.QlError {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  @base.ql_require(
    !self.base_.probability_.empty(),
    "default term structure not set",
  )
  match self.base_.asset_swap_ {
    Some(asset_swap) => {
      @base.ql_wrap(fn() raise {
        @valuation.Instrument::recalculate(asset_swap)
      })
      asset_swap.fairSpread()
    }
    None => @base.ql_fail("asset swap has not been initialized")
  }
}

///|
pub fn AssetSwapHelper::update(self : Self) -> Unit raise @base.QlError {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.base_.helper_base_.node.touch()
}

///|
pub fn AssetSwapHelper::setTermStructure(
  self : Self,
  curve : &@credit_ts.DefaultProbabilityTermStructure?,
) -> Unit raise @base.QlError {
  @termstructures.BootstrapHelper::set_term_structure(
    self.base_,
    match curve {
      Some(value) => Some(value)
      None => None
    },
  )
  self.base_.probability_.link_to(curve, register_as_observer=false)
  let previous_date = self.relative_base_.evaluation_date_
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  // A date roll already rebuilt the swap using the newly linked curve.
  if previous_date == self.relative_base_.evaluation_date_ {
    self.base_.initialize_dates()
  }
}

///|
pub impl @observe.Observable for AssetSwapHelperBase with fn node(self) {
  self.helper_base_.node
}

///|
pub impl @termstructures.BootstrapHelper for AssetSwapHelperBase with fn base(
  self,
) {
  self.helper_base_
}

///|
pub impl @termstructures.BootstrapHelper for AssetSwapHelperBase with fn implied_quote(
  _,
) raise {
  @base.ql_fail("abstract bootstrap helper")
}

///|
pub impl @observe.Observable for AssetSwapHelper with fn node(self) {
  self.base_.helper_base_.node
}

///|
pub impl @termstructures.BootstrapHelper for AssetSwapHelper with fn base(self) {
  self.base_.helper_base_
}

///|
pub impl @termstructures.BootstrapHelper for AssetSwapHelper with fn implied_quote(
  self,
) raise {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for AssetSwapHelper with fn set_term_structure(
  self,
  curve,
) raise {
  match curve {
    None => @base.ql_fail("null term structure given")
    Some(curve) => {
      guard @credit_ts.as_default_probability_term_structure(curve)
        is Some(default_curve) else {
        @base.ql_fail(
          "term structure is not a default-probability term structure",
        )
      }
      self.setTermStructure(Some(default_curve))
    }
  }
}

///|
pub impl @termstructures.BootstrapHelper for AssetSwapHelper with fn update(
  self,
) raise {
  self.update()
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for AssetSwapHelper with fn relative_date_base(
  self,
) {
  self.relative_base_
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for AssetSwapHelper with fn update(
  self,
) raise {
  self.update()
}

///|
