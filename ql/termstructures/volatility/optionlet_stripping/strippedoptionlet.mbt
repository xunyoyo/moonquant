// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionlet.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionlet.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers
// Copyright (C) 2015 Michael von den Driesch

///|
/// Optionlet volatility rows backed by market quotes.
pub struct StrippedOptionlet {
  priv base_ : StrippedOptionletBaseBase
  priv calendar_ : @time.Calendar
  priv settlement_days_ : UInt32
  priv business_day_convention_ : @time.BusinessDayConvention
  priv day_counter_ : @time.DayCounter
  priv ibor_index_ : @indexes.IborIndex
  priv volatility_type_ : @volatility.VolatilityType
  priv displacement_ : Double
  priv optionlet_dates_ : Array[@time.Date]
  priv optionlet_times_ : Array[Double]
  priv optionlet_atm_rates_ : Array[Double]
  priv optionlet_strikes_ : Array[Array[Double]]
  priv optionlet_volatility_quotes_ : Array[
    Array[@observe.Handle[&@quotes.Quote]],
  ]
  priv optionlet_volatilities_ : Array[Array[Double]]
}

///|
/// Constructs a stripped optionlet source with one shared strike grid.
pub fn StrippedOptionlet::new(
  settlement_days : UInt32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  ibor_index : @indexes.IborIndex,
  optionlet_dates : Array[@time.Date],
  strikes : Array[Double],
  volatility_quotes : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> StrippedOptionlet raise @base.QlError {
  let row_strikes = Array::make(optionlet_dates.length(), strikes.copy())
  StrippedOptionlet::with_strikes(
    settlement_days,
    calendar,
    business_day_convention,
    ibor_index,
    optionlet_dates,
    row_strikes,
    volatility_quotes,
    day_counter,
    volatility_type?,
    displacement?,
  )
}

///|
/// Constructs a stripped optionlet source with a strike grid per date.
pub fn StrippedOptionlet::with_strikes(
  settlement_days : UInt32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  ibor_index : @indexes.IborIndex,
  optionlet_dates : Array[@time.Date],
  strikes : Array[Array[Double]],
  volatility_quotes : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> StrippedOptionlet raise @base.QlError {
  @observe.Settings::anchor_evaluation_date()
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date was not set")
  }
  let count = optionlet_dates.length()
  let optionlet_dates_copy = optionlet_dates.copy()
  let strikes = strikes.map(fn(row) { row.copy() })
  let volatility_quotes = volatility_quotes.map(fn(row) { row.copy() })
  let optionlet_times = Array::make(count, 0.0)
  let optionlet_atm_rates = Array::make(count, 0.0)
  let optionlet_volatilities : Array[Array[Double]] = Array::make(count, [])
  let result = StrippedOptionlet::{
    base_: StrippedOptionletBaseBase::new(),
    calendar_: calendar,
    settlement_days_: settlement_days,
    business_day_convention_: business_day_convention,
    day_counter_: day_counter,
    ibor_index_: ibor_index,
    volatility_type_: volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement_: displacement.unwrap_or(0.0),
    optionlet_dates_: optionlet_dates_copy,
    optionlet_times_: optionlet_times,
    optionlet_atm_rates_: optionlet_atm_rates,
    optionlet_strikes_: strikes,
    optionlet_volatility_quotes_: volatility_quotes,
    optionlet_volatilities_: optionlet_volatilities,
  }
  result.check_inputs(evaluation_date)
  for i in 0..<count {
    result.optionlet_volatilities_[i] = Array::make(
      result.optionlet_strikes_[i].length(),
      0.0,
    )
  }
  result.base_.lazy_base.node().register_with(@observe.Settings::node())
  for row in result.optionlet_volatility_quotes_ {
    for quote in row {
      result.base_.lazy_base
      .node()
      .register_with(@observe.Observable::node(quote))
    }
  }
  let reference_date = calendar.advance(
    evaluation_date,
    settlement_days.reinterpret_as_int(),
    @time.Days,
  )
  for i in 0..<count {
    result.optionlet_times_[i] = day_counter.year_fraction(
      reference_date,
      result.optionlet_dates_[i],
    )
  }
  result
}

///|
fn StrippedOptionlet::check_inputs(
  self : StrippedOptionlet,
  evaluation_date : @time.Date,
) -> Unit raise @base.QlError {
  let count = self.optionlet_dates_.length()
  @base.ql_require(count > 0, "empty optionlet tenor vector")
  @base.ql_require(
    count == self.optionlet_volatility_quotes_.length(),
    "mismatch between number of option tenors and number of volatility rows",
  )
  @base.ql_require(
    self.optionlet_dates_[0] > evaluation_date,
    "first option date is in the past",
  )
  for i in 1..<count {
    @base.ql_require(
      self.optionlet_dates_[i] > self.optionlet_dates_[i - 1],
      "non increasing option dates",
    )
  }
  @base.ql_require(
    count == self.optionlet_strikes_.length(),
    "mismatch between number of option tenors and number of strikes",
  )
  for i in 0..<count {
    let row_strikes = self.optionlet_strikes_[i]
    let row_quotes = self.optionlet_volatility_quotes_[i]
    @base.ql_require(
      row_strikes.length() == row_quotes.length(),
      "mismatch between number of strikes and vol quotes at option date",
    )
    for j in 1..<row_strikes.length() {
      @base.ql_require(
        row_strikes[j - 1] < row_strikes[j],
        "non increasing strikes at option date " + i.to_string(),
      )
    }
  }
}

///|
pub fn StrippedOptionlet::optionlet_strikes(
  self : StrippedOptionlet,
  index : Int32,
) -> ArrayView[Double] {
  self.optionlet_strikes_checked(index) catch {
    error => abort(error.message())
  }
}

///|
/// Returns the strike row or raises when the optionlet index is out of range.
pub fn StrippedOptionlet::optionlet_strikes_checked(
  self : StrippedOptionlet,
  index : Int32,
) -> ArrayView[Double] raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.optionlet_strikes_.length(),
    "optionlet strike index out of bounds",
  )
  self.optionlet_strikes_[index].exact_view()
}

///|
pub fn StrippedOptionlet::optionlet_volatilities(
  self : StrippedOptionlet,
  index : Int32,
) -> ArrayView[Double] raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  @base.ql_require(
    index >= 0 && index < self.optionlet_volatilities_.length(),
    "optionlet volatility index out of bounds",
  )
  self.optionlet_volatilities_[index].exact_view()
}

///|
pub fn StrippedOptionlet::optionlet_fixing_dates(
  self : StrippedOptionlet,
) -> ArrayView[@time.Date] raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_dates_.exact_view()
}

///|
pub fn StrippedOptionlet::optionlet_fixing_times(
  self : StrippedOptionlet,
) -> ArrayView[Double] raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  self.optionlet_times_.exact_view()
}

///|
pub fn StrippedOptionlet::optionlet_maturities(
  self : StrippedOptionlet,
) -> Int32 {
  self.optionlet_dates_.length()
}

///|
pub fn StrippedOptionlet::atm_optionlet_rates(
  self : StrippedOptionlet,
) -> ArrayView[Double] raise @base.QlError {
  @base.ql_wrap(fn() raise { @observe.LazyObjectBehavior::calculate(self) })
  for i in 0..<self.optionlet_dates_.length() {
    self.optionlet_atm_rates_[i] = @indexes.InterestRateIndex::fixing(
      self.ibor_index_,
      self.optionlet_dates_[i],
      forecast_todays_fixing=true,
    )
  }
  self.optionlet_atm_rates_.exact_view()
}

///|
pub fn StrippedOptionlet::day_counter(
  self : StrippedOptionlet,
) -> @time.DayCounter {
  self.day_counter_
}

///|
pub fn StrippedOptionlet::calendar(self : StrippedOptionlet) -> @time.Calendar {
  self.calendar_
}

///|
pub fn StrippedOptionlet::settlement_days(self : StrippedOptionlet) -> UInt32 {
  StrippedOptionletBase::settlement_days(self)
}

///|
pub fn StrippedOptionlet::business_day_convention(
  self : StrippedOptionlet,
) -> @time.BusinessDayConvention {
  self.business_day_convention_
}

///|
pub fn StrippedOptionlet::volatility_type(
  self : StrippedOptionlet,
) -> @volatility.VolatilityType {
  self.volatility_type_
}

///|
pub fn StrippedOptionlet::displacement(self : StrippedOptionlet) -> Double {
  self.displacement_
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn stripped_optionlet_base(
  self,
) {
  self.base_
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn checked_optionlet_strikes(
  self,
  index,
) {
  self.optionlet_strikes_checked(index)
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn optionlet_volatilities(
  self,
  index,
) raise @base.QlError {
  self.optionlet_volatilities(index)
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn optionlet_fixing_dates(
  self,
) raise @base.QlError {
  self.optionlet_fixing_dates()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn optionlet_fixing_times(
  self,
) raise @base.QlError {
  self.optionlet_fixing_times()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn optionlet_maturities(
  self,
) {
  self.optionlet_maturities()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn atm_optionlet_rates(
  self,
) raise @base.QlError {
  self.atm_optionlet_rates()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn day_counter(self) {
  self.day_counter()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn calendar(self) {
  self.calendar()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn checked_settlement_days(
  self,
) {
  self.settlement_days_
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn business_day_convention(
  self,
) {
  self.business_day_convention()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
pub impl StrippedOptionletBase for StrippedOptionlet with fn displacement(self) {
  self.displacement()
}

///|
pub impl @observe.Observable for StrippedOptionlet with fn node(self) {
  self.base_.lazy_base.node()
}

///|
pub impl @observe.LazyObjectBehavior for StrippedOptionlet with fn base(self) {
  self.base_.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for StrippedOptionlet with fn perform_calculations(
  self,
) raise {
  for i in 0..<self.optionlet_dates_.length() {
    for j in 0..<self.optionlet_volatility_quotes_[i].length() {
      self.optionlet_volatilities_[i][j] = @quotes.Quote::value(
        self.optionlet_volatility_quotes_[i][j].get(),
      )
    }
  }
}
