// Ported from QuantLib v1.44 ql/experimental/coupons/proxyibor.hpp.
// Ported from QuantLib v1.44 ql/experimental/coupons/proxyibor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Ferdinando Ametrano

///|
/// Ibor index that forecasts its fixings from another index and two quotes.
/// QuantLib publicly derives ProxyIbor from IborIndex (proxyibor.hpp:32).
/// D0280 defers the IborIndex base view until shared support can preserve
/// virtual forecasting through that view.
pub struct ProxyIbor {
  priv index : @indexes.IborIndex
  priv gearing : @observe.Handle[&@quotes.Quote]
  priv ibor_index : @indexes.IborIndex
  priv spread : @observe.Handle[&@quotes.Quote]
}

///|
/// Creates a proxy with its own fixing conventions and no forwarding curve.
pub fn ProxyIbor::new(
  family_name : String,
  tenor : @time.Period,
  settlement_days : Int32,
  currency : @currency.Currency,
  fixing_calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  end_of_month : Bool,
  day_counter : @time.DayCounter,
  gearing : @observe.Handle[&@quotes.Quote],
  ibor_index : @indexes.IborIndex,
  spread : @observe.Handle[&@quotes.Quote],
) -> ProxyIbor raise @base.QlError {
  let index = @indexes.IborIndex::new(
    family_name, tenor, settlement_days, currency, fixing_calendar, convention, end_of_month,
    day_counter,
  )
  @observe.Observable::node(index).register_with(
    @observe.Observable::node(ibor_index),
  )
  { index, gearing, ibor_index, spread, }
}

///|
/// Retrieves an observed fixing or forecasts it under the usual index rules.
pub fn ProxyIbor::fixing(
  self : ProxyIbor,
  date : @time.Date,
  forecast_todays_fixing~ : Bool = false,
) -> Double raise @base.QlError {
  @indexes.InterestRateIndex::fixing(self, date, forecast_todays_fixing~)
}

///|
/// Forecasts by scaling the underlying fixing and adding the spread.
/// D0280 specifies an additive spread. QuantLib v1.44 multiplies it at
/// proxyibor.hpp:57.
pub fn ProxyIbor::forecast_fixing(
  self : ProxyIbor,
  date : @time.Date,
) -> Double raise @base.QlError {
  let underlying_fixing = @curvebase.Index::fixing(self.ibor_index, date)
  @quotes.Quote::value(self.gearing.get()) * underlying_fixing +
  @quotes.Quote::value(self.spread.get())
}

///|
pub fn ProxyIbor::business_day_convention(
  self : ProxyIbor,
) -> @time.BusinessDayConvention {
  self.index.business_day_convention()
}

///|
pub fn ProxyIbor::end_of_month(self : ProxyIbor) -> Bool {
  self.index.end_of_month()
}

///|
pub fn ProxyIbor::forwarding_term_structure(
  self : ProxyIbor,
) -> @indexes.ForwardingTermStructure {
  self.index.forwarding_term_structure()
}

///|
/// The inherited clone constructs a plain IborIndex on the supplied curve.
pub fn ProxyIbor::clone(
  self : ProxyIbor,
  forwarding : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  self.index.clone(forwarding)
}

///|
pub impl @observe.Observable for ProxyIbor with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
pub impl @curvebase.Index for ProxyIbor with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
pub impl @curvebase.Index for ProxyIbor with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
pub impl @curvebase.Index for ProxyIbor with fn is_valid_fixing_date(self, date) raise @base.QlError {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
pub impl @curvebase.Index for ProxyIbor with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) raise @base.QlError {
  self.fixing(date, forecast_todays_fixing~)
}

///|
pub impl @indexes.InterestRateIndex for ProxyIbor with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
pub impl @indexes.InterestRateIndex for ProxyIbor with fn maturity_date(
  self,
  date,
) raise @base.QlError {
  self.index.maturity_date(date)
}

///|
pub impl @indexes.InterestRateIndex for ProxyIbor with fn forecast_fixing(
  self,
  date,
) raise @base.QlError {
  self.forecast_fixing(date)
}
