// Ported from QuantLib v1.44 ql/termstructures/inflationtermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/inflationtermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon

///|
/// D0262, K0056. Bootstrap curves erase their concrete term-structure type.
let inflation_term_structure_slot : Ref[&InflationTermStructure?] = Ref(None)

///|
let zero_inflation_term_structure_slot : Ref[&ZeroInflationTermStructure?] = Ref(
  None,
)

///|
let yoy_inflation_term_structure_slot : Ref[&YoYInflationTermStructure?] = Ref(
  None,
)

///|
/// Publishes an inflation term structure for type-erased bootstrap callers.
pub fn publish_inflation_term_structure(
  structure : &InflationTermStructure,
) -> Unit {
  inflation_term_structure_slot.val = Some(structure)
}

///|
/// Converts a type-erased term structure to its inflation interface.
pub fn as_inflation_term_structure(
  structure : &@curvebase.TermStructure,
) -> &InflationTermStructure? {
  inflation_term_structure_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = inflation_term_structure_slot.val
  inflation_term_structure_slot.val = None
  result
}

///|
/// Publishes a zero inflation term structure for type-erased bootstrap callers.
pub fn publish_zero_inflation_term_structure(
  structure : &ZeroInflationTermStructure,
) -> Unit {
  zero_inflation_term_structure_slot.val = Some(structure)
}

///|
/// Converts a type-erased term structure to its zero inflation interface.
pub fn as_zero_inflation_term_structure(
  structure : &@curvebase.TermStructure,
) -> &ZeroInflationTermStructure? {
  zero_inflation_term_structure_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = zero_inflation_term_structure_slot.val
  zero_inflation_term_structure_slot.val = None
  result
}

///|
/// Publishes a YoY inflation term structure for type-erased bootstrap callers.
pub fn publish_yoy_inflation_term_structure(
  structure : &YoYInflationTermStructure,
) -> Unit {
  yoy_inflation_term_structure_slot.val = Some(structure)
}

///|
/// Converts a type-erased term structure to its YoY inflation interface.
pub fn as_yoy_inflation_term_structure(
  structure : &@curvebase.TermStructure,
) -> &YoYInflationTermStructure? {
  yoy_inflation_term_structure_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = yoy_inflation_term_structure_slot.val
  yoy_inflation_term_structure_slot.val = None
  result
}

///|
/// Common state and constructors for zero and year-on-year inflation curves (K0016).
/// Zero curves use the default null base rate. YoY curves pass their base rate.
pub struct InflationTermStructureBase {
  priv term_structure : @curvebase.TermStructureBase
  priv mut seasonality_ : &Seasonality?
  priv frequency_ : @time.Frequency
  priv mut base_rate_ : Double
  priv mut base_date_ : @time.Date
}

///|
pub(open) trait InflationTermStructure: @curvebase.TermStructure {
  fn inflation_base(Self) -> InflationTermStructureBase
  fn frequency(Self) -> @time.Frequency = _
  fn base_rate(Self) -> Double raise @base.QlError = _
  fn base_date(Self) -> @time.Date raise @base.QlError = _
  fn seasonality(Self) -> &Seasonality? = _
  fn has_seasonality(Self) -> Bool = _
  fn set_seasonality(Self, &Seasonality?) -> Unit raise @base.QlError = _
}

///|
pub fn InflationTermStructureBase::new(
  base_date : @time.Date,
  frequency : @time.Frequency,
  day_counter? : @time.DayCounter,
  seasonality? : &Seasonality,
  base_rate~ : Double = @base.null(),
) -> InflationTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::new(day_counter?)
  InflationTermStructureBase::initialize(
    term_structure, base_date, frequency, seasonality, base_rate,
  )
}

///|
pub fn InflationTermStructureBase::with_reference_date(
  reference_date : @time.Date,
  base_date : @time.Date,
  frequency : @time.Frequency,
  day_counter? : @time.DayCounter,
  seasonality? : &Seasonality,
  base_rate~ : Double = @base.null(),
) -> InflationTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::with_reference_date(
    reference_date,
    day_counter?,
  )
  InflationTermStructureBase::initialize(
    term_structure, base_date, frequency, seasonality, base_rate,
  )
}

///|
pub fn InflationTermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  base_date : @time.Date,
  frequency : @time.Frequency,
  day_counter? : @time.DayCounter,
  seasonality? : &Seasonality,
  base_rate~ : Double = @base.null(),
) -> InflationTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter?,
  )
  InflationTermStructureBase::initialize(
    term_structure, base_date, frequency, seasonality, base_rate,
  )
}

///|
fn InflationTermStructureBase::initialize(
  term_structure : @curvebase.TermStructureBase,
  base_date : @time.Date,
  frequency : @time.Frequency,
  seasonality : &Seasonality?,
  base_rate : Double,
) -> InflationTermStructureBase raise @base.QlError {
  let state = {
    term_structure,
    seasonality_: seasonality,
    frequency_: frequency,
    base_rate_: base_rate,
    base_date_: base_date,
  }
  if seasonality is Some(model) {
    let curve = InflationConstructionView(state)
    require_consistent_seasonality(model, curve)
  }
  state
}

///|
// Constructor-time consistency sees the base state, following C++ dispatch
// during construction. There is no derived curve horizon at this point.
priv struct InflationConstructionView(InflationTermStructureBase)

///|
impl @observe.Observable for InflationConstructionView with fn node(self) {
  self.0.term_structure.node
}

///|
impl @curvebase.TermStructure for InflationConstructionView with fn base(self) {
  self.0.term_structure
}

///|
impl @curvebase.TermStructure for InflationConstructionView with fn max_date(
  self,
) {
  self.0.base_date_
}

///|
impl InflationTermStructure for InflationConstructionView with fn inflation_base(
  self,
) {
  self.0
}

///|
fn require_consistent_seasonality(
  model : &Seasonality,
  curve : &InflationTermStructure,
) -> Unit raise @base.QlError {
  @base.ql_require(
    model.is_consistent(curve),
    "Seasonality inconsistent with inflation term structure",
  )
}

///|
/// Returns the state used to implement TermStructure on a derived curve.
pub fn InflationTermStructureBase::term_structure(
  self : InflationTermStructureBase,
) -> @curvebase.TermStructureBase {
  self.term_structure
}

///|
/// Sets baseDate_, protected in C++, when the derived curve determines it.
pub fn InflationTermStructureBase::set_base_date(
  self : InflationTermStructureBase,
  base_date : @time.Date,
) -> Unit {
  self.base_date_ = base_date
}

///|
/// Sets baseRate_, protected in C++, when the derived curve determines it.
pub fn InflationTermStructureBase::set_base_rate(
  self : InflationTermStructureBase,
  base_rate : Double,
) -> Unit {
  self.base_rate_ = base_rate
}

///|
impl InflationTermStructure with fn base_date(self) raise @base.QlError {
  self.inflation_base().base_date_
}

///|
impl InflationTermStructure with fn frequency(self) {
  self.inflation_base().frequency_
}

///|
impl InflationTermStructure with fn base_rate(self) raise @base.QlError {
  let rate = self.inflation_base().base_rate_
  @base.ql_require(!@base.is_null(rate), "base rate not available")
  rate
}

///|
impl InflationTermStructure with fn seasonality(self) {
  self.inflation_base().seasonality_
}

///|
impl InflationTermStructure with fn has_seasonality(self) {
  self.inflation_base().seasonality_ is Some(_)
}

///|
impl InflationTermStructure with fn set_seasonality(self, seasonality) raise @base.QlError {
  self.inflation_base().seasonality_ = seasonality
  if seasonality is Some(model) {
    require_consistent_seasonality(model, self)
  }
  @curvebase.TermStructure::update(self)
}

///|
/// Inflation date range check, protected in C++.
pub fn InflationTermStructureBase::check_range_date(
  curve : &InflationTermStructure,
  date : @time.Date,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  let base_date = curve.base_date()
  @base.ql_require(
    date >= base_date,
    "date (\{date}) is before base date (\{base_date})",
  )
  if extrapolate || @curvebase.TermStructure::allows_extrapolation(curve) {
    return
  }
  let max_date = @curvebase.TermStructure::max_date(curve)
  @base.ql_require(
    date <= max_date,
    "date (\{date}) is past max curve date (\{max_date})",
  )
}

///|
/// Inflation time range check, protected in C++.
pub fn InflationTermStructureBase::check_range_time(
  curve : &InflationTermStructure,
  time : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  let base_time = @curvebase.TermStructure::time_from_reference(
    curve,
    curve.base_date(),
  )
  @base.ql_require(time >= base_time, "time (\{time}) is before base date")
  if extrapolate || @curvebase.TermStructure::allows_extrapolation(curve) {
    return
  }
  let max_time = @curvebase.TermStructure::max_time(curve)
  @base.ql_require(
    time <= max_time,
    "time (\{time}) is past max curve time (\{max_time})",
  )
}

///|
pub(open) trait ZeroInflationTermStructure: InflationTermStructure {
  // Protected in C++.
  fn zero_rate_impl(Self, Double) -> Double raise @base.QlError
  fn zero_rate(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn zero_rate_with_lag(
    Self,
    @time.Date,
    @time.Period,
    force_linear_interpolation? : Bool,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn zero_rate_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
}

///|
impl ZeroInflationTermStructure with fn zero_rate(self, date, extrapolate?) raise @base.QlError {
  self.zero_rate_with_lag(date, @time.Period::new(0, @time.Days), extrapolate?)
}

///|
impl ZeroInflationTermStructure with fn zero_rate_with_lag(
  self,
  date,
  observation_lag,
  force_linear_interpolation~ = false,
  extrapolate~ = false,
) raise @base.QlError {
  let fixing_date = inflation_observation_date(date, observation_lag)
  let (start, end) = inflation_period(
    fixing_date,
    InflationTermStructure::frequency(self),
  )
  let rate = if force_linear_interpolation {
    let next_start = end.add_days(1)
    let weight = @time.days_between(start, date) /
      @time.days_between(start, next_start)
    InflationTermStructureBase::check_range_date(self, date, extrapolate)
    let t1 = @curvebase.TermStructure::time_from_reference(self, start)
    let t2 = @curvebase.TermStructure::time_from_reference(self, next_start)
    let z1 = self.zero_rate_impl(t1)
    let z2 = self.zero_rate_impl(t2)
    z1 + (z2 - z1) * weight
  } else {
    InflationTermStructureBase::check_range_date(self, start, extrapolate)
    self.zero_rate_impl(
      @curvebase.TermStructure::time_from_reference(self, start),
    )
  }
  match InflationTermStructure::seasonality(self) {
    Some(model) => model.correct_zero_rate(fixing_date, rate, self)
    None => rate
  }
}

///|
impl ZeroInflationTermStructure with fn zero_rate_time(
  self,
  time,
  extrapolate~ = false,
) raise @base.QlError {
  InflationTermStructureBase::check_range_time(self, time, extrapolate)
  self.zero_rate_impl(time)
}

///|
pub(open) trait YoYInflationTermStructure: InflationTermStructure {
  // Protected in C++.
  fn yoy_rate_impl(Self, Double) -> Double raise @base.QlError
  fn yoy_rate(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn yoy_rate_with_lag(
    Self,
    @time.Date,
    @time.Period,
    force_linear_interpolation? : Bool,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn yoy_rate_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
}

///|
impl YoYInflationTermStructure with fn yoy_rate(self, date, extrapolate?) raise @base.QlError {
  self.yoy_rate_with_lag(date, @time.Period::new(0, @time.Days), extrapolate?)
}

///|
impl YoYInflationTermStructure with fn yoy_rate_with_lag(
  self,
  date,
  observation_lag,
  force_linear_interpolation~ = false,
  extrapolate~ = false,
) raise @base.QlError {
  let fixing_date = inflation_observation_date(date, observation_lag)
  let (start, end) = inflation_period(
    fixing_date,
    InflationTermStructure::frequency(self),
  )
  let rate = if force_linear_interpolation {
    let next_start = end.add_days(1)
    let weight = @time.days_between(start, fixing_date) /
      @time.days_between(start, next_start)
    InflationTermStructureBase::check_range_date(self, date, extrapolate)
    let t1 = @curvebase.TermStructure::time_from_reference(self, start)
    let t2 = @curvebase.TermStructure::time_from_reference(self, next_start)
    let y1 = self.yoy_rate_impl(t1)
    let y2 = self.yoy_rate_impl(t2)
    y1 + (y2 - y1) * weight
  } else {
    InflationTermStructureBase::check_range_date(self, start, extrapolate)
    self.yoy_rate_impl(
      @curvebase.TermStructure::time_from_reference(self, start),
    )
  }
  match InflationTermStructure::seasonality(self) {
    Some(model) => model.correct_yoy_rate(fixing_date, rate, self)
    None => rate
  }
}

///|
impl YoYInflationTermStructure with fn yoy_rate_time(
  self,
  time,
  extrapolate~ = false,
) raise @base.QlError {
  InflationTermStructureBase::check_range_time(self, time, extrapolate)
  self.yoy_rate_impl(time)
}

///|
fn inflation_observation_date(
  date : @time.Date,
  lag : @time.Period,
) -> @time.Date raise @base.QlError {
  let use_lag = if lag.equal_checked(@time.Period::new(-1, @time.Days)) {
    @time.Period::new(0, @time.Days)
  } else {
    lag
  }
  date.sub_period(use_lag)
}

///|
pub fn inflation_period(
  date : @time.Date,
  frequency : @time.Frequency,
) -> (@time.Date, @time.Date) raise @base.QlError {
  let months = match frequency {
    @time.Annual
    | @time.Semiannual
    | @time.EveryFourthMonth
    | @time.Quarterly
    | @time.Bimonthly
    | @time.Monthly => 12 / frequency.to_int()
    _ => @base.ql_fail("Frequency not handled: \{frequency}")
  }
  let month = date.month()
  let first_month = month - (month - 1) % months
  let year = date.year()
  let start = @time.Date::new(year, first_month, 1)
  let end = @time.Date::new(year, first_month + months - 1, 1).end_of_month()
  (start, end)
}

///|
pub fn inflation_year_fraction(
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
  day_counter : @time.DayCounter,
  first_date : @time.Date,
  second_date : @time.Date,
) -> Double raise @base.QlError {
  if index_is_interpolated {
    day_counter.year_fraction(first_date, second_date)
  } else {
    let (first_start, _) = inflation_period(first_date, frequency)
    let (second_start, _) = inflation_period(second_date, frequency)
    day_counter.year_fraction(first_start, second_start)
  }
}
