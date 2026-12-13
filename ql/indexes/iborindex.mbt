// Ported from QuantLib v1.44 ql/indexes/iborindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/iborindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007, 2008, 2009 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
/// Shared state for inter-bank-offered-rate indexes. The convention, forwarding
/// handle, and end-of-month flag correspond to protected C++ members and are
/// public for concrete indexes in other packages (K0016).
pub struct IborIndexBase {
  interest_rate_index : InterestRateIndexBase
  convention_ : @time.BusinessDayConvention
  term_structure_ : @observe.Handle[&@yield.YieldTermStructure]
  end_of_month_ : Bool
}

///|
/// Creates the shared state for an Ibor index and observes its forwarding curve.
pub fn IborIndexBase::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> IborIndexBase raise @base.QlError {
  let interest_rate_index = InterestRateIndexBase::new(
    family_name, tenor, settlement_days, currency, fixing_calendar, day_counter,
  )
  interest_rate_index.node.register_with(@observe.Observable::node(forwarding))
  {
    interest_rate_index,
    convention_: convention,
    term_structure_: forwarding,
    end_of_month_: end_of_month,
  }
}

///|
/// An Ibor index, including its settlement, fixing, and forwarding conventions.
pub struct IborIndex {
  ibor_base : IborIndexBase
  clone_as_overnight : Bool
  priv overrides : IborIndexOverrides?
}

///|
/// Optional virtual-method overrides used by concrete IborIndex-derived
/// implementations. Omitted closures keep the standard Ibor behavior.
pub struct IborIndexOverrides {
  value_date : ((@time.Date) -> @time.Date raise @base.QlError)?
  maturity_date : ((@time.Date) -> @time.Date raise @base.QlError)?
  forecast_fixing : ((@time.Date) -> Double raise @base.QlError)?
  clone : ((@observe.Handle[&@yield.YieldTermStructure]) -> IborIndex raise @base.QlError)?
}

///|
pub fn IborIndexOverrides::new(
  value_date? : (@time.Date) -> @time.Date raise @base.QlError,
  maturity_date? : (@time.Date) -> @time.Date raise @base.QlError,
  forecast_fixing? : (@time.Date) -> Double raise @base.QlError,
  clone? : (@observe.Handle[&@yield.YieldTermStructure]) -> IborIndex raise @base.QlError,
) -> IborIndexOverrides {
  { value_date, maturity_date, forecast_fixing, clone, }
}

///|
/// Constructs an Ibor index. An omitted forwarding curve creates an empty handle.
pub fn IborIndex::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> IborIndex raise @base.QlError {
  make_ibor_index(
    family_name,
    tenor,
    settlement_days,
    currency,
    fixing_calendar,
    convention,
    end_of_month,
    day_counter,
    forwarding?,
    false,
  )
}

///|
/// Creates Ibor state while retaining the runtime clone target for base views.
fn make_ibor_index(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
  clone_as_overnight : Bool,
) -> IborIndex raise @base.QlError {
  let forwarding = forwarding.unwrap_or(
    @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
      @observe.Observable::node(curve)
    }),
  )
  {
    ibor_base: IborIndexBase::new(
      family_name, tenor, settlement_days, currency, fixing_calendar, convention,
      end_of_month, day_counter, forwarding,
    ),
    clone_as_overnight,
    overrides: None,
  }
}

///|
/// Returns an index view with the supplied C++ virtual-method overrides.
pub fn IborIndex::with_overrides(
  self : IborIndex,
  overrides : IborIndexOverrides,
) -> IborIndex {
  {
    ibor_base: self.ibor_base,
    clone_as_overnight: self.clone_as_overnight,
    overrides: Some(overrides),
  }
}

///|
/// Returns the Ibor-specific state used by subclasses.
pub fn IborIndex::ibor_base(self : IborIndex) -> IborIndexBase {
  self.ibor_base
}

///|
/// Reports whether this Ibor base view retains an OvernightIndex clone target.
pub fn IborIndex::is_overnight(self : IborIndex) -> Bool {
  self.clone_as_overnight
}

///|
/// Read-only view of an index's forwarding handle. It retains the original
/// handle and its observer setting while preventing callers from relinking it
/// (K0033).
pub struct ForwardingTermStructure {
  priv handle : @observe.Handle[&@yield.YieldTermStructure]
}

///|
/// Reports whether the forwarding handle is empty.
pub fn ForwardingTermStructure::empty(self : ForwardingTermStructure) -> Bool {
  self.handle.empty()
}

///|
/// Returns the linked forwarding curve.
pub fn ForwardingTermStructure::get(
  self : ForwardingTermStructure,
) -> &@yield.YieldTermStructure raise @base.QlError {
  self.handle.get()
}

///|
pub impl @observe.Observable for ForwardingTermStructure with fn node(self) {
  @observe.Observable::node(self.handle)
}

///|
/// Calculates a forecast using the virtual date methods of the supplied index.
/// Derived interest-rate indexes can reuse this protected C++ algorithm while
/// providing their own value-date and maturity-date rules (K0016).
pub fn IborIndexBase::forecast_fixing(
  self : IborIndexBase,
  index : &InterestRateIndex,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  let value_date = InterestRateIndex::value_date(index, fixing_date)
  let end_date = InterestRateIndex::maturity_date(index, value_date)
  let index_base = InterestRateIndex::base(index)
  let time = index_base.day_counter_.year_fraction(value_date, end_date)
  @base.ql_require(
    time > 0.0,
    "\n cannot calculate forward rate between " +
    Show::to_string(value_date) +
    " and " +
    Show::to_string(end_date) +
    ":\n non positive time (" +
    time.to_string() +
    ") using " +
    index_base.day_counter_.name() +
    " daycounter",
  )
  @base.ql_require(
    !self.term_structure_.empty(),
    "null term structure set to this instance of " + index_base.name_,
  )
  let curve = self.term_structure_.get()
  let discount_value = @yield.YieldTermStructure::discount(curve, value_date)
  let discount_end = @yield.YieldTermStructure::discount(curve, end_date)
  (discount_value / discount_end - 1.0) / time
}

///|
/// Returns a read-only view of the forwarding handle.
pub fn IborIndex::forwarding_term_structure(
  self : IborIndex,
) -> ForwardingTermStructure {
  { handle: self.ibor_base.term_structure_, }
}

///|
/// Returns the business-day convention used to calculate maturity dates.
pub fn IborIndex::business_day_convention(
  self : IborIndex,
) -> @time.BusinessDayConvention {
  self.ibor_base.convention_
}

///|
/// Returns whether maturity dates preserve the end of the month.
pub fn IborIndex::end_of_month(self : IborIndex) -> Bool {
  self.ibor_base.end_of_month_
}

///|
/// Returns the maturity date following the index tenor and conventions.
pub fn IborIndex::maturity_date(
  self : IborIndex,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  if self.overrides is Some(overrides) &&
    overrides.maturity_date is Some(maturity_date) {
    return maturity_date(value_date)
  }
  self.ibor_base.interest_rate_index.fixing_calendar_.advance_period(
    value_date,
    self.ibor_base.interest_rate_index.tenor_,
    convention=self.ibor_base.convention_,
    end_of_month=self.ibor_base.end_of_month_,
  )
}

///|
/// Returns the value date using the index's virtual settlement convention.
pub fn IborIndex::value_date(
  self : IborIndex,
  fixing_date : @time.Date,
) -> @time.Date raise @base.QlError {
  if self.overrides is Some(overrides) &&
    overrides.value_date is Some(value_date) {
    return value_date(fixing_date)
  }
  default_index_value_date(self, fixing_date)
}

///|
/// Forecasts a fixing by discounting from its value date to maturity.
pub fn IborIndex::forecast_fixing(
  self : IborIndex,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  if self.overrides is Some(overrides) &&
    overrides.forecast_fixing is Some(forecast_fixing) {
    return forecast_fixing(fixing_date)
  }
  let index : &InterestRateIndex = self
  self.ibor_base.forecast_fixing(index, fixing_date)
}

///|
/// Returns a copy linked to the supplied forwarding curve.
pub fn IborIndex::clone(
  self : IborIndex,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> IborIndex raise @base.QlError {
  if self.overrides is Some(overrides) && overrides.clone is Some(clone) {
    return clone(forwarding)
  }
  let index_base = self.ibor_base.interest_rate_index
  if self.clone_as_overnight {
    let overnight = OvernightIndex::new(
      index_base.family_name_,
      index_base.fixing_days_,
      index_base.currency_,
      index_base.fixing_calendar_,
      index_base.day_counter_,
      forwarding~,
    )
    overnight.index
  } else {
    IborIndex::new(
      index_base.family_name_,
      index_base.tenor_,
      index_base.fixing_days_,
      index_base.currency_,
      index_base.fixing_calendar_,
      self.ibor_base.convention_,
      self.ibor_base.end_of_month_,
      index_base.day_counter_,
      forwarding~,
    )
  }
}

///|
/// An overnight index uses a one-day tenor, Following convention, and no
/// end-of-month adjustment, as in the QuantLib constructor.
pub struct OvernightIndex {
  index : IborIndex
}

///|
/// Constructs an overnight index.
pub fn OvernightIndex::new(
  family_name : String,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  day_counter : @time.DayCounter,
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> OvernightIndex raise @base.QlError {
  {
    index: make_ibor_index(
      family_name,
      @time.Period::new(1, @time.Days),
      settlement_days,
      currency,
      fixing_calendar,
      @time.Following,
      false,
      day_counter,
      forwarding?,
      true,
    ),
  }
}

///|
/// Returns the underlying Ibor state for this overnight index.
pub fn OvernightIndex::ibor_base(self : OvernightIndex) -> IborIndexBase {
  self.index.ibor_base
}

///|
/// Returns the Ibor base view used for APIs whose C++ parameter accepts an
/// IborIndex reference. The view retains overnight clone dispatch.
pub fn OvernightIndex::as_ibor_index(self : OvernightIndex) -> IborIndex {
  self.index
}

///|
/// Recovers an overnight index from an Ibor base view when its dynamic clone
/// target is overnight.
pub fn OvernightIndex::from_ibor_index(index : IborIndex) -> OvernightIndex? {
  if index.clone_as_overnight {
    Some({ index, })
  } else {
    None
  }
}

///|
/// Clones this overnight index with a different forwarding curve.
pub fn OvernightIndex::clone(
  self : OvernightIndex,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> OvernightIndex raise @base.QlError {
  let base = self.index.ibor_base
  let index_base = base.interest_rate_index
  OvernightIndex::new(
    index_base.family_name_,
    index_base.fixing_days_,
    index_base.currency_,
    index_base.fixing_calendar_,
    index_base.day_counter_,
    forwarding~,
  )
}

///|
pub impl InterestRateIndex for IborIndex with fn base(self) {
  self.ibor_base.interest_rate_index
}

///|
pub impl InterestRateIndex for IborIndex with fn as_ibor_index(self) {
  Some(self)
}

///|
pub impl InterestRateIndex for IborIndex with fn maturity_date(self, value_date) raise @base.QlError {
  self.maturity_date(value_date)
}

///|
pub impl InterestRateIndex for IborIndex with fn value_date(self, fixing_date) raise @base.QlError {
  self.value_date(fixing_date)
}

///|
pub impl InterestRateIndex for IborIndex with fn forecast_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  self.forecast_fixing(fixing_date)
}

///|
pub impl @observe.Observable for IborIndex with fn node(self) {
  self.ibor_base.interest_rate_index.node
}

///|
pub impl @curvebase.Index for IborIndex with fn name(self) {
  self.ibor_base.interest_rate_index.name_
}

///|
pub impl @curvebase.Index for IborIndex with fn fixing_calendar(self) {
  self.ibor_base.interest_rate_index.fixing_calendar_
}

///|
pub impl @curvebase.Index for IborIndex with fn is_valid_fixing_date(self, date) raise @base.QlError {
  self.ibor_base.interest_rate_index.fixing_calendar_.is_business_day(date)
}

///|
pub impl @curvebase.Index for IborIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl @observe.Observable for OvernightIndex with fn node(self) {
  self.index.ibor_base.interest_rate_index.node
}

///|
pub impl @curvebase.Index for OvernightIndex with fn name(self) {
  self.index.ibor_base.interest_rate_index.name_
}

///|
pub impl @curvebase.Index for OvernightIndex with fn fixing_calendar(self) {
  self.index.ibor_base.interest_rate_index.fixing_calendar_
}

///|
pub impl @curvebase.Index for OvernightIndex with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  self.index.ibor_base.interest_rate_index.fixing_calendar_.is_business_day(
    date,
  )
}

///|
pub impl @curvebase.Index for OvernightIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl InterestRateIndex for OvernightIndex with fn base(self) {
  self.index.ibor_base.interest_rate_index
}

///|
pub impl InterestRateIndex for OvernightIndex with fn maturity_date(
  self,
  value_date,
) raise @base.QlError {
  self.index.maturity_date(value_date)
}

///|
pub impl InterestRateIndex for OvernightIndex with fn forecast_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  self.index.forecast_fixing(fixing_date)
}

///|
test "InterestRateIndex exposes the original IborIndex through its optional view" {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let original = IborIndex::new(
    "TestIborView",
    @time.Period::new(3, @time.Months),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.ModifiedFollowing,
    false,
    day_counter,
    forwarding~,
  ).with_overrides(IborIndexOverrides::new(forecast_fixing=_ => 0.037))
  let index : &InterestRateIndex = original
  guard InterestRateIndex::as_ibor_index(index) is Some(ibor) else {
    fail("expected an IborIndex view")
  }
  assert_true(physical_equal(ibor, original))
  assert_true(physical_equal(ibor.ibor_base().term_structure_, forwarding))
  assert_eq(ibor.forecast_fixing(@time.Date::new(2024, 7, 2)), 0.037)

  let other : &InterestRateIndex = BMAIndex::new()
  assert_true(InterestRateIndex::as_ibor_index(other) is None)
}

///|
pub impl InterestRateIndex for OvernightIndex with fn as_ibor_index(self) {
  Some(self.index)
}

///|
test "InterestRateIndex exposes the original IborIndex of an OvernightIndex" {
  let overnight = OvernightIndex::new(
    "TestOvernightIborView",
    0,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @daycounters.Actual360::new().to_day_counter(),
  )
  let index : &InterestRateIndex = overnight
  guard InterestRateIndex::as_ibor_index(index) is Some(ibor) else {
    fail("expected an IborIndex view of an OvernightIndex")
  }
  assert_true(physical_equal(ibor, overnight.as_ibor_index()))
}
