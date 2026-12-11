// Ported from QuantLib v1.44 ql/experimental/volatility/blackvolsurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/blackvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// Abstract Black volatility surface interface.
pub(open) trait BlackVolSurface: BlackAtmVolCurve {
  /// Protected C++ calculation hook implemented by concrete surfaces.
  fn smile_section_impl(Self, Double) -> &@vol_base.SmileSection raise @base.QlError
  /// Named helpers preserve the C++ virtual calculation formulas without
  /// introducing duplicate ATM dispatch slots across the parent traits.
  fn atm_vol_from_smile(Self, Double) -> Double raise @base.QlError = _
  fn atm_variance_from_smile(Self, Double) -> Double raise @base.QlError = _
  fn smile_section_time(Self, Double, extrapolate? : Bool) -> &@vol_base.SmileSection raise @base.QlError = _
  fn smile_section_date(Self, @time.Date, extrapolate? : Bool) -> &@vol_base.SmileSection raise @base.QlError = _
  fn smile_section_tenor(Self, @time.Period, extrapolate? : Bool) -> &@vol_base.SmileSection raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&BlackVolSurface]) -> Unit raise = _
}

///|
impl BlackVolSurface with fn atm_vol_from_smile(self, time) {
  let smile = self.smile_section_impl(time)
  @vol_base.SmileSection::volatility(
    smile,
    @vol_base.SmileSection::atm_level(smile),
  )
}

///|
impl BlackVolSurface with fn atm_variance_from_smile(self, time) {
  let smile = self.smile_section_impl(time)
  @vol_base.SmileSection::variance(
    smile,
    @vol_base.SmileSection::atm_level(smile),
  )
}

///|
impl BlackVolSurface with fn smile_section_time(
  self,
  time,
  extrapolate~ = false,
) {
  @curvebase.TermStructure::base(self).check_range_time(self, time, extrapolate)
  self.smile_section_impl(time)
}

///|
impl BlackVolSurface with fn smile_section_date(self, date, extrapolate?) {
  self.smile_section_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate?,
  )
}

///|
impl BlackVolSurface with fn smile_section_tenor(self, tenor, extrapolate?) {
  self.smile_section_date(
    @vol_base.VolatilityTermStructure::option_date_from_tenor(self, tenor),
    extrapolate?,
  )
}

///|
/// K0001 maps the acyclic visitor to a typed callback.
impl BlackVolSurface with fn accept(self, visitor) {
  (visitor.visit)(self)
}
