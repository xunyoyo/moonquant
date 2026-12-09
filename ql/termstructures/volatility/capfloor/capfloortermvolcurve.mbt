// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/capfloortermvolcurve.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/capfloortermvolcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005 StatPro Italia srl

///|
fn check_cap_floor_option_tenors(
  tenors : Array[@time.Period],
) -> Unit raise @base.QlError {
  let zero = @time.Period::new(0, @time.Days)
  if !tenors[0].greater_than(zero) {
    @base.ql_require(
      false,
      "negative first option tenor: \{tenors[0].format_short()}",
    )
  }
  for i in 1..<tenors.length() {
    if !tenors[i].greater_than(tenors[i - 1]) {
      let previous = tenors[i - 1].format_short()
      let current = tenors[i].format_short()
      @base.ql_require(
        false,
        "non increasing option tenor: \{@base.ordinal(i)} is \{previous}, \{@base.ordinal(i + 1)} is \{current}",
      )
    }
  }
}

///|
fn cap_floor_lazy_base(
  base : CapFloorTermVolatilityStructureBase,
) -> @observe.LazyObjectBase raise @base.QlError {
  let lazy_base = @observe.LazyObjectBase::new()
  lazy_base.node().register_with(base.volatility_base().term_structure().node)
  lazy_base
}

///|
fn cap_floor_volatility_date(
  structure : &CapFloorTermVolatilityStructure,
  date : @time.Date,
  strike : Double,
  extrapolate : Bool,
  checked_max_date : () -> @time.Date raise @base.QlError,
) -> Double raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(structure)
  @base.ql_require(
    date >= reference_date,
    "date (\{date}) before reference date (\{reference_date})",
  )
  // QuantLib's maxDate() can fail while calculating from market quotes.
  // Use the checked path so a date query preserves that error.
  if !extrapolate && !@curvebase.TermStructure::allows_extrapolation(structure) {
    let max_date = checked_max_date()
    @base.ql_require(
      date <= max_date,
      "date (\{date}) is past max curve date (\{max_date})",
    )
  }
  let time = @curvebase.TermStructure::time_from_reference(structure, date)
  structure.volatility_time(time, strike, extrapolate~)
}

///|
/// At-the-money cap/floor volatilities interpolated over option time.
pub struct CapFloorTermVolCurve {
  priv base_ : CapFloorTermVolatilityStructureBase
  priv lazy_ : @observe.LazyObjectBase
  priv option_tenors_ : Array[@time.Period]
  priv mut option_dates_ : Array[@time.Date]
  priv mut option_times_ : Array[Double]
  priv mut max_date_fallback_ : @time.Date
  priv vol_handles_ : Array[@observe.Handle[&@quotes.Quote]]
  priv mut interpolation_ : @interpolations.Interpolation
  priv mut option_reference_date_ : @time.Date?
}

///|
fn CapFloorTermVolCurve::validate_inputs(
  option_tenors : Array[@time.Period],
  volatility_count : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(!option_tenors.is_empty(), "empty option tenor vector")
  @base.ql_require(
    option_tenors.length() == volatility_count,
    "mismatch between number of option tenors (" +
    option_tenors.length().to_string() +
    ") and number of volatilities (" +
    volatility_count.to_string() +
    ")",
  )
  check_cap_floor_option_tenors(option_tenors)
}

///|
fn CapFloorTermVolCurve::from_data(
  base : CapFloorTermVolatilityStructureBase,
  option_tenors : Array[@time.Period],
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  vols : Array[Double],
  observe_quotes : Bool,
) -> CapFloorTermVolCurve raise @base.QlError {
  CapFloorTermVolCurve::validate_inputs(option_tenors, vols.length())
  let lazy_ = cap_floor_lazy_base(base)
  let curve = {
    base_: base,
    lazy_,
    option_tenors_: option_tenors.map(tenor => tenor.copy()),
    option_dates_: [],
    option_times_: [],
    max_date_fallback_: @time.Date::min_date(),
    vol_handles_: vol_handles.copy(),
    interpolation_: @interpolations.Interpolation::new(),
    option_reference_date_: None,
  }
  curve.refresh_option_dates_and_times()
  curve.max_date_fallback_ = curve.option_dates_[curve.option_dates_.length() -
    1]
  if observe_quotes {
    for handle in curve.vol_handles_ {
      lazy_.node().register_with(@observe.Observable::node(handle))
    }
  }
  curve.interpolation_ = make_cap_floor_cubic(curve.option_times_, vols)
  curve
}

///|
fn CapFloorTermVolCurve::refresh_option_dates_and_times(
  self : CapFloorTermVolCurve,
) -> Unit raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(self)
  if self.option_reference_date_ == Some(reference_date) {
    return
  }
  let dates = Array::make(self.option_tenors_.length(), @time.Date::min_date())
  let times = Array::make(self.option_tenors_.length(), 0.0)
  for i in 0..<self.option_tenors_.length() {
    dates[i] = @volatility.VolatilityTermStructure::option_date_from_tenor(
      self,
      self.option_tenors_[i],
    )
    times[i] = @curvebase.TermStructure::time_from_reference(self, dates[i])
  }
  self.option_dates_ = dates
  self.option_times_ = times
  self.max_date_fallback_ = dates[dates.length() - 1]
  self.option_reference_date_ = Some(reference_date)
}

///|
/// Creates a curve with a fixed reference date and quote handles.
pub fn CapFloorTermVolCurve::with_reference_date_handles(
  settlement_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  volatilities : Array[@observe.Handle[&@quotes.Quote]],
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolCurve raise @base.QlError {
  CapFloorTermVolCurve::from_data(
    CapFloorTermVolatilityStructureBase::with_reference_date(
      settlement_date,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    volatilities,
    Array::make(volatilities.length(), 0.0),
    true,
  )
}

///|
/// Creates a moving-reference-date curve with quote handles.
pub fn CapFloorTermVolCurve::with_settlement_days_handles(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  volatilities : Array[@observe.Handle[&@quotes.Quote]],
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolCurve raise @base.QlError {
  CapFloorTermVolCurve::from_data(
    CapFloorTermVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    volatilities,
    Array::make(volatilities.length(), 0.0),
    true,
  )
}

///|
/// Creates a curve with a fixed reference date and fixed volatility values.
pub fn CapFloorTermVolCurve::with_reference_date_volatilities(
  settlement_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  volatilities : Array[Double],
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolCurve raise @base.QlError {
  CapFloorTermVolCurve::from_data(
    CapFloorTermVolatilityStructureBase::with_reference_date(
      settlement_date,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    volatilities.map(value => @quotes.make_quote_handle(value)),
    volatilities.copy(),
    false,
  )
}

///|
/// Creates a moving-reference-date curve with fixed volatility values.
pub fn CapFloorTermVolCurve::with_settlement_days_volatilities(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  volatilities : Array[Double],
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolCurve raise @base.QlError {
  CapFloorTermVolCurve::from_data(
    CapFloorTermVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    volatilities.map(value => @quotes.make_quote_handle(value)),
    volatilities.copy(),
    false,
  )
}

///|
/// Returns the last option date, refreshing a moving reference date if needed.
pub fn CapFloorTermVolCurve::max_date_checked(
  self : CapFloorTermVolCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  @volatility.VolatilityTermStructure::option_date_from_tenor(
    self,
    self.option_tenors_[self.option_tenors_.length() - 1],
  )
}

///|
pub impl @curvebase.TermStructure for CapFloorTermVolCurve with fn max_date(
  self,
) {
  // The non-raising trait slot uses the last available grid date (K0054).
  self.max_date_checked() catch {
    _ => self.max_date_fallback_
  }
}

///|
pub impl @curvebase.TermStructure for CapFloorTermVolCurve with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(self, self.max_date_checked())
}

///|
pub impl @curvebase.TermStructure for CapFloorTermVolCurve with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @observe.Observable for CapFloorTermVolCurve with fn node(self) {
  self.lazy_.node()
}

///|
pub impl @volatility.VolatilityTermStructure for CapFloorTermVolCurve with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for CapFloorTermVolCurve with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for CapFloorTermVolCurve with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub impl CapFloorTermVolatilityStructure for CapFloorTermVolCurve with fn cap_floor_base(
  self,
) {
  self.base_
}

///|
pub impl CapFloorTermVolatilityStructure for CapFloorTermVolCurve with fn volatility_date(
  self,
  date,
  strike,
  extrapolate?,
) raise @base.QlError {
  cap_floor_volatility_date(self, date, strike, extrapolate.unwrap_or(false), () => {
    self.max_date_checked()
  })
}

///|
pub impl CapFloorTermVolatilityStructure for CapFloorTermVolCurve with fn volatility_impl(
  self,
  length,
  _,
) raise @base.QlError {
  self.ensure_calculated()
  self.interpolation_.call(length, allow_extrapolation=true)
}

///|
fn CapFloorTermVolCurve::ensure_calculated(
  self : CapFloorTermVolCurve,
) -> Unit raise @base.QlError {
  self.refresh_option_dates_and_times()
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
/// Refreshes quote values and rebuilds the natural cubic spline.
pub fn CapFloorTermVolCurve::perform_calculations(
  self : CapFloorTermVolCurve,
) -> Unit raise @base.QlError {
  self.refresh_option_dates_and_times()
  let vols = self.vol_handles_.map(handle => @quotes.Quote::value(handle.get()))
  self.interpolation_ = make_cap_floor_cubic(self.option_times_, vols)
}

///|
/// Invalidates the cached interpolation and updates the term-structure node.
pub fn CapFloorTermVolCurve::update(self : CapFloorTermVolCurve) -> Unit {
  self.base_.volatility_base().term_structure().update()
  self.lazy_.update()
}

///|
pub impl @curvebase.TermStructure for CapFloorTermVolCurve with fn update(self) {
  self.update()
}

///|
pub impl @observe.LazyObjectBehavior for CapFloorTermVolCurve with fn base(self) {
  self.lazy_
}

///|
pub impl @observe.LazyObjectBehavior for CapFloorTermVolCurve with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for CapFloorTermVolCurve with fn update(
  self,
) {
  self.update()
}

///|
fn make_cap_floor_cubic(
  x : Array[Double],
  y : Array[Double],
) -> @interpolations.Interpolation raise @base.QlError {
  @interpolations.CubicInterpolation::new(
    x,
    y,
    approximation=@interpolations.Spline,
    monotonic=false,
    left_condition=@interpolations.SecondDerivative,
    left_condition_value=0.0,
    right_condition=@interpolations.SecondDerivative,
    right_condition_value=0.0,
  )
}

///|
/// Returns a copy of the option tenors.
pub fn CapFloorTermVolCurve::option_tenors(
  self : CapFloorTermVolCurve,
) -> Array[@time.Period] {
  self.option_tenors_.map(tenor => tenor.copy())
}

///|
/// Returns a copy of the option dates.
pub fn CapFloorTermVolCurve::option_dates(
  self : CapFloorTermVolCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  self.option_dates_.copy()
}

///|
/// Returns a copy of the option times.
pub fn CapFloorTermVolCurve::option_times(
  self : CapFloorTermVolCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  self.option_times_.copy()
}
