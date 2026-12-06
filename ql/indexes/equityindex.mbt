// Ported from QuantLib v1.44 ql/indexes/equityindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/equityindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Marcin Rybacki

///|
/// A read-only view of the shared spot quote link (K0033).
pub struct EquitySpot {
  priv handle : @observe.Handle[&@quotes.Quote]
}

///|
pub fn EquitySpot::empty(self : EquitySpot) -> Bool {
  self.handle.empty()
}

///|
pub fn EquitySpot::get(self : EquitySpot) -> &@quotes.Quote raise @base.QlError {
  self.handle.get()
}

///|
pub impl @observe.Observable for EquitySpot with fn node(self) {
  @observe.Observable::node(self.handle)
}

///|
/// A curve handle or a read-only view of its shared link.
pub trait EquityCurveLink {
  fn as_equity_curve_link(Self) -> ForwardingTermStructure
}

///|
pub impl EquityCurveLink for @observe.Handle[&@yield.YieldTermStructure] with fn as_equity_curve_link(
  self,
) {
  { handle: self, }
}

///|
pub impl EquityCurveLink for ForwardingTermStructure with fn as_equity_curve_link(
  self,
) {
  self
}

///|
/// A quote handle or a read-only view of its shared link.
pub trait EquitySpotLink {
  fn as_equity_spot_link(Self) -> EquitySpot
}

///|
pub impl EquitySpotLink for @observe.Handle[&@quotes.Quote] with fn as_equity_spot_link(
  self,
) {
  { handle: self, }
}

///|
pub impl EquitySpotLink for EquitySpot with fn as_equity_spot_link(self) {
  self
}

///|
/// An override of QuantLib's virtual forecastFixing method.
/// Call EquityIndex::default_forecast_fixing to use the base implementation.
pub(open) trait EquityIndexForecast {
  fn forecast_fixing(Self, EquityIndex, @time.Date) -> Double raise @base.QlError
}

///|
/// Historical equity fixings and forecasts from spot and discount curves.
pub struct EquityIndex {
  priv node : @observe.Node
  priv name : String
  priv fixing_calendar : @time.Calendar
  priv currency : @currency.Currency
  priv interest : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend : @observe.Handle[&@yield.YieldTermStructure]
  priv spot : @observe.Handle[&@quotes.Quote]
  priv forecast : &EquityIndexForecast?
}

///|
pub fn EquityIndex::new(
  name : String,
  fixing_calendar : @time.Calendar,
  currency : @currency.Currency,
  interest? : @observe.Handle[&@yield.YieldTermStructure],
  dividend? : @observe.Handle[&@yield.YieldTermStructure],
  spot? : @observe.Handle[&@quotes.Quote],
  forecast? : &EquityIndexForecast,
) -> EquityIndex raise @base.QlError {
  let interest = interest.unwrap_or(
    @observe.Handle::new(curve => @observe.Observable::node(curve)),
  )
  let dividend = dividend.unwrap_or(
    @observe.Handle::new(curve => @observe.Observable::node(curve)),
  )
  let spot = spot.unwrap_or(
    @observe.Handle::new(quote => @observe.Observable::node(quote)),
  )
  let node = @observe.Node::new()
  node.register_with(@observe.Observable::node(interest))
  node.register_with(@observe.Observable::node(dividend))
  node.register_with(@observe.Observable::node(spot))
  node.register_with(@observe.Settings::node())
  node.register_with(@curvebase.IndexManager::instance().notifier(name))
  { node, name, fixing_calendar, currency, interest, dividend, spot, forecast, }
}

///|
pub fn EquityIndex::name(self : EquityIndex) -> String {
  self.name
}

///|
pub fn EquityIndex::fixing_calendar(self : EquityIndex) -> @time.Calendar {
  self.fixing_calendar
}

///|
pub fn EquityIndex::is_valid_fixing_date(
  self : EquityIndex,
  date : @time.Date,
) -> Bool raise @base.QlError {
  self.fixing_calendar.is_business_day(date)
}

///|
pub fn EquityIndex::currency(self : EquityIndex) -> @currency.Currency {
  self.currency
}

///|
pub fn EquityIndex::equity_interest_rate_curve(
  self : EquityIndex,
) -> ForwardingTermStructure {
  { handle: self.interest, }
}

///|
pub fn EquityIndex::equity_dividend_curve(
  self : EquityIndex,
) -> ForwardingTermStructure {
  { handle: self.dividend, }
}

///|
pub fn EquityIndex::spot(self : EquityIndex) -> EquitySpot {
  { handle: self.spot, }
}

///|
fn equity_evaluation_date() -> @time.Date raise @base.QlError {
  match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
}

///|
pub fn EquityIndex::fixing(
  self : EquityIndex,
  fixing_date : @time.Date,
  forecast_todays_fixing~ : Bool = false,
) -> Double raise @base.QlError {
  @base.ql_require(
    self.is_valid_fixing_date(fixing_date),
    "Fixing date " +
    Show::to_string(@time.long_date(fixing_date)) +
    " is not valid",
  )
  let today = equity_evaluation_date()
  if fixing_date > today || (fixing_date == today && forecast_todays_fixing) {
    return self.forecast_fixing(fixing_date)
  }
  let result = @curvebase.Index::past_fixing(self, fixing_date)
  if result != @base.null() {
    return result
  }
  if fixing_date == today && !self.spot.empty() {
    return @quotes.Quote::value(self.spot.get())
  }
  @base.ql_fail(
    "Missing " +
    self.name +
    " fixing for " +
    Show::to_string(@time.long_date(fixing_date)),
  )
}

///|
pub fn EquityIndex::forecast_fixing(
  self : EquityIndex,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  if self.forecast is Some(forecast) {
    return EquityIndexForecast::forecast_fixing(forecast, self, fixing_date)
  }
  self.default_forecast_fixing(fixing_date)
}

///|
/// Uses this index's spot and curves without invoking its forecast override.
pub fn EquityIndex::default_forecast_fixing(
  self : EquityIndex,
  fixing_date : @time.Date,
) -> Double raise @base.QlError {
  @base.ql_require(
    !self.interest.empty(),
    "null interest rate term structure set to this instance of " + self.name,
  )
  let today = equity_evaluation_date()
  let last_fixing_date = self.fixing_calendar.adjust(
    today,
    convention=@time.Preceding,
  )
  let last_fixing = @curvebase.Index::past_fixing(self, last_fixing_date)
  let spot = if self.spot.empty() {
    @base.ql_require(
      last_fixing != @base.null(),
      "Cannot forecast equity index, missing both spot and historical index",
    )
    last_fixing
  } else {
    @quotes.Quote::value(self.spot.get())
  }
  if !self.dividend.empty() {
    let dividend = @yield.YieldTermStructure::discount(
      self.dividend.get(),
      fixing_date,
    )
    spot *
    dividend /
    @yield.YieldTermStructure::discount(self.interest.get(), fixing_date)
  } else {
    spot / @yield.YieldTermStructure::discount(self.interest.get(), fixing_date)
  }
}

///|
pub fn[I : EquityCurveLink, D : EquityCurveLink, S : EquitySpotLink] EquityIndex::clone(
  self : EquityIndex,
  interest : I,
  dividend : D,
  spot : S,
) -> EquityIndex raise @base.QlError {
  EquityIndex::new(
    self.name,
    self.fixing_calendar,
    self.currency,
    interest=interest.as_equity_curve_link().handle,
    dividend=dividend.as_equity_curve_link().handle,
    spot=spot.as_equity_spot_link().handle,
  )
}

///|
pub impl @observe.Observable for EquityIndex with fn node(self) {
  self.node
}

///|
pub impl @curvebase.Index for EquityIndex with fn name(self) {
  self.name()
}

///|
pub impl @curvebase.Index for EquityIndex with fn fixing_calendar(self) {
  self.fixing_calendar()
}

///|
pub impl @curvebase.Index for EquityIndex with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  self.is_valid_fixing_date(date)
}

///|
pub impl @curvebase.Index for EquityIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  self.fixing(date, forecast_todays_fixing~)
}
