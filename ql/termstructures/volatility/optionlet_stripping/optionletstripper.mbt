// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletstripper.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletstripper.cpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
/// Shared state for stripper implementations (C++ protected members, K0016).
/// Derived types fill the result buffers during `perform_calculations`.
pub struct OptionletStripperBase {
  stripped_optionlet_base : StrippedOptionletBaseBase
  discount : @observe.Handle[&@yield.YieldTermStructure]
  n_strikes : @base.Size
  n_optionlet_tenors : @base.Size
  optionlet_strikes : Array[Array[Double]]
  optionlet_volatilities : Array[Array[Double]]
  optionlet_dates : Array[@time.Date]
  optionlet_times : Array[Double]
  atm_optionlet_rates : Array[Double]
  optionlet_payment_dates : Array[@time.Date]
  optionlet_accrual_periods : Array[Double]
  priv term_vol_surface : @capfloor_vol.CapFloorTermVolSurface
  priv ibor_index : @indexes.IborIndex
  priv optionlet_tenors : Array[@time.Period]
  priv cap_floor_lengths : Array[@time.Period]
  priv volatility_type : @volatility.VolatilityType
  priv displacement : Double
  priv optionlet_frequency : @time.Period?
  priv payment_lag : @base.Natural
  priv overnight_index : @indexes.OvernightIndex?
}

///|
/// Abstract stripper. Derived types supply the inherited lazy calculation.
/// The `_base` methods provide QuantLib's implementations of the virtual
/// accessors in `StrippedOptionletBase` (K0055).
pub(open) trait OptionletStripper: StrippedOptionletBase {
  fn optionlet_stripper_base(Self) -> OptionletStripperBase
  fn optionlet_strikes_checked(Self, @base.Size) -> ArrayView[Double] raise @base.QlError = _
  fn optionlet_strikes_base(Self, @base.Size) -> ArrayView[Double] = _
  fn optionlet_volatilities_base(Self, @base.Size) -> ArrayView[Double] raise @base.QlError = _
  fn optionlet_fixing_dates_base(Self) -> ArrayView[@time.Date] raise @base.QlError = _
  fn optionlet_fixing_times_base(Self) -> ArrayView[Double] raise @base.QlError = _
  fn optionlet_maturities_base(Self) -> @base.Size = _
  fn atm_optionlet_rates_base(Self) -> ArrayView[Double] raise @base.QlError = _
  fn day_counter_base(Self) -> @time.DayCounter = _
  fn calendar_base(Self) -> @time.Calendar = _
  fn settlement_days_checked(Self) -> @base.Natural raise @base.QlError = _
  fn settlement_days_base(Self) -> @base.Natural = _
  fn business_day_convention_base(Self) -> @time.BusinessDayConvention = _
  fn displacement_base(Self) -> Double = _
  fn volatility_type_base(Self) -> @volatility.VolatilityType = _
  fn optionlet_fixing_tenors(Self) -> ArrayView[@time.Period] = _
  fn optionlet_payment_dates(Self) -> ArrayView[@time.Date] raise @base.QlError = _
  fn optionlet_accrual_periods(Self) -> ArrayView[Double] raise @base.QlError = _
  fn term_vol_surface(Self) -> @capfloor_vol.CapFloorTermVolSurface = _
  fn ibor_index(Self) -> @indexes.IborIndex = _
  fn optionlet_frequency(Self) -> @time.Period? = _
  fn payment_lag(Self) -> @base.Natural = _
}

///|
/// Builds the C++ protected base state and registers its market dependencies.
pub fn OptionletStripperBase::new(
  term_vol_surface : @capfloor_vol.CapFloorTermVolSurface,
  ibor_index : @indexes.IborIndex,
  discount? : @observe.Handle[&@yield.YieldTermStructure],
  volatility_type~ : @volatility.VolatilityType = @volatility.ShiftedLognormal,
  displacement~ : Double = 0.0,
  optionlet_frequency? : @time.Period,
  payment_lag~ : @base.Natural = 0U,
) -> OptionletStripperBase raise @base.QlError {
  let strikes = term_vol_surface.strikes()
  if volatility_type == @volatility.Normal {
    @base.ql_require(
      displacement == 0.0,
      "non-null displacement is not allowed with Normal model",
    )
  }
  let overnight_index = @indexes.OvernightIndex::from_ibor_index(ibor_index)
  let is_overnight = overnight_index is Some(_)
  let optionlet_frequency = optionlet_frequency.map(period => period.copy())
  let index_tenor = match optionlet_frequency {
    Some(period) => period
    None => {
      @base.ql_require(
        !is_overnight,
        "an optionlet frequency is required when using an overnight index",
      )
      @indexes.InterestRateIndex::tenor(ibor_index)
    }
  }
  // A nonpositive step cannot advance the tenor loop in optionletstripper.cpp.
  @base.ql_require(index_tenor.length() > 0, "optionlet tenor must be positive")
  let tenors = term_vol_surface.option_tenors()
  let max_tenor = tenors[tenors.length() - 1]
  let first_length = if is_overnight {
    index_tenor
  } else {
    index_tenor.add_checked(index_tenor)
  }
  @base.ql_require(first_length.length() > 0, "cap/floor tenor overflow")
  if !max_tenor.greater_equal(first_length) {
    @base.ql_require(
      false,
      "too short (\{@time.short_period(max_tenor).format()}) capfloor term vol termVolSurface",
    )
  }
  let optionlet_tenors = []
  let cap_floor_lengths = []
  let mut fixing_tenor = index_tenor.copy()
  let mut cap_floor_length = first_length
  while cap_floor_length.less_equal(max_tenor) {
    cap_floor_lengths.push(cap_floor_length)
    optionlet_tenors.push(
      if is_overnight {
        cap_floor_length
      } else {
        fixing_tenor
      },
    )
    fixing_tenor = cap_floor_length
    cap_floor_length = cap_floor_length.add_checked(index_tenor)
  }
  let n_optionlet_tenors = optionlet_tenors.length()
  let n_strikes = strikes.length()
  let stripped_optionlet_base = StrippedOptionletBaseBase::new()
  let discount = match discount {
    Some(handle) => handle
    None => @observe.Handle::new(curve => @observe.Observable::node(curve))
  }
  let node = stripped_optionlet_base.lazy_base.node()
  node.register_with(@observe.Observable::node(term_vol_surface))
  node.register_with(@observe.Observable::node(ibor_index))
  node.register_with(@observe.Observable::node(discount))
  node.register_with(@observe.Settings::node())
  {
    stripped_optionlet_base,
    discount,
    n_strikes,
    n_optionlet_tenors,
    optionlet_strikes: Array::makei(n_optionlet_tenors, _ => strikes.copy()),
    optionlet_volatilities: Array::makei(n_optionlet_tenors, _ => {
      Array::make(n_strikes, 0.0)
    }),
    optionlet_dates: Array::make(n_optionlet_tenors, Default::default()),
    optionlet_times: Array::make(n_optionlet_tenors, 0.0),
    atm_optionlet_rates: Array::make(n_optionlet_tenors, 0.0),
    optionlet_payment_dates: Array::make(n_optionlet_tenors, Default::default()),
    optionlet_accrual_periods: Array::make(n_optionlet_tenors, 0.0),
    term_vol_surface,
    ibor_index,
    optionlet_tenors,
    cap_floor_lengths,
    volatility_type,
    displacement,
    optionlet_frequency,
    payment_lag,
    overnight_index,
  }
}

///|
/// Returns a read-only strike row (K0033) after running the derived calculation.
impl OptionletStripper with fn optionlet_strikes_checked(self, index) {
  // Narrow the inherited calculation's error at the QlError boundary (K0057).
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  let rows = self.optionlet_stripper_base().optionlet_strikes
  @base.ql_require(
    index >= 0 && index < rows.length(),
    "index (\{index}) must be less than optionletStrikes size (\{rows.length()})",
  )
  rows[index].exact_view()
}

///|
impl OptionletStripper with fn optionlet_strikes_base(self, index) {
  // The parent slot cannot raise. See optionletstripper.cpp:110-114 and K0059.
  self.optionlet_strikes_checked(index) catch {
    error => abort(error.message())
  }
}

///|
impl OptionletStripper with fn optionlet_volatilities_base(self, index) {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  let rows = self.optionlet_stripper_base().optionlet_volatilities
  @base.ql_require(
    index >= 0 && index < rows.length(),
    "index (\{index}) must be less than optionletVolatilities size (\{rows.length()})",
  )
  rows[index].exact_view()
}

///|
impl OptionletStripper with fn optionlet_maturities_base(self) {
  self.optionlet_stripper_base().n_optionlet_tenors
}

///|
impl OptionletStripper with fn optionlet_fixing_tenors(self) {
  // Period is mutable. Copy each tenor before giving the caller a view (K0033).
  self.optionlet_stripper_base().optionlet_tenors
  .map(period => period.copy())
  .exact_view()
}

///|
impl OptionletStripper with fn optionlet_fixing_dates_base(self) {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_stripper_base().optionlet_dates.exact_view()
}

///|
impl OptionletStripper with fn optionlet_fixing_times_base(self) {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_stripper_base().optionlet_times.exact_view()
}

///|
impl OptionletStripper with fn optionlet_payment_dates(self) {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_stripper_base().optionlet_payment_dates.exact_view()
}

///|
impl OptionletStripper with fn optionlet_accrual_periods(self) {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_stripper_base().optionlet_accrual_periods.exact_view()
}

///|
impl OptionletStripper with fn atm_optionlet_rates_base(self) {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_stripper_base().atm_optionlet_rates.exact_view()
}

///|
impl OptionletStripper with fn day_counter_base(self) {
  @curvebase.TermStructure::day_counter(
    self.optionlet_stripper_base().term_vol_surface,
  )
}

///|
impl OptionletStripper with fn calendar_base(self) {
  @curvebase.TermStructure::calendar(
    self.optionlet_stripper_base().term_vol_surface,
  )
}

///|
impl OptionletStripper with fn settlement_days_checked(self) {
  @curvebase.TermStructure::settlement_days(
    self.optionlet_stripper_base().term_vol_surface,
  ).reinterpret_as_uint()
}

///|
impl OptionletStripper with fn settlement_days_base(self) {
  // The parent slot cannot raise. See optionletstripper.cpp:170-172 and K0059.
  self.settlement_days_checked() catch {
    error => abort(error.message())
  }
}

///|
impl OptionletStripper with fn business_day_convention_base(self) {
  @volatility.VolatilityTermStructure::business_day_convention(
    self.optionlet_stripper_base().term_vol_surface,
  )
}

///|
impl OptionletStripper with fn term_vol_surface(self) {
  self.optionlet_stripper_base().term_vol_surface
}

///|
impl OptionletStripper with fn ibor_index(self) {
  self.optionlet_stripper_base().ibor_index
}

///|
impl OptionletStripper with fn displacement_base(self) {
  self.optionlet_stripper_base().displacement
}

///|
impl OptionletStripper with fn volatility_type_base(self) {
  self.optionlet_stripper_base().volatility_type
}

///|
impl OptionletStripper with fn optionlet_frequency(self) {
  self.optionlet_stripper_base().optionlet_frequency.map(period => period.copy())
}

///|
impl OptionletStripper with fn payment_lag(self) {
  self.optionlet_stripper_base().payment_lag
}

///|
/// Returns the C++ protected cap/floor tenor grid with independent period copies.
pub fn OptionletStripperBase::cap_floor_lengths(
  self : OptionletStripperBase,
) -> ArrayView[@time.Period] {
  self.cap_floor_lengths.map(period => period.copy()).exact_view()
}

///|
/// C++ protected index classification.
pub fn OptionletStripperBase::is_overnight_index(
  self : OptionletStripperBase,
) -> Bool {
  self.overnight_index is Some(_)
}

///|
/// C++ protected helper for building a spot-starting cap/floor's floating leg.
pub fn OptionletStripperBase::make_cap_floor_leg(
  self : OptionletStripperBase,
  cap_floor_length : @time.Period,
) -> @cashflows.Leg raise @base.QlError {
  let payment_lag = self.payment_lag.reinterpret_as_int()
  if self.overnight_index is Some(index) {
    guard self.optionlet_frequency is Some(frequency) else {
      @base.ql_fail(
        "an optionlet frequency is required when using an overnight index",
      )
    }
    let surface = self.term_vol_surface
    let start_date = @curvebase.TermStructure::reference_date(surface)
    let calendar = @curvebase.TermStructure::calendar(surface)
    let convention = @volatility.VolatilityTermStructure::business_day_convention(
      surface,
    )
    let end_date = calendar.advance_period(
      start_date,
      cap_floor_length,
      convention~,
    )
    let schedule = @schedules.Schedule::new(
      start_date,
      end_date,
      frequency,
      calendar,
      convention,
      convention,
      @time.Forward,
      false,
    )
    return @coupons.OvernightLeg::new(schedule, index)
      .withNotional(1.0)
      .withPaymentCalendar(calendar)
      .withPaymentAdjustment(convention)
      .withPaymentLag(payment_lag)
      .withCouponPricer(@coupons.CompoundingOvernightIndexedCouponPricer::new())
      .build()
  }

  let index = self.ibor_index
  let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  let convention = index.business_day_convention()
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let start_date = index.value_date(calendar.adjust(evaluation_date))
  let end_date = start_date.add_period(cap_floor_length)
  let schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    @indexes.InterestRateIndex::tenor(index),
    calendar,
    convention,
    convention,
    @time.Backward,
    false,
  )
  let leg = @coupons.IborLeg::new(schedule, index)
    .with_notional(1.0)
    .with_payment_day_counter(@indexes.InterestRateIndex::day_counter(index))
    .with_payment_adjustment(convention)
    .with_payment_lag(payment_lag)
    .build()
  // Spot-starting Ibor caps exclude their first, already-fixed caplet.
  if leg.length() <= 1 {
    @base.ql_require(
      false,
      "cap/floor length \{@time.short_period(cap_floor_length).format()} does not contain any optionlets",
    )
  }
  ignore(leg.remove(0))
  leg
}

///|
/// C++ protected helper using a fixed reference date from the term vol surface.
pub fn OptionletStripperBase::constant_optionlet_volatility(
  self : OptionletStripperBase,
  volatility : @observe.Handle[&@quotes.Quote],
) -> @observe.Handle[&@optionlet.OptionletVolatilityStructure] raise @base.QlError {
  let surface = self.term_vol_surface
  let constant = @optionlet.ConstantOptionletVolatility::with_reference_date_quote(
    @curvebase.TermStructure::reference_date(surface),
    @curvebase.TermStructure::calendar(surface),
    @volatility.VolatilityTermStructure::business_day_convention(surface),
    volatility,
    @curvebase.TermStructure::day_counter(surface),
    volatility_type=self.volatility_type,
    displacement=self.displacement,
  )
  let handle : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  handle.link_to(Some(constant))
  handle
}

///|
/// C++ protected quote overload. Ibor uses the quote-based engines'
/// zero-settlement reference date (K0075).
pub fn OptionletStripperBase::make_cap_floor_pricing_engine_with_quote(
  self : OptionletStripperBase,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@quotes.Quote],
) -> &@capfloor_engine.CapFloorEngine raise @base.QlError {
  if self.is_overnight_index() {
    return self.make_cap_floor_pricing_engine(
      discount_curve,
      self.constant_optionlet_volatility(volatility),
    )
  }
  let day_counter = @curvebase.TermStructure::day_counter(self.term_vol_surface)
  match self.volatility_type {
    ShiftedLognormal => {
      let engine : &@capfloor_engine.CapFloorEngine = @capfloor_engine.BlackCapFloorEngine::with_quote(
        discount_curve,
        volatility,
        day_counter~,
        displacement=self.displacement,
      )
      engine
    }
    Normal => {
      let engine : &@capfloor_engine.CapFloorEngine = @capfloor_engine.BachelierCapFloorEngine::with_quote(
        discount_curve,
        volatility,
        day_counter~,
      )
      engine
    }
  }
}

///|
/// C++ protected optionlet volatility structure overload.
pub fn OptionletStripperBase::make_cap_floor_pricing_engine(
  self : OptionletStripperBase,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@optionlet.OptionletVolatilityStructure],
) -> &@capfloor_engine.CapFloorEngine raise @base.QlError {
  match self.volatility_type {
    ShiftedLognormal => {
      let engine : &@capfloor_engine.CapFloorEngine = @capfloor_engine.BlackCapFloorEngine::new(
        discount_curve,
        volatility,
        displacement=self.displacement,
      )
      engine
    }
    Normal => {
      let engine : &@capfloor_engine.CapFloorEngine = @capfloor_engine.BachelierCapFloorEngine::new(
        discount_curve, volatility,
      )
      engine
    }
  }
}
