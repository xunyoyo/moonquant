// Ported from QuantLib v1.44 ql/experimental/volatility/svismilesection.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/svismilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
/// Stochastic Volatility Inspired smile section.
pub struct SviSmileSection {
  priv base_ : @vol_base.SmileSectionBase
  priv forward_ : Double
  priv params_ : Array[Double]
}

///|
pub fn SviSmileSection::with_exercise_time(
  exercise_time : Double,
  forward : Double,
  svi_parameters : Array[Double],
) -> SviSmileSection raise @base.QlError {
  let section_base = @vol_base.SmileSectionBase::with_exercise_time(
    exercise_time,
  )
  SviSmileSection::from_base(section_base, forward, svi_parameters)
}

///|
pub fn SviSmileSection::with_exercise_date(
  exercise_date : @time.Date,
  forward : Double,
  svi_parameters : Array[Double],
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
) -> SviSmileSection raise @base.QlError {
  let section_base = @vol_base.SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter~,
  )
  SviSmileSection::from_base(section_base, forward, svi_parameters)
}

///|
fn SviSmileSection::from_base(
  section_base : @vol_base.SmileSectionBase,
  forward : Double,
  svi_parameters : Array[Double],
) -> SviSmileSection raise @base.QlError {
  @base.ql_require(
    section_base.exercise_time() > 0.0,
    "svi expects a strictly positive expiry time",
  )
  @base.ql_require(
    svi_parameters.length() == 5,
    "svi expects 5 parameters (a,b,sigma,rho,m)",
  )
  check_svi_parameters(
    svi_parameters[0],
    svi_parameters[1],
    svi_parameters[2],
    svi_parameters[3],
    svi_parameters[4],
    section_base.exercise_time(),
  )
  { base_: section_base, forward_: forward, params_: svi_parameters.copy(), }
}

///|
pub fn SviSmileSection::min_strike(_self : SviSmileSection) -> Double {
  0.0
}

///|
pub fn SviSmileSection::max_strike(_self : SviSmileSection) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn SviSmileSection::atm_level(self : SviSmileSection) -> Double {
  self.forward_
}

///|
fn SviSmileSection::volatility_impl(
  self : SviSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  self.base_.refresh()
  let log_moneyness = @core_math.ln(max_real(strike, 1.0e-6) / self.forward_)
  let total_variance = svi_total_variance(
    self.params_[0],
    self.params_[1],
    self.params_[2],
    self.params_[3],
    self.params_[4],
    log_moneyness,
  )
  max_real(0.0, total_variance / self.base_.exercise_time()).sqrt()
}

///|
pub impl @vol_base.SmileSection for SviSmileSection with fn base(self) {
  self.base_
}

///|
pub impl @vol_base.SmileSection for SviSmileSection with fn min_strike(self) {
  SviSmileSection::min_strike(self)
}

///|
pub impl @vol_base.SmileSection for SviSmileSection with fn max_strike(self) {
  SviSmileSection::max_strike(self)
}

///|
pub impl @vol_base.SmileSection for SviSmileSection with fn atm_level(self) {
  SviSmileSection::atm_level(self)
}

///|
pub impl @vol_base.SmileSection for SviSmileSection with fn volatility_impl(
  self,
  strike,
) {
  SviSmileSection::volatility_impl(self, strike)
}

///|
pub impl @observe.Observable for SviSmileSection with fn node(self) {
  self.base_.node()
}
