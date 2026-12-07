// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletvolatilitystructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/optionletvolatilitystructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
/// Shared state for concrete optionlet volatility structures.
pub struct OptionletVolatilityStructureBase {
  volatility_base_ : @volatility.VolatilityTermStructureBase
}

///|
/// Constructs an optionlet volatility structure whose reference date is
/// supplied by an override.
pub fn OptionletVolatilityStructureBase::new(
  business_day_convention? : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> OptionletVolatilityStructureBase {
  {
    volatility_base_: @volatility.VolatilityTermStructureBase::new(
      business_day_convention.unwrap_or(@time.Following),
      day_counter?,
    ),
  }
}

///|
/// Constructs an optionlet volatility structure with a fixed reference date.
pub fn OptionletVolatilityStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> OptionletVolatilityStructureBase {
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
/// Constructs an optionlet volatility structure whose reference date moves
/// with the evaluation date.
pub fn OptionletVolatilityStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> OptionletVolatilityStructureBase raise @base.QlError {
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
pub fn OptionletVolatilityStructureBase::volatility_base(
  self : OptionletVolatilityStructureBase,
) -> @volatility.VolatilityTermStructureBase {
  self.volatility_base_
}

///|
/// Interface for optionlet volatility structures.
pub(open) trait OptionletVolatilityStructure: @volatility.VolatilityTermStructure {
  fn optionlet_base(Self) -> OptionletVolatilityStructureBase
  fn base(Self) -> @curvebase.TermStructureBase = _
  fn volatility_base(Self) -> @volatility.VolatilityTermStructureBase = _
  /// Implements the time-based volatility calculation in derived classes.
  fn volatility_impl_time(Self, Double, Double) -> Double raise @base.QlError
  /// Implements the time-based smile calculation in derived classes.
  fn smile_section_impl_time(Self, Double) -> &@volatility.SmileSection raise @base.QlError
  /// The date overload is protected in the C++ base class.
  fn volatility_impl_date(Self, @time.Date, Double) -> Double raise @base.QlError = _
  /// The date overload is protected in the C++ base class.
  fn smile_section_impl_date(Self, @time.Date) -> &@volatility.SmileSection raise @base.QlError = _
  fn volatility_type(Self) -> @volatility.VolatilityType = _
  fn displacement(Self) -> Double = _
  fn volatility_period(Self, @time.Period, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn volatility_date(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn volatility_time(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_variance_period(Self, @time.Period, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_variance_date(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn black_variance_time(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn smile_section_period(Self, @time.Period, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_date(Self, @time.Date, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
  fn smile_section_time(Self, Double, extrapolate? : Bool) -> &@volatility.SmileSection raise @base.QlError = _
}

///|
impl OptionletVolatilityStructure with fn base(self) {
  self.optionlet_base().volatility_base().term_structure()
}

///|
impl OptionletVolatilityStructure with fn volatility_base(self) {
  self.optionlet_base().volatility_base()
}

///|
impl OptionletVolatilityStructure with fn volatility_type(_) {
  @volatility.ShiftedLognormal
}

///|
impl OptionletVolatilityStructure with fn displacement(_) {
  0.0
}

///|
impl OptionletVolatilityStructure with fn volatility_impl_date(
  self,
  option_date,
  strike,
) raise @base.QlError {
  self.volatility_impl_time(
    @curvebase.TermStructure::time_from_reference(self, option_date),
    strike,
  )
}

///|
impl OptionletVolatilityStructure with fn smile_section_impl_date(
  self,
  option_date,
) raise @base.QlError {
  self.smile_section_impl_time(
    @curvebase.TermStructure::time_from_reference(self, option_date),
  )
}

///|
impl OptionletVolatilityStructure with fn volatility_period(
  self,
  option_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.volatility_date(option_date, strike, extrapolate?)
}

///|
impl OptionletVolatilityStructure with fn volatility_date(
  self,
  option_date,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let volatility_base = self.optionlet_base().volatility_base()
  let term_structure = volatility_base.term_structure()
  term_structure.check_range_date(self, option_date, extrapolate)
  volatility_base.check_strike(self, strike, extrapolate)
  self.volatility_impl_date(option_date, strike)
}

///|
impl OptionletVolatilityStructure with fn volatility_time(
  self,
  option_time,
  strike,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let volatility_base = self.optionlet_base().volatility_base()
  let term_structure = volatility_base.term_structure()
  term_structure.check_range_time(self, option_time, extrapolate)
  volatility_base.check_strike(self, strike, extrapolate)
  self.volatility_impl_time(option_time, strike)
}

///|
impl OptionletVolatilityStructure with fn black_variance_period(
  self,
  option_tenor,
  strike,
  extrapolate?,
) raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.black_variance_date(option_date, strike, extrapolate?)
}

///|
impl OptionletVolatilityStructure with fn black_variance_date(
  self,
  option_date,
  strike,
  extrapolate?,
) raise @base.QlError {
  let volatility = self.volatility_date(option_date, strike, extrapolate?)
  let option_time = @curvebase.TermStructure::time_from_reference(
    self, option_date,
  )
  volatility * volatility * option_time
}

///|
impl OptionletVolatilityStructure with fn black_variance_time(
  self,
  option_time,
  strike,
  extrapolate?,
) raise @base.QlError {
  let volatility = self.volatility_time(option_time, strike, extrapolate?)
  volatility * volatility * option_time
}

///|
impl OptionletVolatilityStructure with fn smile_section_period(
  self,
  option_tenor,
  extrapolate?,
) raise @base.QlError {
  let option_date = @volatility.VolatilityTermStructure::option_date_from_tenor(
    self, option_tenor,
  )
  self.smile_section_date(option_date, extrapolate?)
}

///|
impl OptionletVolatilityStructure with fn smile_section_date(
  self,
  option_date,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let term_structure = self.optionlet_base().volatility_base().term_structure()
  term_structure.check_range_date(self, option_date, extrapolate)
  self.smile_section_impl_date(option_date)
}

///|
impl OptionletVolatilityStructure with fn smile_section_time(
  self,
  option_time,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let term_structure = self.optionlet_base().volatility_base().term_structure()
  term_structure.check_range_time(self, option_time, extrapolate)
  self.smile_section_impl_time(option_time)
}
