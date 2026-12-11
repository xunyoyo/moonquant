// Ported from QuantLib v1.44 ql/experimental/volatility/blackatmvolcurve.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/blackatmvolcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2007 Ferdinando Ametrano

///|
pub(open) trait BlackAtmVolCurve: @vol_base.VolatilityTermStructure {
  // Calculation hooks are protected in QuantLib.
  fn atm_vol_impl(Self, Double) -> Double raise @base.QlError
  fn atm_variance_impl(Self, Double) -> Double raise @base.QlError
  fn atm_vol(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_vol_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_vol_tenor(Self, @time.Period, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_variance(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_variance_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_variance_tenor(Self, @time.Period, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&BlackAtmVolCurve]) -> Unit raise = _
}

///|
impl BlackAtmVolCurve with fn atm_vol(self, date, extrapolate?) {
  self.atm_vol_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate?,
  )
}

///|
impl BlackAtmVolCurve with fn atm_vol_tenor(self, tenor, extrapolate?) {
  self.atm_vol(
    @vol_base.VolatilityTermStructure::option_date_from_tenor(self, tenor),
    extrapolate?,
  )
}

///|
impl BlackAtmVolCurve with fn atm_vol_time(self, time, extrapolate~ = false) {
  @curvebase.TermStructure::base(self).check_range_time(self, time, extrapolate)
  self.atm_vol_impl(time)
}

///|
impl BlackAtmVolCurve with fn atm_variance(self, date, extrapolate?) {
  self.atm_variance_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate?,
  )
}

///|
impl BlackAtmVolCurve with fn atm_variance_tenor(self, tenor, extrapolate?) {
  self.atm_variance(
    @vol_base.VolatilityTermStructure::option_date_from_tenor(self, tenor),
    extrapolate?,
  )
}

///|
impl BlackAtmVolCurve with fn atm_variance_time(
  self,
  time,
  extrapolate~ = false,
) {
  @curvebase.TermStructure::base(self).check_range_time(self, time, extrapolate)
  self.atm_variance_impl(time)
}

///|
/// K0001 maps the acyclic visitor to a typed callback.
impl BlackAtmVolCurve with fn accept(self, visitor) {
  (visitor.visit)(self)
}
