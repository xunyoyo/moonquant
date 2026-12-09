// Ported from QuantLib v1.44 ql/termstructures/volatility/inflation/constantcpivolatility.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/inflation/constantcpivolatility.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2011 Chris Kenyon

///|
/// Constant CPI volatility with no time or strike dependence.
pub struct ConstantCPIVolatility {
  priv base_ : CPIVolatilitySurfaceBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
}

///|
fn ConstantCPIVolatility::with_observed_quote(
  base : CPIVolatilitySurfaceBase,
  volatility : @observe.Handle[&@quotes.Quote],
) -> ConstantCPIVolatility raise @base.QlError {
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  { base_: base, volatility_: volatility, }
}

///|
/// Creates a constant CPI volatility structure from a scalar volatility.
pub fn ConstantCPIVolatility::new(
  volatility : Double,
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  observation_lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
) -> ConstantCPIVolatility raise @base.QlError {
  ConstantCPIVolatility::with_observed_quote(
    CPIVolatilitySurfaceBase::new(
      settlement_days, calendar, business_day_convention, day_counter, observation_lag,
      frequency, index_is_interpolated,
    ),
    @quotes.make_quote_handle(volatility),
  )
}

///|
/// Creates a constant CPI volatility structure from an observable quote handle.
pub fn ConstantCPIVolatility::with_quote(
  volatility : @observe.Handle[&@quotes.Quote],
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  observation_lag : @time.Period,
  frequency : @time.Frequency,
  index_is_interpolated : Bool,
) -> ConstantCPIVolatility raise @base.QlError {
  ConstantCPIVolatility::with_observed_quote(
    CPIVolatilitySurfaceBase::new(
      settlement_days, calendar, business_day_convention, day_counter, observation_lag,
      frequency, index_is_interpolated,
    ),
    volatility,
  )
}

///|
/// Returns the maximum date. The C++ implementation returns Date::maxDate().
pub fn ConstantCPIVolatility::max_date(
  _self : ConstantCPIVolatility,
) -> @time.Date {
  @time.Date::max_date()
}

///|
/// Returns the minimum strike, which is unbounded in the C++ implementation.
pub fn ConstantCPIVolatility::min_strike(
  _self : ConstantCPIVolatility,
) -> Double {
  @base.QL_MIN_REAL
}

///|
/// Returns the maximum strike, which is unbounded in the C++ implementation.
pub fn ConstantCPIVolatility::max_strike(
  _self : ConstantCPIVolatility,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub impl CPIVolatilitySurface for ConstantCPIVolatility with fn cpi_base(self) {
  self.base_
}

///|
pub impl CPIVolatilitySurface for ConstantCPIVolatility with fn volatility_impl(
  self,
  _,
  _,
) raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}

///|
pub impl @observe.Observable for ConstantCPIVolatility with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ConstantCPIVolatility with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for ConstantCPIVolatility with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantCPIVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantCPIVolatility with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantCPIVolatility with fn max_strike(
  self,
) {
  self.max_strike()
}
