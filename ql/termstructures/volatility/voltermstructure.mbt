// Ported from QuantLib v1.44 ql/termstructures/voltermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/voltermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// Shared state for concrete volatility term structures.
pub struct VolatilityTermStructureBase {
  term_structure : @curvebase.TermStructureBase
  business_day_convention_ : @time.BusinessDayConvention
}

///|
/// Constructs a volatility term structure whose reference date is supplied by
/// an override.
pub fn VolatilityTermStructureBase::new(
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> VolatilityTermStructureBase {
  {
    term_structure: @curvebase.TermStructureBase::new(day_counter?),
    business_day_convention_: business_day_convention,
  }
}

///|
/// Constructs a volatility term structure with a fixed reference date.
pub fn VolatilityTermStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> VolatilityTermStructureBase {
  {
    term_structure: @curvebase.TermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      day_counter?,
    ),
    business_day_convention_: business_day_convention,
  }
}

///|
/// Constructs a volatility term structure whose reference date moves with the
/// evaluation date.
pub fn VolatilityTermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> VolatilityTermStructureBase raise @base.QlError {
  {
    term_structure: @curvebase.TermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
    ),
    business_day_convention_: business_day_convention,
  }
}

///|
/// Returns the underlying term-structure state.
pub fn VolatilityTermStructureBase::term_structure(
  self : VolatilityTermStructureBase,
) -> @curvebase.TermStructureBase {
  self.term_structure
}

///|
/// The convention used for tenor-to-date conversion.
pub fn VolatilityTermStructureBase::business_day_convention(
  self : VolatilityTermStructureBase,
) -> @time.BusinessDayConvention {
  self.business_day_convention_
}

///|
/// Strike-range check, protected in the C++ base class.
pub fn VolatilityTermStructureBase::check_strike(
  self : VolatilityTermStructureBase,
  structure : &VolatilityTermStructure,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  @base.ql_require(
    extrapolate ||
    self.term_structure.allows_extrapolation() ||
    (strike >= structure.min_strike() && strike <= structure.max_strike()),
    "strike (" +
    strike.to_string() +
    ") is outside the curve domain [" +
    structure.min_strike().to_string() +
    "," +
    structure.max_strike().to_string() +
    "]",
  )
}

///|
/// Volatility term-structure interface.
pub(open) trait VolatilityTermStructure: @curvebase.TermStructure {
  fn volatility_base(Self) -> VolatilityTermStructureBase
  fn min_strike(Self) -> Double
  fn max_strike(Self) -> Double
  fn business_day_convention(Self) -> @time.BusinessDayConvention = _
  fn option_date_from_tenor(Self, @time.Period) -> @time.Date raise @base.QlError = _
}

///|
impl VolatilityTermStructure with fn business_day_convention(self) {
  self.volatility_base().business_day_convention()
}

///|
impl VolatilityTermStructure with fn option_date_from_tenor(self, tenor) raise @base.QlError {
  @curvebase.TermStructure::calendar(self).advance_period(
    @curvebase.TermStructure::reference_date(self),
    tenor,
    convention=self.business_day_convention(),
  )
}
