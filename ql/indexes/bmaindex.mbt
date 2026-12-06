// Ported from QuantLib v1.44 ql/indexes/bmaindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/bmaindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Roland Lichters

///|
/// Weekly Bond Market Association index, usually fixed on Wednesdays.
pub struct BMAIndex {
  priv base : InterestRateIndexBase
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn BMAIndex::new(
  forwarding? : @observe.Handle[&@yield.YieldTermStructure],
) -> BMAIndex raise @base.QlError {
  let base = InterestRateIndexBase::new(
    "BMA",
    @time.Period::new(1, @time.Weeks),
    1,
    @currencies.usd_currency(),
    @time.Calendar::new(
      implementation=Some(@calendars.UnitedStates::new(market=GovernmentBond)),
    ),
    @daycounters.ActualActual::new(ISDA).to_day_counter(),
  )
  let term_structure = forwarding.unwrap_or(
    @observe.Handle::new(curve => @observe.Observable::node(curve)),
  )
  base.node.register_with(@observe.Observable::node(term_structure))
  { base, term_structure, }
}

///|
fn bma_previous_wednesday(date : @time.Date) -> @time.Date raise @base.QlError {
  date.sub_days((date.weekday().to_int() + 3) % 7)
}

///|
pub fn BMAIndex::is_valid_fixing_date(
  self : BMAIndex,
  date : @time.Date,
) -> Bool raise @base.QlError {
  let calendar = self.base.fixing_calendar_
  for day = bma_previous_wednesday(date); day < date; day = day.add_days(1) {
    if calendar.is_business_day(day) {
      return false
    }
  }
  calendar.is_business_day(date)
}

///|
pub fn BMAIndex::forwarding_term_structure(
  self : BMAIndex,
) -> ForwardingTermStructure {
  { handle: self.term_structure, }
}

///|
pub fn BMAIndex::maturity_date(
  self : BMAIndex,
  value_date : @time.Date,
) -> @time.Date raise @base.QlError {
  let calendar = self.base.fixing_calendar_
  let fixing_date = calendar.advance(value_date, -1, @time.Days)
  let next_wednesday = bma_previous_wednesday(fixing_date.add_days(7))
  calendar.advance(next_wednesday, 1, @time.Days)
}

///|
pub fn BMAIndex::fixing_schedule(
  self : BMAIndex,
  start : @time.Date,
  end : @time.Date,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(bma_previous_wednesday(start))
  .to(bma_previous_wednesday(end.add_days(7)))
  .with_frequency(@time.Weekly)
  .with_calendar(self.base.fixing_calendar_)
  .with_convention(@time.Following)
  .forwards()
  .build()
}

///|
pub impl @observe.Observable for BMAIndex with fn node(self) {
  self.base.node
}

///|
pub impl @curvebase.Index for BMAIndex with fn name(self) {
  self.base.name_
}

///|
pub impl @curvebase.Index for BMAIndex with fn fixing_calendar(self) {
  self.base.fixing_calendar_
}

///|
pub impl @curvebase.Index for BMAIndex with fn is_valid_fixing_date(self, date) raise @base.QlError {
  self.is_valid_fixing_date(date)
}

///|
pub impl @curvebase.Index for BMAIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
pub impl InterestRateIndex for BMAIndex with fn base(self) {
  self.base
}

///|
pub impl InterestRateIndex for BMAIndex with fn maturity_date(self, value_date) raise @base.QlError {
  self.maturity_date(value_date)
}

///|
// Protected in QuantLib. The interest-rate index trait calls it for forecasts.
pub impl InterestRateIndex for BMAIndex with fn forecast_fixing(
  self,
  fixing_date,
) raise @base.QlError {
  @base.ql_require(
    !self.term_structure.empty(),
    "null term structure set to this instance of " + self.base.name_,
  )
  let start = self.base.fixing_calendar_.advance(fixing_date, 1, @time.Days)
  let end = self.maturity_date(start)
  let curve = self.term_structure.get()
  @yield.YieldTermStructure::forward_rate_dates(
    curve,
    start,
    end,
    self.base.day_counter_,
    @curvebase.Simple,
  ).rate()
}
