// Ported from QuantLib v1.44 ql/experimental/volatility/sabrvoltermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 Klaus Spanderen

///|
pub struct SABRVolTermStructure {
  priv base_ : @equityfx.BlackVolTermStructureBase
  priv alpha : Double
  priv beta : Double
  priv gamma : Double
  priv rho : Double
  priv s0 : Double
  priv r : Double
}

///|
pub fn SABRVolTermStructure::new(
  alpha : Double,
  beta : Double,
  gamma : Double,
  rho : Double,
  s0 : Double,
  r : Double,
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
) -> SABRVolTermStructure {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let base_ = @equityfx.BlackVolTermStructureBase::with_reference_date(
    reference_date,
    calendar~,
    day_counter~,
  )
  { base_, alpha, beta, gamma, rho, s0, r, }
}

///|
pub fn SABRVolTermStructure::max_date(
  _self : SABRVolTermStructure,
) -> @time.Date {
  @time.Date::max_date()
}

///|
pub fn SABRVolTermStructure::min_strike(_self : SABRVolTermStructure) -> Double {
  0.0
}

///|
pub fn SABRVolTermStructure::max_strike(_self : SABRVolTermStructure) -> Double {
  @base.QL_MAX_REAL
}

///|
pub impl @equityfx.BlackVolTermStructure for SABRVolTermStructure with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @equityfx.BlackVolTermStructure for SABRVolTermStructure with fn black_vol_impl(
  self,
  time,
  strike,
) {
  let forward = self.s0 * @core_math.exp(self.r * time)
  @parametric.sabr_volatility(
    strike,
    forward,
    time,
    self.alpha,
    self.beta,
    self.gamma,
    self.rho,
  )
}

///|
pub impl @equityfx.BlackVolatilityTermStructure for SABRVolTermStructure

///|
pub impl @observe.Observable for SABRVolTermStructure with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for SABRVolTermStructure with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for SABRVolTermStructure with fn max_date(
  self,
) {
  SABRVolTermStructure::max_date(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for SABRVolTermStructure with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @vol_base.VolatilityTermStructure for SABRVolTermStructure with fn min_strike(
  self,
) {
  SABRVolTermStructure::min_strike(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for SABRVolTermStructure with fn max_strike(
  self,
) {
  SABRVolTermStructure::max_strike(self)
}
