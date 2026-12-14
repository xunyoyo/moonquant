// Ported from QuantLib v1.44 ql/termstructures/volatility/zabrsmilesection.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
/// Evaluation tags for a ZABR smile section.
pub(all) enum ZabrEvaluation {
  ZabrShortMaturityLognormal
  ZabrShortMaturityNormal
  ZabrLocalVolatility
  ZabrFullFd
}

///|
/// A shifted-lognormal smile backed by short-maturity expansions or finite differences.
pub struct ZabrSmileSection {
  priv base_ : @volatility.SmileSectionBase
  priv model_ : ZabrModel
  priv pricing_ : ZabrPricing
}

///|
priv enum ZabrPricing {
  ShortMaturityLognormal
  ShortMaturityNormal
  FiniteDifference(ZabrCallPriceCurve)
}

///|
priv struct ZabrCallPriceCurve {
  interpolation : @interpolations.Interpolation
  last_strike : Double
  a : Double
  b : Double
}

///|
/// Builds the smile for a fixed time to expiry, with parameters in alpha, beta,
/// nu, rho, gamma order. Moneyness and refinement apply to the FD evaluations.
pub fn ZabrSmileSection::with_exercise_time(
  exercise_time : Double,
  forward : Double,
  zabr_parameters : ArrayView[Double],
  evaluation : ZabrEvaluation,
  moneyness~ : ArrayView[Double] = [],
  fd_refinement~ : Int32 = 5,
) -> ZabrSmileSection raise @base.QlError {
  let base = @volatility.SmileSectionBase::with_exercise_time(exercise_time)
  ZabrSmileSection::from_base(
    base, forward, zabr_parameters, evaluation, moneyness, fd_refinement,
  )
}

///|
/// Builds the smile for an expiry date using the current evaluation date.
pub fn ZabrSmileSection::with_exercise_date(
  exercise_date : @time.Date,
  forward : Double,
  zabr_parameters : ArrayView[Double],
  evaluation : ZabrEvaluation,
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  moneyness~ : ArrayView[Double] = [],
  fd_refinement~ : Int32 = 5,
) -> ZabrSmileSection raise @base.QlError {
  let base = @volatility.SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter~,
  )
  ZabrSmileSection::from_base(
    base, forward, zabr_parameters, evaluation, moneyness, fd_refinement,
  )
}

///|
fn ZabrSmileSection::from_base(
  base : @volatility.SmileSectionBase,
  forward : Double,
  params : ArrayView[Double],
  evaluation : ZabrEvaluation,
  moneyness : ArrayView[Double],
  fd_refinement : Int32,
) -> ZabrSmileSection raise @base.QlError {
  // The short-maturity constructors also need five parameters to index safely.
  @base.ql_require(
    params.length() >= 5,
    "zabr expects 5 parameters (alpha,beta,nu,rho,gamma) but (\{params.length()}) given",
  )
  let model = ZabrModel::new(
    base.exercise_time(),
    forward,
    params[0],
    params[1],
    params[2],
    params[3],
    params[4],
  )
  let pricing = match evaluation {
    ZabrShortMaturityLognormal => ShortMaturityLognormal
    ZabrShortMaturityNormal => ShortMaturityNormal
    ZabrLocalVolatility | ZabrFullFd => {
      @base.ql_require(fd_refinement >= 0, "fd refinement must be non negative")
      let strikes = zabr_refined_strikes(forward, moneyness, fd_refinement)
      let prices = if evaluation is ZabrLocalVolatility {
        model.fd_price_vector(strikes)
      } else {
        [
          for strike in strikes => model.full_fd_price(strike)
        ]
      }
      FiniteDifference(ZabrCallPriceCurve::new(forward, strikes, prices))
    }
  }
  { base_: base, model_: model, pricing_: pricing, }
}

///|
fn zabr_refined_strikes(
  forward : Double,
  moneyness : ArrayView[Double],
  fd_refinement : Int32,
) -> Array[Double] {
  let money : ArrayView[Double] = if moneyness.is_empty() {
    [
      0.0, 0.01, 0.05, 0.10, 0.25, 0.40, 0.50, 0.60, 0.70, 0.80, 0.90, 1.0, 1.25,
      1.5, 1.75, 2.0, 5.0, 7.5, 10.0, 15.0, 20.0,
    ]
  } else {
    moneyness
  }
  let strikes = []
  for multiple in money {
    let strike = multiple * forward
    if strike > 0.0 {
      if strikes.last() is Some(previous) {
        for i in 0..<fd_refinement {
          strikes.push(
            previous +
            (i + 1).to_double() *
            (strike - previous) /
            (fd_refinement.to_double() + 1.0),
          )
        }
      }
      strikes.push(strike)
    }
  }
  strikes
}

///|
fn ZabrCallPriceCurve::new(
  forward : Double,
  strikes : Array[Double],
  prices : Array[Double],
) -> ZabrCallPriceCurve raise @base.QlError {
  strikes.insert(0, 0.0)
  prices.insert(0, forward)
  let interpolation = @interpolations.MonotonicCubicNaturalSpline::new(
    strikes, prices,
  )
  interpolation.enable_extrapolation()
  let last_strike = interpolation.x_max()
  let eps = 1.0e-5
  let c0 = interpolation.call(last_strike)
  let c0p = (interpolation.call(last_strike - eps) - c0) / eps
  let a = c0p / c0
  let b = @core_math.ln(c0) + a * last_strike
  { interpolation, last_strike, a, b, }
}

///|
pub fn ZabrSmileSection::min_strike(_self : ZabrSmileSection) -> Double {
  0.0
}

///|
pub fn ZabrSmileSection::max_strike(_self : ZabrSmileSection) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn ZabrSmileSection::atm_level(self : ZabrSmileSection) -> Double {
  self.model_.forward()
}

///|
pub fn ZabrSmileSection::model(self : ZabrSmileSection) -> ZabrModel {
  self.model_
}

///|
pub fn ZabrSmileSection::option_price(
  self : ZabrSmileSection,
  strike : Double,
  option_type~ : @volatility.OptionType = Call,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  let forward = self.model_.forward()
  match self.pricing_ {
    ShortMaturityLognormal =>
      @volatility.SmileSection::option_price(
        ZabrLognormalSmile(self),
        strike,
        option_type~,
        discount~,
      )
    ShortMaturityNormal => {
      let vol = self.model_.normal_volatility(strike)
      let time = @volatility.SmileSection::exercise_time(self)
      @formulas.bachelier_black_formula(
        zabr_formula_option_type(option_type),
        strike,
        forward,
        vol * time.sqrt(),
        discount~,
      )
    }
    FiniteDifference(curve) => {
      let call = if strike <= curve.last_strike {
        curve.interpolation.call(strike)
      } else {
        @core_math.exp(-curve.a * strike + curve.b)
      }
      match option_type {
        Call => call * discount
        Put => (call - (forward - strike)) * discount
      }
    }
  }
}

///|
fn zabr_formula_option_type(
  option_type : @volatility.OptionType,
) -> @valuation.OptionType {
  match option_type {
    Call => Call
    Put => Put
  }
}

///|
/// Computes the volatility at a strike. This corresponds to the protected
/// C++ method used by the smile and its subclasses.
pub fn ZabrSmileSection::volatility_impl(
  self : ZabrSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  match self.pricing_ {
    ShortMaturityLognormal => {
      let strike = if 1.0e-6 < strike { strike } else { 1.0e-6 }
      self.model_.lognormal_volatility(strike)
    }
    ShortMaturityNormal | FiniteDifference(_) =>
      try {
        let forward = self.model_.forward()
        let option_type : @volatility.OptionType = if strike >= forward {
          Call
        } else {
          Put
        }
        // The public price dispatches to the section's own evaluation mode.
        // QuantLib returns zero if pricing or Black inversion throws.
        let price = self.option_price(strike, option_type~)
        let std_dev = @formulas.black_formula_implied_std_dev(
          zabr_formula_option_type(option_type),
          strike,
          forward,
          price,
        )
        std_dev / @volatility.SmileSection::exercise_time(self).sqrt()
      } catch {
        _ => 0.0
      }
  }
}

///|
pub impl @observe.Observable for ZabrSmileSection with fn node(self) {
  self.base_.node()
}

///|
pub impl @volatility.SmileSection for ZabrSmileSection with fn base(self) {
  self.base_
}

///|
pub impl @volatility.SmileSection for ZabrSmileSection with fn min_strike(self) {
  ZabrSmileSection::min_strike(self)
}

///|
pub impl @volatility.SmileSection for ZabrSmileSection with fn max_strike(self) {
  ZabrSmileSection::max_strike(self)
}

///|
pub impl @volatility.SmileSection for ZabrSmileSection with fn atm_level(self) raise @base.QlError {
  ZabrSmileSection::atm_level(self)
}

///|
pub impl @volatility.SmileSection for ZabrSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  ZabrSmileSection::volatility_impl(self, strike)
}

///|
pub impl @volatility.SmileSection for ZabrSmileSection with fn option_price(
  self,
  strike,
  option_type?,
  discount?,
) raise @base.QlError {
  ZabrSmileSection::option_price(
    self,
    strike,
    option_type=option_type.unwrap_or(Call),
    discount=discount.unwrap_or(1.0),
  )
}

///|
/// Uses the default SmileSection price for the lognormal evaluation.
priv struct ZabrLognormalSmile(ZabrSmileSection)

///|
impl @observe.Observable for ZabrLognormalSmile with fn node(self) {
  self.0.base_.node()
}

///|
impl @volatility.SmileSection for ZabrLognormalSmile with fn base(self) {
  self.0.base_
}

///|
impl @volatility.SmileSection for ZabrLognormalSmile with fn min_strike(self) {
  self.0.min_strike()
}

///|
impl @volatility.SmileSection for ZabrLognormalSmile with fn max_strike(self) {
  self.0.max_strike()
}

///|
impl @volatility.SmileSection for ZabrLognormalSmile with fn atm_level(self) raise @base.QlError {
  self.0.atm_level()
}

///|
impl @volatility.SmileSection for ZabrLognormalSmile with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.0.volatility_impl(strike)
}
