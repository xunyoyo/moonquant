// Ported from QuantLib v1.44 ql/experimental/volatility/interestratevolsurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/interestratevolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// Interest-rate volatility surfaces carry the index used for option-date conversion.
pub struct InterestRateVolSurfaceBase {
  black_vol_base_ : @equityfx.BlackVolTermStructureBase
  index_ : &@indexes.InterestRateIndex
}

///|
pub fn InterestRateVolSurfaceBase::new(
  index : &@indexes.InterestRateIndex,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> InterestRateVolSurfaceBase {
  {
    black_vol_base_: @equityfx.BlackVolTermStructureBase::new(
      business_day_convention~,
      day_counter?,
    ),
    index_: index,
  }
}

///|
pub fn InterestRateVolSurfaceBase::with_reference_date(
  index : &@indexes.InterestRateIndex,
  reference_date : @time.Date,
  calendar~ : @time.Calendar = @time.Calendar::new(),
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> InterestRateVolSurfaceBase {
  {
    black_vol_base_: @equityfx.BlackVolTermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      business_day_convention~,
      day_counter?,
    ),
    index_: index,
  }
}

///|
pub fn InterestRateVolSurfaceBase::with_settlement_days(
  index : &@indexes.InterestRateIndex,
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> InterestRateVolSurfaceBase raise @base.QlError {
  {
    black_vol_base_: @equityfx.BlackVolTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention~,
      day_counter?,
    ),
    index_: index,
  }
}

///|
pub fn InterestRateVolSurfaceBase::black_vol_base(
  self : InterestRateVolSurfaceBase,
) -> @equityfx.BlackVolTermStructureBase {
  self.black_vol_base_
}

///|
pub fn InterestRateVolSurfaceBase::index(
  self : InterestRateVolSurfaceBase,
) -> &@indexes.InterestRateIndex {
  self.index_
}

///|
/// The protected C++ index_ member is exposed through the shared base state.
pub(open) trait InterestRateVolSurface: BlackVolSurface {
  fn interest_rate_vol_surface_base(Self) -> InterestRateVolSurfaceBase
  fn index(Self) -> &@indexes.InterestRateIndex = _
  fn option_date_from_tenor(Self, @time.Period) -> @time.Date raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&InterestRateVolSurface]) -> Unit raise = _
}

///|
impl InterestRateVolSurface with fn index(self) {
  self.interest_rate_vol_surface_base().index()
}

///|
/// Dispatch the visitor registered for the interest-rate surface interface.
impl InterestRateVolSurface with fn accept(self, visitor) {
  (visitor.visit)(self)
}

///|
/// Convert a tenor using the index fixing calendar, value date, and fixing date.
impl InterestRateVolSurface with fn option_date_from_tenor(self, tenor) raise {
  let index = InterestRateVolSurface::index(self)
  let reference_date = @curvebase.TermStructure::reference_date(self)
  let adjusted_reference = @indexes.InterestRateIndex::fixing_calendar(index).adjust(
    reference_date,
    convention=@time.Following,
  )
  let settlement = @indexes.InterestRateIndex::value_date(
    index, adjusted_reference,
  )
  let start_date = settlement.add_period(tenor)
  @indexes.InterestRateIndex::fixing_date(index, start_date)
}
