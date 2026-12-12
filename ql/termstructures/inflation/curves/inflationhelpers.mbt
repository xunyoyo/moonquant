// Ported from QuantLib v1.44 ql/termstructures/inflation/inflationhelpers.hpp.
// Ported from QuantLib v1.44 ql/termstructures/inflation/inflationhelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon
// Copyright (C) 2007 StatPro Italia srl

///|
fn initialize_inflation_helper_pillar(
  base : @termstructures.BootstrapHelperBase,
  start_date : @time.Date,
  maturity : @time.Date,
  observation_lag : @time.Period,
  index : &@inflation.InflationIndex,
  interpolated : Bool,
  pillar : @termstructures.Choice,
  custom_pillar_date : @time.Date,
) -> Unit raise @base.QlError {
  let frequency = index.frequency()
  let (first, last) = @inflation.inflation_period(
    maturity.sub_period(observation_lag),
    frequency,
  )
  base.set_earliest_date(first)
  if !interpolated {
    base.set_latest_date(first)
    return
  }
  let latest = last.add_days(1)
  base.set_latest_date(latest)
  match pillar {
    @termstructures.MaturityDate => base.set_pillar_date(latest)
    @termstructures.LastRelevantDate => {
      // A shared explicit start date keeps adjacent maturities on the same
      // side of the midpoint even when their months have different lengths.
      let weight_date = if @base.is_null(start_date) {
        maturity
      } else {
        start_date
      }
      let (weight_start, weight_end) = @inflation.inflation_period(
        weight_date, frequency,
      )
      let elapsed = weight_date.days_since(weight_start).to_double()
      let length = weight_end.add_days(1).days_since(weight_start).to_double()
      if elapsed / length <= 0.5 {
        base.set_pillar_date(first)
      }
    }
    @termstructures.CustomDate => {
      @base.ql_require(
        custom_pillar_date >= first,
        "pillar date (\{custom_pillar_date}) must be later than or equal to the instrument's earliest date (\{first})",
      )
      @base.ql_require(
        custom_pillar_date <= latest,
        "pillar date (\{custom_pillar_date}) must be before or equal to the instrument's latest relevant date (\{latest})",
      )
      base.set_pillar_date(custom_pillar_date)
    }
  }
  let shift = @time.Period::from_frequency(frequency)
  let availability_lag = index.availability_lag()
  if !observation_lag.sub_checked(shift).greater_equal(availability_lag) {
    @base.ql_require(
      false,
      "inconsistency between swap observation lag \{observation_lag.format_short()}, index period \{shift.format_short()} and index availability \{availability_lag.format_short()}: need (obsLag-index period) >= availLag",
    )
  }
}

///|
fn inflation_helper_start_date(
  start_date : @time.Date,
) -> @time.Date raise @base.QlError {
  if !@base.is_null(start_date) {
    return start_date
  }
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
/// Delegates the base assignment to the shared BootstrapHelper contract.
priv struct InflationBootstrapHelperState {
  base : @termstructures.BootstrapHelperBase
}

///|
impl @observe.Observable for InflationBootstrapHelperState with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for InflationBootstrapHelperState with fn base(
  self,
) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for InflationBootstrapHelperState with fn implied_quote(
  _,
) {
  @base.ql_fail("inflation helper state has no implied quote")
}

///|
/// Shared zero-coupon helper state. Its instrument inputs and curve handle
/// correspond to protected members in QuantLib (K0016).
pub struct ZeroCouponInflationSwapHelperBase {
  helper_base : @termstructures.BootstrapHelperBase
  observation_lag : @time.Period
  start_date : @time.Date
  maturity : @time.Date
  calendar : @time.Calendar
  payment_convention : @time.BusinessDayConvention
  day_counter : @time.DayCounter
  index : @inflation.ZeroInflationIndex
  observation_interpolation : @inflation.InterpolationType
  pillar : @termstructures.Choice
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]
  term_structure_handle : @observe.Handle[
    &@inflation.ZeroInflationTermStructure,
  ]
  priv mut swap_ : @swaps.ZeroCouponInflationSwap?
}

///|
pub fn ZeroCouponInflationSwapHelperBase::new(
  quote : @observe.Handle[&@quotes.Quote],
  observation_lag : @time.Period,
  start_date : @time.Date,
  maturity : @time.Date,
  calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  index : @inflation.ZeroInflationIndex,
  observation_interpolation : @inflation.InterpolationType,
  pillar : @termstructures.Choice,
  custom_pillar_date : @time.Date,
) -> Self raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(
    ExistingHandle(quote),
  )
  let term_structure_handle = @observe.Handle::new(@observe.Observable::node)
  let index = index.clone(term_structure_handle)
  let index_node = @observe.Observable::node(index)
  // Observe fixings, while ignoring notifications from the bootstrap curve.
  ignore(
    index_node.unregister_with(@observe.Observable::node(term_structure_handle)),
  )
  initialize_inflation_helper_pillar(
    helper_base,
    start_date,
    maturity,
    observation_lag,
    index,
    @inflation.CPI::is_interpolated(observation_interpolation),
    pillar,
    custom_pillar_date,
  )
  helper_base.node.register_with(index_node)
  {
    helper_base,
    observation_lag: observation_lag.copy(),
    start_date,
    maturity,
    calendar,
    payment_convention,
    day_counter,
    index,
    observation_interpolation,
    pillar,
    // This deprecated protected handle is unused by QuantLib v1.44.
    nominal_term_structure: @observe.Handle::new(@observe.Observable::node),
    term_structure_handle,
    swap_: None,
  }
}

///|
/// Returns the current instrument for use during derived date initialization.
pub fn ZeroCouponInflationSwapHelperBase::swap(
  self : Self,
) -> @swaps.ZeroCouponInflationSwap raise @base.QlError {
  guard self.swap_ is Some(swap) else {
    @base.ql_fail("zero-coupon inflation swap has not been initialized")
  }
  swap
}

///|
/// Replaces the instrument used by the helper's swap and quote accessors.
pub fn ZeroCouponInflationSwapHelperBase::set_swap(
  self : Self,
  swap : @swaps.ZeroCouponInflationSwap,
) -> Unit {
  self.swap_ = Some(swap)
}

///|
/// Rebuilds the instrument when the evaluation date moves. Protected in C++.
pub fn ZeroCouponInflationSwapHelperBase::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  let swap = @swaps.ZeroCouponInflationSwap::new(
    @swapbase.Payer,
    1.0,
    inflation_helper_start_date(self.start_date),
    self.maturity,
    self.calendar,
    self.payment_convention,
    self.day_counter,
    0.0,
    self.index,
    self.observation_lag,
    self.observation_interpolation,
  )
  // Both payments have the same discount factor, which cancels in the fair rate.
  let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let null_calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let flat = @yield.FlatForward::with_settlement_days_rate(
    0,
    null_calendar,
    0.0,
    self.day_counter,
  )
  discount_curve.link_to(Some(flat))
  let engine = @swapbase.DiscountingSwapEngine::new(discount_curve~)
  @swapbase.set_swap_pricing_engine(swap, engine)
  self.set_swap(swap)
}

///|
/// Gives derived helpers access to the shared zero-coupon helper state.
pub(open) trait ZeroCouponInflationSwapHelperBehavior: @termstructures.RelativeDateBootstrapHelper {
  fn zero_coupon_inflation_swap_helper_base(Self) -> ZeroCouponInflationSwapHelperBase
}

///|
/// Bootstrap helper for a zero-coupon inflation swap.
pub struct ZeroCouponInflationSwapHelper {
  priv state : ZeroCouponInflationSwapHelperBase
  priv relative_base : @termstructures.RelativeDateBootstrapHelperBase
}

///|
/// Uses the evaluation date as the effective date.
pub fn ZeroCouponInflationSwapHelper::new(
  quote : @observe.Handle[&@quotes.Quote],
  observation_lag : @time.Period,
  maturity : @time.Date,
  calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  index : @inflation.ZeroInflationIndex,
  observation_interpolation : @inflation.InterpolationType,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  ZeroCouponInflationSwapHelper::with_start_date(
    quote,
    observation_lag,
    @base.null(),
    maturity,
    calendar,
    payment_convention,
    day_counter,
    index,
    observation_interpolation,
    pillar~,
    custom_pillar_date~,
  )
}

///|
/// Uses the given effective date, or the evaluation date for a null date.
pub fn ZeroCouponInflationSwapHelper::with_start_date(
  quote : @observe.Handle[&@quotes.Quote],
  observation_lag : @time.Period,
  start_date : @time.Date,
  maturity : @time.Date,
  calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  index : @inflation.ZeroInflationIndex,
  observation_interpolation : @inflation.InterpolationType,
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let state = ZeroCouponInflationSwapHelperBase::new(
    quote, observation_lag, start_date, maturity, calendar, payment_convention, day_counter,
    index, observation_interpolation, pillar, custom_pillar_date,
  )
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    state.helper_base,
    () => state.initialize_dates(),
    update_dates=@base.is_null(start_date),
  )
  state.initialize_dates()
  { state, relative_base, }
}

///|
pub fn ZeroCouponInflationSwapHelper::swap(
  self : Self,
) -> @swaps.ZeroCouponInflationSwap raise @base.QlError {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.state.swap()
}

///|
pub fn ZeroCouponInflationSwapHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  let swap = self.swap()
  @valuation.Instrument::deep_update(swap)
  swap.fair_rate()
}

///|
pub fn ZeroCouponInflationSwapHelper::setTermStructure(
  self : Self,
  curve : &@inflation.ZeroInflationTermStructure?,
) -> Unit raise @base.QlError {
  self.state.term_structure_handle.link_to(curve, register_as_observer=false)
  let parent : &@curvebase.TermStructure? = match curve {
    Some(curve) => Some(curve)
    None => None
  }
  @termstructures.BootstrapHelper::set_term_structure(
    InflationBootstrapHelperState::{ base: self.state.helper_base, },
    parent,
  )
}

///|
pub impl @observe.Observable for ZeroCouponInflationSwapHelper with fn node(
  self,
) {
  self.state.helper_base.node
}

///|
pub impl @termstructures.BootstrapHelper for ZeroCouponInflationSwapHelper with fn base(
  self,
) {
  self.state.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for ZeroCouponInflationSwapHelper with fn implied_quote(
  self,
) {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for ZeroCouponInflationSwapHelper with fn set_term_structure(
  self,
  curve,
) {
  match curve {
    Some(curve) => {
      guard @inflation.as_zero_inflation_term_structure(curve)
        is Some(inflation_curve) else {
        @base.ql_fail("term structure is not a zero inflation term structure")
      }
      self.setTermStructure(Some(inflation_curve))
    }
    None => self.setTermStructure(None)
  }
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for ZeroCouponInflationSwapHelper with fn relative_date_base(
  self,
) {
  self.relative_base
}

///|
pub impl ZeroCouponInflationSwapHelperBehavior for ZeroCouponInflationSwapHelper with fn zero_coupon_inflation_swap_helper_base(
  self,
) {
  self.state
}

///|
/// Shared year-on-year helper state. Its instrument inputs and curve handles
/// correspond to protected members in QuantLib (K0016).
pub struct YearOnYearInflationSwapHelperBase {
  helper_base : @termstructures.BootstrapHelperBase
  observation_lag : @time.Period
  start_date : @time.Date
  maturity : @time.Date
  calendar : @time.Calendar
  payment_convention : @time.BusinessDayConvention
  day_counter : @time.DayCounter
  index : @inflation.YoYInflationIndex
  interpolation : @inflation.InterpolationType
  pillar : @termstructures.Choice
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure]
  term_structure_handle : @observe.Handle[&@inflation.YoYInflationTermStructure]
  priv mut swap_ : @swaps.YearOnYearInflationSwap?
}

///|
pub fn YearOnYearInflationSwapHelperBase::new(
  quote : @observe.Handle[&@quotes.Quote],
  observation_lag : @time.Period,
  start_date : @time.Date,
  maturity : @time.Date,
  calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  index : @inflation.YoYInflationIndex,
  interpolation : @inflation.InterpolationType,
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  pillar : @termstructures.Choice,
  custom_pillar_date : @time.Date,
) -> Self raise @base.QlError {
  let helper_base = @termstructures.BootstrapHelperBase::new(
    ExistingHandle(quote),
  )
  let term_structure_handle = @observe.Handle::new(@observe.Observable::node)
  let index = index.clone(term_structure_handle)
  let index_node = @observe.Observable::node(index)
  ignore(
    index_node.unregister_with(@observe.Observable::node(term_structure_handle)),
  )
  initialize_inflation_helper_pillar(
    helper_base,
    start_date,
    maturity,
    observation_lag,
    index,
    @inflation.CPI::is_interpolated(interpolation, index~),
    pillar,
    custom_pillar_date,
  )
  helper_base.node.register_with(index_node)
  helper_base.node.register_with(
    @observe.Observable::node(nominal_term_structure),
  )
  {
    helper_base,
    observation_lag: observation_lag.copy(),
    start_date,
    maturity,
    calendar,
    payment_convention,
    day_counter,
    index,
    interpolation,
    pillar,
    nominal_term_structure,
    term_structure_handle,
    swap_: None,
  }
}

///|
/// Returns the current instrument for use during derived date initialization.
pub fn YearOnYearInflationSwapHelperBase::swap(
  self : Self,
) -> @swaps.YearOnYearInflationSwap raise @base.QlError {
  guard self.swap_ is Some(swap) else {
    @base.ql_fail("year-on-year inflation swap has not been initialized")
  }
  swap
}

///|
/// Replaces the instrument used by the helper's swap and quote accessors.
pub fn YearOnYearInflationSwapHelperBase::set_swap(
  self : Self,
  swap : @swaps.YearOnYearInflationSwap,
) -> Unit {
  self.swap_ = Some(swap)
}

///|
/// Rebuilds the instrument when the evaluation date moves. Protected in C++.
pub fn YearOnYearInflationSwapHelperBase::initialize_dates(
  self : Self,
) -> Unit raise @base.QlError {
  let schedule = @schedules.MakeSchedule::new()
    .from(inflation_helper_start_date(self.start_date))
    .to(self.maturity)
    .with_tenor(@time.Period::new(1, @time.Years))
    .with_convention(@time.Unadjusted)
    .with_calendar(self.calendar)
    .backwards()
    .build()
  let swap = @swaps.YearOnYearInflationSwap::new(
    @swapbase.Payer,
    1.0,
    schedule,
    0.0,
    self.day_counter,
    schedule,
    self.index,
    self.observation_lag,
    self.interpolation,
    0.0,
    self.day_counter,
    self.calendar,
    payment_convention=self.payment_convention,
  )
  let engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=self.nominal_term_structure,
  )
  @swapbase.set_swap_pricing_engine(swap, engine)
  self.set_swap(swap)
}

///|
/// Gives derived helpers access to the shared year-on-year helper state.
pub(open) trait YearOnYearInflationSwapHelperBehavior: @termstructures.RelativeDateBootstrapHelper {
  fn year_on_year_inflation_swap_helper_base(Self) -> YearOnYearInflationSwapHelperBase
}

///|
/// Bootstrap helper for a year-on-year inflation swap.
pub struct YearOnYearInflationSwapHelper {
  priv state : YearOnYearInflationSwapHelperBase
  priv relative_base : @termstructures.RelativeDateBootstrapHelperBase
}

///|
/// Uses the evaluation date as the effective date.
pub fn YearOnYearInflationSwapHelper::new(
  quote : @observe.Handle[&@quotes.Quote],
  observation_lag : @time.Period,
  maturity : @time.Date,
  calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  index : @inflation.YoYInflationIndex,
  interpolation : @inflation.InterpolationType,
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  YearOnYearInflationSwapHelper::with_start_date(
    quote,
    observation_lag,
    @base.null(),
    maturity,
    calendar,
    payment_convention,
    day_counter,
    index,
    interpolation,
    nominal_term_structure,
    pillar~,
    custom_pillar_date~,
  )
}

///|
/// Uses the given effective date, or the evaluation date for a null date.
pub fn YearOnYearInflationSwapHelper::with_start_date(
  quote : @observe.Handle[&@quotes.Quote],
  observation_lag : @time.Period,
  start_date : @time.Date,
  maturity : @time.Date,
  calendar : @time.Calendar,
  payment_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  index : @inflation.YoYInflationIndex,
  interpolation : @inflation.InterpolationType,
  nominal_term_structure : @observe.Handle[&@yield.YieldTermStructure],
  pillar~ : @termstructures.Choice = @termstructures.LastRelevantDate,
  custom_pillar_date~ : @time.Date = @base.null(),
) -> Self raise @base.QlError {
  let state = YearOnYearInflationSwapHelperBase::new(
    quote, observation_lag, start_date, maturity, calendar, payment_convention, day_counter,
    index, interpolation, nominal_term_structure, pillar, custom_pillar_date,
  )
  let relative_base = @termstructures.RelativeDateBootstrapHelperBase::new(
    state.helper_base,
    () => state.initialize_dates(),
    update_dates=@base.is_null(start_date),
  )
  state.initialize_dates()
  { state, relative_base, }
}

///|
pub fn YearOnYearInflationSwapHelper::swap(
  self : Self,
) -> @swaps.YearOnYearInflationSwap raise @base.QlError {
  @termstructures.RelativeDateBootstrapHelper::synchronize_dates(self)
  self.state.swap()
}

///|
pub fn YearOnYearInflationSwapHelper::impliedQuote(
  self : Self,
) -> Double raise @base.QlError {
  let swap = self.swap()
  @valuation.Instrument::deep_update(swap)
  swap.fairRate()
}

///|
pub fn YearOnYearInflationSwapHelper::setTermStructure(
  self : Self,
  curve : &@inflation.YoYInflationTermStructure?,
) -> Unit raise @base.QlError {
  self.state.term_structure_handle.link_to(curve, register_as_observer=false)
  let parent : &@curvebase.TermStructure? = match curve {
    Some(curve) => Some(curve)
    None => None
  }
  @termstructures.BootstrapHelper::set_term_structure(
    InflationBootstrapHelperState::{ base: self.state.helper_base, },
    parent,
  )
}

///|
pub impl @observe.Observable for YearOnYearInflationSwapHelper with fn node(
  self,
) {
  self.state.helper_base.node
}

///|
pub impl @termstructures.BootstrapHelper for YearOnYearInflationSwapHelper with fn base(
  self,
) {
  self.state.helper_base
}

///|
pub impl @termstructures.BootstrapHelper for YearOnYearInflationSwapHelper with fn implied_quote(
  self,
) {
  self.impliedQuote()
}

///|
pub impl @termstructures.BootstrapHelper for YearOnYearInflationSwapHelper with fn set_term_structure(
  self,
  curve,
) {
  match curve {
    Some(curve) => {
      guard @inflation.as_yoy_inflation_term_structure(curve)
        is Some(inflation_curve) else {
        @base.ql_fail(
          "term structure is not a year-on-year inflation term structure",
        )
      }
      self.setTermStructure(Some(inflation_curve))
    }
    None => self.setTermStructure(None)
  }
}

///|
pub impl @termstructures.RelativeDateBootstrapHelper for YearOnYearInflationSwapHelper with fn relative_date_base(
  self,
) {
  self.relative_base
}

///|
pub impl YearOnYearInflationSwapHelperBehavior for YearOnYearInflationSwapHelper with fn year_on_year_inflation_swap_helper_base(
  self,
) {
  self.state
}
