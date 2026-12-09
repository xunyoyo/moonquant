// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/constantcapfloortermvol.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/constantcapfloortermvol.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano

///|
/// Constant cap/floor volatility independent of option time and strike.
pub struct ConstantCapFloorTermVolatility {
  priv base_ : CapFloorTermVolatilityStructureBase
  priv volatility_ : @observe.Handle[&@quotes.Quote]
}

///|
fn ConstantCapFloorTermVolatility::with_observed_quote(
  base : CapFloorTermVolatilityStructureBase,
  volatility : @observe.Handle[&@quotes.Quote],
) -> ConstantCapFloorTermVolatility raise @base.QlError {
  base.volatility_base().term_structure().node.register_with(
    @observe.Observable::node(volatility),
  )
  { base_: base, volatility_: volatility, }
}

///|
pub fn ConstantCapFloorTermVolatility::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : Double,
  day_counter? : @time.DayCounter,
) -> ConstantCapFloorTermVolatility {
  {
    base_: CapFloorTermVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    volatility_: @quotes.make_quote_handle(volatility),
  }
}

///|
pub fn ConstantCapFloorTermVolatility::with_reference_date_quote(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter? : @time.DayCounter,
) -> ConstantCapFloorTermVolatility raise @base.QlError {
  ConstantCapFloorTermVolatility::with_observed_quote(
    CapFloorTermVolatilityStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    volatility,
  )
}

///|
pub fn ConstantCapFloorTermVolatility::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : Double,
  day_counter? : @time.DayCounter,
) -> ConstantCapFloorTermVolatility raise @base.QlError {
  {
    base_: CapFloorTermVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    volatility_: @quotes.make_quote_handle(volatility),
  }
}

///|
pub fn ConstantCapFloorTermVolatility::with_settlement_days_quote(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  volatility : @observe.Handle[&@quotes.Quote],
  day_counter? : @time.DayCounter,
) -> ConstantCapFloorTermVolatility raise @base.QlError {
  ConstantCapFloorTermVolatility::with_observed_quote(
    CapFloorTermVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    volatility,
  )
}

///|
pub impl @observe.Observable for ConstantCapFloorTermVolatility with fn node(
  self,
) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for ConstantCapFloorTermVolatility with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for ConstantCapFloorTermVolatility with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantCapFloorTermVolatility with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantCapFloorTermVolatility with fn min_strike(
  _,
) {
  @base.QL_MIN_REAL
}

///|
pub impl @volatility.VolatilityTermStructure for ConstantCapFloorTermVolatility with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub impl CapFloorTermVolatilityStructure for ConstantCapFloorTermVolatility with fn cap_floor_base(
  self,
) {
  self.base_
}

///|
pub impl CapFloorTermVolatilityStructure for ConstantCapFloorTermVolatility with fn volatility_impl(
  self,
  _,
  _,
) raise @base.QlError {
  @quotes.Quote::value(self.volatility_.get())
}
