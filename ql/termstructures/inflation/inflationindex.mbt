// Ported from QuantLib v1.44 ql/indexes/inflationindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/inflationindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
/// Interpolation used to observe inflation fixings.
#derive(Eq)
pub(all) enum InterpolationType {
  AsIndex
  Flat
  Linear
}

///|
/// CPI interpolation helpers. `AsIndex` is retained for QuantLib compatibility.
pub struct CPI {}

///|
/// Shared state for inflation index implementations. Protected C++ members
/// are exposed for derived indexes in other packages (K0016).
pub struct InflationIndexBase {
  node : @observe.Node
  reference_date_ : @time.Date
  family_name_ : String
  region_ : @indexes.Region
  revised_ : Bool
  frequency_ : @time.Frequency
  availability_lag_ : @time.Period
  currency_ : @currency.Currency
  priv name_ : String
}

///|
/// Constructs common index state and observes evaluation date and its fixing history.
pub fn InflationIndexBase::new(
  family_name : String,
  region : @indexes.Region,
  revised : Bool,
  frequency : @time.Frequency,
  availability_lag : @time.Period,
  currency : @currency.Currency,
) -> InflationIndexBase raise @base.QlError {
  let name = region.name() + " " + family_name
  let node = @observe.Node::new()
  node.register_with(@observe.Settings::node())
  node.register_with(@curvebase.IndexManager::instance().notifier(name))
  {
    node,
    reference_date_: Default::default(),
    family_name_: family_name,
    region_: region,
    revised_: revised,
    frequency_: frequency,
    availability_lag_: availability_lag.copy(),
    currency_: currency,
    name_: name,
  }
}

///|
/// Base interface for zero and year-on-year inflation indexes.
pub(open) trait InflationIndex: @curvebase.Index {
  fn base(Self) -> InflationIndexBase
  fn node(Self) -> @observe.Node = _
  fn name(Self) -> String = _
  fn fixing_calendar(Self) -> @time.Calendar = _
  fn is_valid_fixing_date(Self, @time.Date) -> Bool raise @base.QlError = _
  fn fixing(Self, @time.Date, forecast_todays_fixing? : Bool) -> Double raise @base.QlError
  fn past_fixing(Self, @time.Date) -> Double raise @base.QlError
  fn add_fixing(Self, @time.Date, Double, force_overwrite? : Bool) -> Unit raise @base.QlError = _
  fn family_name(Self) -> String = _
  fn region(Self) -> @indexes.Region = _
  fn revised(Self) -> Bool = _
  fn frequency(Self) -> @time.Frequency = _
  fn availability_lag(Self) -> @time.Period = _
  fn currency(Self) -> @currency.Currency = _
}

///|
impl InflationIndex with fn node(self) {
  self.base().node
}

///|
impl InflationIndex with fn name(self) {
  self.base().name_
}

///|
impl InflationIndex with fn fixing_calendar(_) {
  @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
}

///|
impl InflationIndex with fn is_valid_fixing_date(_, _) {
  true
}

///|
impl InflationIndex with fn add_fixing(
  self,
  fixing_date,
  fixing,
  force_overwrite~ = false,
) raise @base.QlError {
  let (first, last) = inflation_period(fixing_date, self.frequency())
  let count = last.days_since(first) + 1
  let dates = Array::make(count, first)
  let values = Array::make(count, fixing)
  for i in 0..<count {
    dates[i] = first.add_days(i)
  }
  @curvebase.Index::add_fixings_from_arrays(
    self,
    dates[:],
    values[:],
    force_overwrite~,
  )
}

///|
impl InflationIndex with fn family_name(self) {
  self.base().family_name_
}

///|
impl InflationIndex with fn region(self) {
  self.base().region_
}

///|
impl InflationIndex with fn revised(self) {
  self.base().revised_
}

///|
impl InflationIndex with fn frequency(self) {
  self.base().frequency_
}

///|
impl InflationIndex with fn availability_lag(self) {
  self.base().availability_lag_.copy()
}

///|
impl InflationIndex with fn currency(self) {
  self.base().currency_
}

///|
/// Returns the CPI fixing observed at a date after applying an observation lag.
pub fn CPI::lagged_fixing(
  index : ZeroInflationIndex,
  date : @time.Date,
  observation_lag : @time.Period,
  interpolation_type : InterpolationType,
) -> Double raise @base.QlError {
  let frequency = InflationIndex::frequency(index)
  let lagged_date = date.sub_period(observation_lag)
  match interpolation_type {
    AsIndex | Flat => {
      let (start, _) = inflation_period(lagged_date, frequency)
      @curvebase.Index::fixing(index, start)
    }
    Linear => linear_lagged_fixing(index, date, lagged_date, frequency)
  }
}

///|
/// Returns the year-on-year rate observed at a date after applying an observation lag.
pub fn CPI::lagged_yoy_rate(
  index : YoYInflationIndex,
  date : @time.Date,
  observation_lag : @time.Period,
  interpolation_type : InterpolationType,
) -> Double raise @base.QlError {
  let frequency = InflationIndex::frequency(index)
  match interpolation_type {
    AsIndex => @curvebase.Index::fixing(index, date.sub_period(observation_lag))
    Flat => {
      let (start, _) = inflation_period(
        date.sub_period(observation_lag),
        frequency,
      )
      @curvebase.Index::fixing(index, start)
    }
    Linear =>
      if index.underlying_index() is Some(underlying) &&
        !index.needs_forecast(date) {
        let numerator = CPI::lagged_fixing(
          underlying,
          date,
          observation_lag,
          Linear,
        )
        let denominator = CPI::lagged_fixing(
          underlying,
          date.sub_period(@time.Period::new(1, @time.Years)),
          observation_lag,
          Linear,
        )
        numerator / denominator - 1.0
      } else {
        linear_lagged_fixing(
          index,
          date,
          date.sub_period(observation_lag),
          frequency,
        )
      }
  }
}

///|
fn linear_lagged_fixing(
  index : &@curvebase.Index,
  date : @time.Date,
  lagged_date : @time.Date,
  frequency : @time.Frequency,
) -> Double raise @base.QlError {
  let (start, end) = inflation_period(lagged_date, frequency)
  let (observation_start, observation_end) = inflation_period(date, frequency)
  let first = index.fixing(start)
  if date == observation_start {
    return first
  }
  let next = index.fixing(end.add_days(1))
  first +
  (next - first) *
  @time.days_between(observation_start, date) /
  @time.days_between(observation_start, observation_end.add_days(1))
}

///|
/// Reports whether the selected CPI convention applies linear interpolation.
pub fn CPI::is_interpolated(
  interpolation_type : InterpolationType,
  index? : YoYInflationIndex,
) -> Bool {
  match interpolation_type {
    Linear => true
    Flat => false
    AsIndex =>
      match index {
        Some(index) => index.interpolated()
        None => false
      }
  }
}

///|
/// A zero-coupon inflation index with a forecast curve.
pub struct ZeroInflationIndex {
  inflation_base : InflationIndexBase
  priv zero_inflation_ : @observe.Handle[&ZeroInflationTermStructure]
}

///|
/// Creates a zero inflation index and registers its term structure.
pub fn ZeroInflationIndex::new(
  family_name : String,
  region : @indexes.Region,
  revised : Bool,
  frequency : @time.Frequency,
  availability_lag : @time.Period,
  currency : @currency.Currency,
  term_structure? : @observe.Handle[&ZeroInflationTermStructure],
) -> ZeroInflationIndex raise @base.QlError {
  let inflation_base = InflationIndexBase::new(
    family_name, region, revised, frequency, availability_lag, currency,
  )
  let term_structure = term_structure.unwrap_or(
    @observe.Handle::new(fn(curve : &ZeroInflationTermStructure) {
      @observe.Observable::node(curve)
    }),
  )
  inflation_base.node.register_with(@observe.Observable::node(term_structure))
  { inflation_base, zero_inflation_: term_structure, }
}

///|
pub impl InflationIndex for ZeroInflationIndex with fn base(self) {
  self.inflation_base
}

///|
pub impl @observe.Observable for ZeroInflationIndex with fn node(self) {
  self.inflation_base.node
}

///|
pub impl @curvebase.Index for ZeroInflationIndex with fn is_valid_fixing_date(
  _,
  _,
) {
  true
}

///|
pub impl @curvebase.Index for ZeroInflationIndex with fn fixing_calendar(_) {
  @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
}

///|
pub impl @curvebase.Index for ZeroInflationIndex with fn name(self) {
  self.inflation_base.name_
}

///|
pub impl @curvebase.Index for ZeroInflationIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  InflationIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for ZeroInflationIndex with fn past_fixing(self, date) raise @base.QlError {
  InflationIndex::past_fixing(self, date)
}

///|
pub impl @curvebase.Index for ZeroInflationIndex with fn add_fixing(
  self,
  date,
  fixing,
  force_overwrite~ = false,
) raise @base.QlError {
  InflationIndex::add_fixing(self, date, fixing, force_overwrite~)
}

///|
pub impl InflationIndex for ZeroInflationIndex with fn fixing(
  self,
  fixing_date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  ignore(forecast_todays_fixing)
  if self.needs_forecast(fixing_date) {
    self.forecast_fixing(fixing_date)
  } else {
    let fixing = @curvebase.Index::past_fixing(self, fixing_date)
    @base.ql_require(
      fixing != @base.null(),
      "Missing " +
      InflationIndex::name(self) +
      " fixing for " +
      Show::to_string(
        inflation_period(fixing_date, InflationIndex::frequency(self)).0,
      ),
    )
    fixing
  }
}

///|
pub impl InflationIndex for ZeroInflationIndex with fn past_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  let (start, _) = inflation_period(
    fixing_date,
    InflationIndex::frequency(self),
  )
  @curvebase.Index::time_series(self)[start]
}

///|
/// Returns the last stored fixing period's first date.
pub fn ZeroInflationIndex::last_fixing_date(
  self : ZeroInflationIndex,
) -> @time.Date raise @base.QlError {
  let last = @curvebase.Index::time_series(self).last_date()
  inflation_period(last, InflationIndex::frequency(self)).0
}

///|
/// Reports whether a fixing must be forecast from the inflation curve.
pub fn ZeroInflationIndex::needs_forecast(
  self : ZeroInflationIndex,
  fixing_date : @time.Date,
) -> Bool raise @base.QlError {
  let today = evaluation_date()
  let latest_possible = inflation_period(
    today.sub_period(InflationIndex::availability_lag(self)),
    InflationIndex::frequency(self),
  )
  let (needed, _) = inflation_period(
    fixing_date,
    InflationIndex::frequency(self),
  )
  if needed < latest_possible.0 {
    false
  } else if needed > latest_possible.1 {
    true
  } else {
    @curvebase.Index::time_series(self)[needed] == @base.null()
  }
}

///|
fn ZeroInflationIndex::forecast_fixing(
  self : ZeroInflationIndex,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  let curve = self.zero_inflation_.get()
  let base_date = InflationTermStructure::base_date(curve)
  @base.ql_require(
    !self.needs_forecast(base_date),
    InflationIndex::name(self) +
    " index fixing at base date " +
    Show::to_string(base_date) +
    " is not available",
  )
  let base_fixing = @curvebase.Index::fixing(self, base_date)
  let (first_date, _) = inflation_period(
    fixing_date,
    InflationIndex::frequency(self),
  )
  let zero_rate = curve.zero_rate(first_date)
  let year_fraction = inflation_year_fraction(
    InflationIndex::frequency(self),
    false,
    @curvebase.TermStructure::day_counter(curve),
    base_date,
    first_date,
  )
  if zero_rate <= -1.0 {
    0.0
  } else {
    base_fixing * @core_math.pow(1.0 + zero_rate, year_fraction)
  }
}

///|
/// Returns the forwarding curve handle.
pub fn ZeroInflationIndex::zero_inflation_term_structure(
  self : ZeroInflationIndex,
) -> @observe.Handle[&ZeroInflationTermStructure] {
  self.zero_inflation_
}

///|
/// Clones the index metadata with a new forwarding curve.
pub fn ZeroInflationIndex::clone(
  self : ZeroInflationIndex,
  term_structure : @observe.Handle[&ZeroInflationTermStructure],
) -> ZeroInflationIndex raise @base.QlError {
  ZeroInflationIndex::new(
    InflationIndex::family_name(self),
    InflationIndex::region(self),
    InflationIndex::revised(self),
    InflationIndex::frequency(self),
    InflationIndex::availability_lag(self),
    InflationIndex::currency(self),
    term_structure~,
  )
}

///|
/// A year-on-year inflation index, either quoted directly or derived as a ratio.
pub struct YoYInflationIndex {
  inflation_base : InflationIndexBase
  priv mut interpolated_ : Bool
  priv underlying_index_ : ZeroInflationIndex?
  priv yoy_inflation_ : @observe.Handle[&YoYInflationTermStructure]
}

///|
/// Creates a quoted year-on-year inflation index.
pub fn YoYInflationIndex::new(
  family_name : String,
  region : @indexes.Region,
  revised : Bool,
  frequency : @time.Frequency,
  availability_lag : @time.Period,
  currency : @currency.Currency,
  term_structure? : @observe.Handle[&YoYInflationTermStructure],
) -> YoYInflationIndex raise @base.QlError {
  let inflation_base = InflationIndexBase::new(
    family_name, region, revised, frequency, availability_lag, currency,
  )
  make_yoy_index(inflation_base, None, term_structure?)
}

///|
/// Creates a year-on-year index defined by the ratio of a zero inflation index.
pub fn YoYInflationIndex::from_underlying(
  underlying_index : ZeroInflationIndex,
  term_structure? : @observe.Handle[&YoYInflationTermStructure],
) -> YoYInflationIndex raise @base.QlError {
  let inflation_base = InflationIndexBase::new(
    "YYR_" + InflationIndex::family_name(underlying_index),
    InflationIndex::region(underlying_index),
    InflationIndex::revised(underlying_index),
    InflationIndex::frequency(underlying_index),
    InflationIndex::availability_lag(underlying_index),
    InflationIndex::currency(underlying_index),
  )
  make_yoy_index(inflation_base, Some(underlying_index), term_structure?)
}

///|
fn make_yoy_index(
  inflation_base : InflationIndexBase,
  underlying_index : ZeroInflationIndex?,
  term_structure? : @observe.Handle[&YoYInflationTermStructure],
) -> YoYInflationIndex raise @base.QlError {
  let term_structure = term_structure.unwrap_or(
    @observe.Handle::new(fn(curve : &YoYInflationTermStructure) {
      @observe.Observable::node(curve)
    }),
  )
  inflation_base.node.register_with(@observe.Observable::node(term_structure))
  if underlying_index is Some(index) {
    inflation_base.node.register_with(@observe.Observable::node(index))
  }
  {
    inflation_base,
    interpolated_: false,
    underlying_index_: underlying_index,
    yoy_inflation_: term_structure,
  }
}

///|
pub impl InflationIndex for YoYInflationIndex with fn base(self) {
  self.inflation_base
}

///|
pub impl @observe.Observable for YoYInflationIndex with fn node(self) {
  self.inflation_base.node
}

///|
pub impl @curvebase.Index for YoYInflationIndex with fn is_valid_fixing_date(
  _,
  _,
) {
  true
}

///|
pub impl @curvebase.Index for YoYInflationIndex with fn fixing_calendar(_) {
  @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
}

///|
pub impl @curvebase.Index for YoYInflationIndex with fn name(self) {
  self.inflation_base.name_
}

///|
pub impl @curvebase.Index for YoYInflationIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  InflationIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @curvebase.Index for YoYInflationIndex with fn past_fixing(self, date) raise @base.QlError {
  InflationIndex::past_fixing(self, date)
}

///|
pub impl @curvebase.Index for YoYInflationIndex with fn add_fixing(
  self,
  date,
  fixing,
  force_overwrite~ = false,
) raise @base.QlError {
  InflationIndex::add_fixing(self, date, fixing, force_overwrite~)
}

///|
pub impl InflationIndex for YoYInflationIndex with fn fixing(
  self,
  fixing_date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  ignore(forecast_todays_fixing)
  if self.needs_forecast(fixing_date) {
    self.forecast_fixing(fixing_date)
  } else {
    @curvebase.Index::past_fixing(self, fixing_date)
  }
}

///|
pub impl InflationIndex for YoYInflationIndex with fn past_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  if self.underlying_index() is Some(underlying) {
    let interpolation_type = if self.interpolated() { Linear } else { Flat }
    let fixing = CPI::lagged_fixing(
      underlying,
      fixing_date,
      @time.Period::new(0, @time.Months),
      interpolation_type,
    )
    let previous = CPI::lagged_fixing(
      underlying,
      fixing_date.sub_period(@time.Period::new(1, @time.Years)),
      @time.Period::new(0, @time.Months),
      interpolation_type,
    )
    fixing / previous - 1.0
  } else {
    let (period_start, period_end) = inflation_period(
      fixing_date,
      InflationIndex::frequency(self),
    )
    let series = @curvebase.Index::time_series(self)
    let first = series[period_start]
    @base.ql_require(
      first != @base.null(),
      "Missing " +
      InflationIndex::name(self) +
      " fixing for " +
      Show::to_string(period_start),
    )
    if !self.interpolated() || fixing_date == period_start {
      first
    } else {
      let next_start = period_end.add_days(1)
      let next = series[next_start]
      @base.ql_require(
        next != @base.null(),
        "Missing " +
        InflationIndex::name(self) +
        " fixing for " +
        Show::to_string(next_start),
      )
      first +
      (next - first) *
      @time.days_between(period_start, fixing_date) /
      @time.days_between(period_start, next_start)
    }
  }
}

///|
/// Returns the last available date for this index's own or underlying fixings.
pub fn YoYInflationIndex::last_fixing_date(
  self : YoYInflationIndex,
) -> @time.Date raise @base.QlError {
  if self.underlying_index() is Some(underlying) {
    underlying.last_fixing_date()
  } else {
    let last = @curvebase.Index::time_series(self).last_date()
    inflation_period(last, InflationIndex::frequency(self)).0
  }
}

///|
/// Returns this index's interpolation flag.
pub fn YoYInflationIndex::interpolated(self : YoYInflationIndex) -> Bool {
  self.interpolated_
}

///|
/// Sets interpolated_, protected in QuantLib (K0016).
pub fn YoYInflationIndex::set_interpolated(
  self : YoYInflationIndex,
  value : Bool,
) -> Unit {
  self.interpolated_ = value
}

///|
/// Reports whether this index is ratio-defined.
pub fn YoYInflationIndex::ratio(self : YoYInflationIndex) -> Bool {
  self.underlying_index_ is Some(_)
}

///|
/// Returns the underlying zero inflation index, if this is a ratio index.
pub fn YoYInflationIndex::underlying_index(
  self : YoYInflationIndex,
) -> ZeroInflationIndex? {
  self.underlying_index_
}

///|
/// Returns the forwarding curve handle.
pub fn YoYInflationIndex::yoy_inflation_term_structure(
  self : YoYInflationIndex,
) -> @observe.Handle[&YoYInflationTermStructure] {
  self.yoy_inflation_
}

///|
/// Reports whether a fixing must be forecast from the inflation curve.
pub fn YoYInflationIndex::needs_forecast(
  self : YoYInflationIndex,
  fixing_date : @time.Date,
) -> Bool raise @base.QlError {
  let (period_start, period_end) = inflation_period(
    fixing_date,
    InflationIndex::frequency(self),
  )
  let latest_needed = if !self.interpolated() || fixing_date == period_start {
    period_start
  } else {
    period_end.add_days(1)
  }
  if self.underlying_index() is Some(underlying) {
    underlying.needs_forecast(latest_needed)
  } else {
    let latest_possible = inflation_period(
      evaluation_date().sub_period(InflationIndex::availability_lag(self)),
      InflationIndex::frequency(self),
    )
    if latest_needed < latest_possible.0 {
      false
    } else if latest_needed > latest_possible.1 {
      true
    } else {
      @curvebase.Index::time_series(self)[latest_needed] == @base.null()
    }
  }
}

///|
fn YoYInflationIndex::forecast_fixing(
  self : YoYInflationIndex,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  let date = if self.interpolated() {
    fixing_date
  } else {
    inflation_period(fixing_date, InflationIndex::frequency(self)).0
  }
  self.yoy_inflation_.get().yoy_rate(date)
}

///|
/// Clones the index metadata with a new forwarding curve.
pub fn YoYInflationIndex::clone(
  self : YoYInflationIndex,
  term_structure : @observe.Handle[&YoYInflationTermStructure],
) -> YoYInflationIndex raise @base.QlError {
  if self.underlying_index() is Some(underlying) {
    YoYInflationIndex::from_underlying(underlying, term_structure~)
  } else {
    YoYInflationIndex::new(
      InflationIndex::family_name(self),
      InflationIndex::region(self),
      InflationIndex::revised(self),
      InflationIndex::frequency(self),
      InflationIndex::availability_lag(self),
      InflationIndex::currency(self),
      term_structure~,
    )
  }
}

///|
/// Reports whether the fixing date is forecast relative to the current evaluation date.
fn evaluation_date() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}
