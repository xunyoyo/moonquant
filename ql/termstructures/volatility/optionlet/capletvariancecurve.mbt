// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/capletvariancecurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2015 Peter Caspers

///|
/// Optionlet volatility curve backed by an interpolated caplet variance curve.
pub struct CapletVarianceCurve {
  priv base_ : OptionletVolatilityStructureBase
  priv black_curve_ : @equityfx.BlackVarianceCurve
  priv type_ : @volatility.VolatilityType
  priv displacement_ : Double
}

///|
pub fn CapletVarianceCurve::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  caplet_volatility_curve : Array[Double],
  day_counter : @time.DayCounter,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> CapletVarianceCurve raise @base.QlError {
  let black_curve = @equityfx.BlackVarianceCurve::new(
    reference_date,
    dates,
    caplet_volatility_curve,
    day_counter,
    force_monotone_variance=false,
  )
  {
    base_: OptionletVolatilityStructureBase::with_reference_date(
      reference_date,
      @time.Calendar::new(),
      @time.Following,
    ),
    black_curve_: black_curve,
    type_: volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement_: displacement.unwrap_or(0.0),
  }
}

///|
pub fn CapletVarianceCurve::day_counter(
  self : CapletVarianceCurve,
) -> @time.DayCounter {
  @equityfx.BlackVarianceCurve::day_counter(self.black_curve_)
}

///|
pub impl OptionletVolatilityStructure for CapletVarianceCurve with fn optionlet_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for CapletVarianceCurve with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for CapletVarianceCurve with fn day_counter(
  self,
) {
  self.day_counter()
}

///|
pub impl @curvebase.TermStructure for CapletVarianceCurve with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @volatility.VolatilityTermStructure for CapletVarianceCurve with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @curvebase.TermStructure for CapletVarianceCurve with fn max_date(self) {
  @equityfx.BlackVarianceCurve::max_date(self.black_curve_)
}

///|
pub impl @volatility.VolatilityTermStructure for CapletVarianceCurve with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.black_curve_)
}

///|
pub impl @volatility.VolatilityTermStructure for CapletVarianceCurve with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.black_curve_)
}

///|
pub impl OptionletVolatilityStructure for CapletVarianceCurve with fn volatility_type(
  self,
) {
  self.type_
}

///|
pub impl OptionletVolatilityStructure for CapletVarianceCurve with fn displacement(
  self,
) {
  self.displacement_
}

///|
pub impl OptionletVolatilityStructure for CapletVarianceCurve with fn volatility_impl_time(
  self,
  option_time,
  strike,
) raise @base.QlError {
  @equityfx.BlackVolTermStructure::black_vol_time(
    self.black_curve_,
    option_time,
    strike,
    extrapolate=true,
  )
}

///|
pub impl OptionletVolatilityStructure for CapletVarianceCurve with fn smile_section_impl_time(
  self,
  option_time,
) raise @base.QlError {
  let atm_volatility = @equityfx.BlackVolTermStructure::black_vol_time(
    self.black_curve_,
    option_time,
    0.05,
    extrapolate=true,
  )
  @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    atm_volatility,
    self.day_counter(),
  )
}
