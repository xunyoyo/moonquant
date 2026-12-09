// Ported from QuantLib v1.44 ql/termstructures/volatility/sabrsmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/sabrsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2015 Peter Caspers

///|
pub struct SabrSmileSection {
  base_ : @volatility.SmileSectionBase
  alpha_ : Double
  beta_ : Double
  nu_ : Double
  rho_ : Double
  forward_ : Double
}

///|
pub fn SabrSmileSection::with_exercise_time(
  exercise_time : Double,
  forward : Double,
  sabr_parameters : Array[Double],
  shift~ : Double = 0.0,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> SabrSmileSection raise @base.QlError {
  let base = @volatility.SmileSectionBase::with_exercise_time(
    exercise_time,
    volatility_type~,
    shift~,
  )
  SabrSmileSection::from_base(base, forward, sabr_parameters)
}

///|
pub fn SabrSmileSection::with_exercise_date(
  exercise_date : @time.Date,
  forward : Double,
  sabr_parameters : Array[Double],
  reference_date? : @time.Date,
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  shift~ : Double = 0.0,
  volatility_type~ : @volatility.VolatilityType = ShiftedLognormal,
) -> SabrSmileSection raise @base.QlError {
  let base = @volatility.SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter~,
    reference_date?,
    volatility_type~,
    shift~,
  )
  SabrSmileSection::from_base(base, forward, sabr_parameters)
}

///|
fn SabrSmileSection::from_base(
  base : @volatility.SmileSectionBase,
  forward : Double,
  sabr_parameters : Array[Double],
) -> SabrSmileSection raise @base.QlError {
  @base.ql_require(
    sabr_parameters.length() >= 4,
    "SABR parameter vector must contain alpha, beta, nu, and rho",
  )
  let alpha = sabr_parameters[0]
  let beta = sabr_parameters[1]
  let nu = sabr_parameters[2]
  let rho = sabr_parameters[3]
  let shift = base.shift()
  if !(forward + shift > 0.0) {
    @base.ql_require(
      false,
      "at the money forward rate + shift must be positive: \{@base.rate(forward)} with shift \{@base.rate(shift)} not allowed",
    )
  }
  validate_sabr_parameters(alpha, beta, nu, rho)
  {
    base_: base,
    alpha_: alpha,
    beta_: beta,
    nu_: nu,
    rho_: rho,
    forward_: forward,
  }
}

///|
pub fn SabrSmileSection::min_strike(self : SabrSmileSection) -> Double {
  -self.base_.shift()
}

///|
pub fn SabrSmileSection::max_strike(_self : SabrSmileSection) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn SabrSmileSection::atm_level(self : SabrSmileSection) -> Double {
  self.forward_
}

///|
pub fn SabrSmileSection::alpha(self : SabrSmileSection) -> Double {
  self.alpha_
}

///|
pub fn SabrSmileSection::beta(self : SabrSmileSection) -> Double {
  self.beta_
}

///|
pub fn SabrSmileSection::nu(self : SabrSmileSection) -> Double {
  self.nu_
}

///|
pub fn SabrSmileSection::rho(self : SabrSmileSection) -> Double {
  self.rho_
}

///|
pub fn SabrSmileSection::base(
  self : SabrSmileSection,
) -> @volatility.SmileSectionBase {
  self.base_
}

///|
/// Computes the volatility at a strike. This corresponds to a protected C++ method.
pub fn SabrSmileSection::volatility_impl(
  self : SabrSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let shift = self.base_.shift()
  let floor = 0.00001 - shift
  let bounded_strike = if floor < strike { strike } else { floor }
  unsafe_shifted_sabr_volatility(
    bounded_strike,
    self.forward_,
    @volatility.SmileSection::exercise_time(self),
    self.alpha_,
    self.beta_,
    self.nu_,
    self.rho_,
    shift,
    volatility_type=@volatility.SmileSection::volatility_type(self),
  )
}

///|
/// Computes total variance at a strike. This corresponds to a protected C++ method.
pub fn SabrSmileSection::variance_impl(
  self : SabrSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let volatility = SabrSmileSection::volatility_impl(self, strike)
  volatility * volatility * @volatility.SmileSection::exercise_time(self)
}

///|
pub impl @observe.Observable for SabrSmileSection with fn node(self) {
  self.base_.node()
}

///|
pub impl @volatility.SmileSection for SabrSmileSection with fn base(self) {
  SabrSmileSection::base(self)
}

///|
pub impl @volatility.SmileSection for SabrSmileSection with fn min_strike(self) {
  SabrSmileSection::min_strike(self)
}

///|
pub impl @volatility.SmileSection for SabrSmileSection with fn max_strike(self) {
  SabrSmileSection::max_strike(self)
}

///|
pub impl @volatility.SmileSection for SabrSmileSection with fn atm_level(self) raise @base.QlError {
  SabrSmileSection::atm_level(self)
}

///|
pub impl @volatility.SmileSection for SabrSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  SabrSmileSection::volatility_impl(self, strike)
}

///|
pub impl @volatility.SmileSection for SabrSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  SabrSmileSection::variance_impl(self, strike)
}
