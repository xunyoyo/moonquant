// Ported from QuantLib v1.44 ql/experimental/volatility/equityfxvolsurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/equityfxvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2007 Ferdinando Ametrano

///| Equity and FX volatility surfaces expose forward ATM volatility helpers.

///|
/// Shared protected constructor state for equity and FX volatility surfaces.
pub struct EquityFXVolSurfaceBase {
  black_vol_base_ : @equityfx.BlackVolTermStructureBase
}

///|
pub fn EquityFXVolSurfaceBase::new(
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> EquityFXVolSurfaceBase {
  {
    black_vol_base_: @equityfx.BlackVolTermStructureBase::new(
      business_day_convention~,
      day_counter?,
    ),
  }
}

///|
pub fn EquityFXVolSurfaceBase::with_reference_date(
  reference_date : @time.Date,
  calendar~ : @time.Calendar = @time.Calendar::new(),
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> EquityFXVolSurfaceBase {
  {
    black_vol_base_: @equityfx.BlackVolTermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      business_day_convention~,
      day_counter?,
    ),
  }
}

///|
pub fn EquityFXVolSurfaceBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> EquityFXVolSurfaceBase raise @base.QlError {
  {
    black_vol_base_: @equityfx.BlackVolTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention~,
      day_counter?,
    ),
  }
}

///|
pub fn EquityFXVolSurfaceBase::black_vol_base(
  self : EquityFXVolSurfaceBase,
) -> @equityfx.BlackVolTermStructureBase {
  self.black_vol_base_
}

///|
/// The concrete term-structure state is supplied by the implementing surface.
pub(open) trait EquityFXVolSurface: BlackVolSurface {
  fn equity_fx_vol_surface_base(Self) -> EquityFXVolSurfaceBase
  fn atm_forward_variance(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_forward_vol(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_forward_variance_dates(
    Self,
    @time.Date,
    @time.Date,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn atm_forward_vol_dates(Self, @time.Date, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&EquityFXVolSurface]) -> Unit raise = _
}

///|
/// Dispatch the visitor registered for the equity/FX surface interface.
impl EquityFXVolSurface with fn accept(self, visitor) {
  (visitor.visit)(self)
}

///|
/// Forward ATM variance is the difference between the two ATM variances.
impl EquityFXVolSurface with fn atm_forward_variance(
  self,
  time1,
  time2,
  extrapolate?,
) raise {
  @base.ql_require(time1 < time2, "wrong times")
  let variance1 = BlackAtmVolCurve::atm_variance_time(self, time1, extrapolate?)
  let variance2 = BlackAtmVolCurve::atm_variance_time(self, time2, extrapolate?)
  @base.ql_ensure(variance1 < variance2, "non-increasing variances")
  variance2 - variance1
}

///|
impl EquityFXVolSurface with fn atm_forward_vol(
  self,
  time1,
  time2,
  extrapolate?,
) raise {
  let forward_variance = EquityFXVolSurface::atm_forward_variance(
    self,
    time1,
    time2,
    extrapolate?,
  )
  (forward_variance / (time2 - time1)).sqrt()
}

///|
impl EquityFXVolSurface with fn atm_forward_variance_dates(
  self,
  date1,
  date2,
  extrapolate?,
) raise {
  @base.ql_require(date1 < date2, "wrong dates")
  let time1 = @curvebase.TermStructure::time_from_reference(self, date1)
  let time2 = @curvebase.TermStructure::time_from_reference(self, date2)
  EquityFXVolSurface::atm_forward_variance(self, time1, time2, extrapolate?)
}

///|
impl EquityFXVolSurface with fn atm_forward_vol_dates(
  self,
  date1,
  date2,
  extrapolate?,
) raise {
  @base.ql_require(date1 < date2, "wrong dates")
  let time1 = @curvebase.TermStructure::time_from_reference(self, date1)
  let time2 = @curvebase.TermStructure::time_from_reference(self, date2)
  EquityFXVolSurface::atm_forward_vol(self, time1, time2, extrapolate?)
}
