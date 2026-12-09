// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/capfloortermvolatilitystructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/capfloortermvolatilitystructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
/// Shared state for concrete cap/floor term-volatility structures.
pub struct CapFloorTermVolatilityStructureBase {
  volatility_base_ : @volatility.VolatilityTermStructureBase
}

///|
/// Constructs a structure whose reference date is supplied by an override.
/// This corresponds to the C++ constructor that requires a referenceDate() override.
pub fn CapFloorTermVolatilityStructureBase::new(
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolatilityStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::new(
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
/// Constructs a structure with a fixed reference date.
pub fn CapFloorTermVolatilityStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolatilityStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::with_reference_date(
      reference_date,
      calendar,
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
/// Constructs a structure whose reference date moves with the evaluation date.
pub fn CapFloorTermVolatilityStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolatilityStructureBase raise @base.QlError {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter?,
    ),
  }
}

///|
pub fn CapFloorTermVolatilityStructureBase::volatility_base(
  self : CapFloorTermVolatilityStructureBase,
) -> @volatility.VolatilityTermStructureBase {
  self.volatility_base_
}

///|
/// Cap/floor term-volatility interface. volatility_impl is the protected C++ hook.
pub(open) trait CapFloorTermVolatilityStructure: @volatility.VolatilityTermStructure {
  fn cap_floor_base(Self) -> CapFloorTermVolatilityStructureBase
  fn volatility_base(Self) -> @volatility.VolatilityTermStructureBase = _
  fn volatility_impl(Self, Double, Double) -> Double raise @base.QlError
  fn volatility_period(Self, @time.Period, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn volatility_date(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn volatility_time(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
}

///|
impl CapFloorTermVolatilityStructure with fn volatility_base(self) {
  self.cap_floor_base().volatility_base()
}

///|
impl CapFloorTermVolatilityStructure with fn volatility_period(
  self,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, length,
  )
  self.volatility_date(option_date, strike, extrapolate?)
}

///|
impl CapFloorTermVolatilityStructure with fn volatility_date(
  self,
  end_date,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let volatility_base = self.cap_floor_base().volatility_base()
  let term_structure = volatility_base.term_structure()
  term_structure.check_range_date(self, end_date, extrapolate)
  self.volatility_time(
    @curvebase.TermStructure::time_from_reference(self, end_date),
    strike,
    extrapolate~,
  )
}

///|
impl CapFloorTermVolatilityStructure with fn volatility_time(
  self,
  length,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let volatility_base = self.cap_floor_base().volatility_base()
  let term_structure = volatility_base.term_structure()
  term_structure.check_range_time(self, length, extrapolate)
  volatility_base.check_strike(self, strike, extrapolate)
  self.volatility_impl(length, strike)
}
