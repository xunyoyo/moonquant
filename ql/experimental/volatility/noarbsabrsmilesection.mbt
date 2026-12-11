// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabrsmilesection.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/noarbsabrsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
pub struct NoArbSabrSmileSection {
  priv base_ : @vol_base.SmileSectionBase
  priv model_ : NoArbSabrModel
}

///|
pub fn NoArbSabrSmileSection::with_exercise_time(
  exercise_time : Double,
  forward : Double,
  parameters : Array[Double],
  shift~ : Double = 0.0,
  volatility_type~ : @vol_base.VolatilityType = ShiftedLognormal,
) -> NoArbSabrSmileSection raise {
  let base = @vol_base.SmileSectionBase::with_exercise_time(
    exercise_time,
    volatility_type~,
  )
  NoArbSabrSmileSection::from_base(base, forward, parameters, shift)
}

///|
pub fn NoArbSabrSmileSection::with_exercise_date(
  exercise_date : @time.Date,
  forward : Double,
  parameters : Array[Double],
  day_counter~ : @time.DayCounter = @daycounters.Actual365Fixed::new().to_day_counter(),
  shift~ : Double = 0.0,
  volatility_type~ : @vol_base.VolatilityType = ShiftedLognormal,
) -> NoArbSabrSmileSection raise {
  let base = @vol_base.SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter~,
    volatility_type~,
  )
  NoArbSabrSmileSection::from_base(base, forward, parameters, shift)
}

///|
fn NoArbSabrSmileSection::from_base(
  base_ : @vol_base.SmileSectionBase,
  forward : Double,
  parameters : Array[Double],
  shift : Double,
) -> NoArbSabrSmileSection raise {
  @base.ql_require(
    parameters.length() >= 4,
    "sabr expects 4 parameters (alpha,beta,nu,rho)",
  )
  @base.ql_require(forward > 0.0, "forward must be positive")
  @base.ql_require(
    shift == 0.0,
    "shift must be zero, other shifts are not implemented yet",
  )
  let model_ = NoArbSabrModel::new(
    base_.exercise_time(),
    forward,
    parameters[0],
    parameters[1],
    parameters[2],
    parameters[3],
  )
  { base_, model_, }
}

///|
pub fn NoArbSabrSmileSection::model(
  self : NoArbSabrSmileSection,
) -> NoArbSabrModel {
  self.model_
}

///|
pub fn NoArbSabrSmileSection::atm_level(self : NoArbSabrSmileSection) -> Double {
  self.model_.forward()
}

///|
pub fn NoArbSabrSmileSection::min_strike(
  _self : NoArbSabrSmileSection,
) -> Double {
  0.0
}

///|
pub fn NoArbSabrSmileSection::max_strike(
  _self : NoArbSabrSmileSection,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn NoArbSabrSmileSection::option_price(
  self : NoArbSabrSmileSection,
  strike : Double,
  option_type~ : @vol_base.OptionType = Call,
  discount~ : Double = 1.0,
) -> Double raise @base.QlError {
  @base.ql_wrap(() => {
    let call = self.model_.option_price(strike)
    discount *
    (match option_type {
      Call => call
      Put => call - (self.atm_level() - strike)
    })
  })
}

///|
pub fn NoArbSabrSmileSection::digital_option_price(
  self : NoArbSabrSmileSection,
  strike : Double,
  option_type~ : @vol_base.OptionType = Call,
  discount~ : Double = 1.0,
  gap? : Double,
) -> Double raise @base.QlError {
  ignore(gap)
  @base.ql_wrap(() => {
    let call = self.model_.digital_option_price(strike)
    discount *
    (match option_type {
      Call => call
      Put => 1.0 - call
    })
  })
}

///|
pub fn NoArbSabrSmileSection::density(
  self : NoArbSabrSmileSection,
  strike : Double,
  discount~ : Double = 1.0,
  gap? : Double,
) -> Double raise @base.QlError {
  ignore(gap)
  discount * self.model_.density(strike)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn volatility_impl(
  self,
  strike,
) {
  self.base_.refresh()
  let exercise_time = self.base_.exercise_time()
  let model = self.model_
  let forward = model.forward()
  let option_type : @vol_base.OptionType = if strike >= forward {
    Call
  } else {
    Put
  }
  let formula_type : @valuation.OptionType = if strike >= forward {
    Call
  } else {
    Put
  }
  let implied = try {
    let price = self.option_price(strike, option_type~)
    @formulas.black_formula_implied_std_dev(
      formula_type, strike, forward, price,
    ) /
    exercise_time.sqrt()
  } catch {
    _ => 0.0
  }
  if implied == 0.0 {
    @parametric.unsafe_sabr_volatility(
      strike,
      forward,
      exercise_time,
      model.alpha(),
      model.beta(),
      model.nu(),
      model.rho(),
      volatility_type=@vol_base.SmileSection::volatility_type(self),
    )
  } else {
    implied
  }
}

///|
pub impl @observe.Observable for NoArbSabrSmileSection with fn node(self) {
  self.base_.node()
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn base(self) {
  self.base_
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn atm_level(
  self,
) {
  NoArbSabrSmileSection::atm_level(self)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn min_strike(
  self,
) {
  NoArbSabrSmileSection::min_strike(self)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn max_strike(
  self,
) {
  NoArbSabrSmileSection::max_strike(self)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn option_price(
  self,
  strike,
  option_type~ = Call,
  discount~ = 1.0,
) {
  NoArbSabrSmileSection::option_price(self, strike, option_type~, discount~)
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn digital_option_price(
  self,
  strike,
  option_type~ = Call,
  discount~ = 1.0,
  gap?,
) {
  NoArbSabrSmileSection::digital_option_price(
    self,
    strike,
    option_type~,
    discount~,
    gap?,
  )
}

///|
pub impl @vol_base.SmileSection for NoArbSabrSmileSection with fn density(
  self,
  strike,
  discount~ = 1.0,
  gap?,
) {
  NoArbSabrSmileSection::density(self, strike, discount~, gap?)
}
