// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/localvoltermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/localvoltermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano

///|
/// Local-volatility term structure interface.
/// `local_vol_impl` is the protected calculation hook from the C++ base class.
pub(open) trait LocalVolTermStructure: @volatility.VolatilityTermStructure {
  fn local_vol_impl(Self, Double, Double) -> Double raise @base.QlError
  fn local_vol(Self, @time.Date, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn local_vol_time(Self, Double, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn accept(Self, @observe.Visitor[&LocalVolTermStructure]) -> Unit raise = _
}

///|
impl LocalVolTermStructure with fn local_vol(
  self,
  date,
  underlying_level,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let volatility_base = self.volatility_base()
  let term_structure = volatility_base.term_structure()
  term_structure.check_range_date(self, date, extrapolate)
  volatility_base.check_strike(self, underlying_level, extrapolate)
  self.local_vol_impl(self.time_from_reference(date), underlying_level)
}

///|
impl LocalVolTermStructure with fn local_vol_time(
  self,
  time,
  underlying_level,
  extrapolate?,
) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let volatility_base = self.volatility_base()
  let term_structure = volatility_base.term_structure()
  term_structure.check_range_time(self, time, extrapolate)
  volatility_base.check_strike(self, underlying_level, extrapolate)
  self.local_vol_impl(time, underlying_level)
}

///|
impl LocalVolTermStructure with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}
