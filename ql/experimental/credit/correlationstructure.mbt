// Ported from QuantLib v1.44 ql/experimental/credit/correlationstructure.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/correlationstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio

///|
pub struct CorrelationTermStructureBase {
  term_structure : @curvebase.TermStructureBase
  business_day_convention : @time.BusinessDayConvention
}

///|
pub(open) trait CorrelationTermStructure: @curvebase.TermStructure {
  fn correlation_base(Self) -> CorrelationTermStructureBase
  fn correlation_size(Self) -> Int32
  fn business_day_convention(Self) -> @time.BusinessDayConvention = _
  fn date_from_tenor(Self, @time.Period) -> @time.Date raise @base.QlError = _
}

///|
pub fn CorrelationTermStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> CorrelationTermStructureBase {
  {
    term_structure: @curvebase.TermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      day_counter?,
    ),
    business_day_convention: convention,
  }
}

///|
pub fn CorrelationTermStructureBase::new(
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> CorrelationTermStructureBase {
  {
    term_structure: @curvebase.TermStructureBase::new(day_counter?, calendar~),
    business_day_convention: convention,
  }
}

///|
pub fn CorrelationTermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  day_counter? : @time.DayCounter,
) -> CorrelationTermStructureBase raise @base.QlError {
  {
    term_structure: @curvebase.TermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter?,
    ),
    business_day_convention: convention,
  }
}

///|
pub fn CorrelationTermStructureBase::term_structure(
  self : CorrelationTermStructureBase,
) -> @curvebase.TermStructureBase {
  self.term_structure
}

///|
pub fn CorrelationTermStructureBase::business_day_convention(
  self : CorrelationTermStructureBase,
) -> @time.BusinessDayConvention {
  self.business_day_convention
}

///|
impl CorrelationTermStructure with fn business_day_convention(self) {
  self.correlation_base().business_day_convention()
}

///|
impl CorrelationTermStructure with fn date_from_tenor(self, tenor) raise @base.QlError {
  @curvebase.TermStructure::calendar(self).advance_period(
    @curvebase.TermStructure::reference_date(self),
    tenor,
    convention=self.business_day_convention(),
  )
}
