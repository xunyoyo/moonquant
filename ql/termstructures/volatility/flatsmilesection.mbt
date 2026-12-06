// Ported from QuantLib v1.44 ql/termstructures/volatility/flatsmilesection.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/flatsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2015 Peter Caspers

///|
pub struct FlatSmileSection {
  base_ : SmileSectionBase
  volatility_ : Double
  atm_level_ : Double
}

///|
pub fn FlatSmileSection::with_exercise_time(
  exercise_time : Double,
  volatility : Double,
  day_counter : @time.DayCounter,
  atm_level? : Double,
  volatility_type? : VolatilityType,
  shift? : Double,
) -> FlatSmileSection raise @base.QlError {
  {
    base_: SmileSectionBase::with_exercise_time(
      exercise_time,
      day_counter~,
      volatility_type=volatility_type.unwrap_or(ShiftedLognormal),
      shift=shift.unwrap_or(0.0),
    ),
    volatility_: volatility,
    atm_level_: atm_level.unwrap_or(@base.QL_MAX_REAL),
  }
}

///|
pub fn FlatSmileSection::with_exercise_date(
  exercise_date : @time.Date,
  volatility : Double,
  day_counter : @time.DayCounter,
  reference_date~ : @time.Date = @base.null(),
  atm_level? : Double,
  volatility_type? : VolatilityType,
  shift? : Double,
) -> FlatSmileSection raise @base.QlError {
  {
    base_: SmileSectionBase::with_exercise_date(
      exercise_date,
      day_counter~,
      reference_date~,
      volatility_type=volatility_type.unwrap_or(ShiftedLognormal),
      shift=shift.unwrap_or(0.0),
    ),
    volatility_: volatility,
    atm_level_: atm_level.unwrap_or(@base.QL_MAX_REAL),
  }
}

///|
pub fn FlatSmileSection::min_strike(self : FlatSmileSection) -> Double {
  @base.QL_MIN_REAL - self.base_.shift()
}

///|
pub fn FlatSmileSection::max_strike(_self : FlatSmileSection) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn FlatSmileSection::atm_level(self : FlatSmileSection) -> Double {
  self.atm_level_
}

///|
pub fn FlatSmileSection::base(self : FlatSmileSection) -> SmileSectionBase {
  self.base_
}

///|
pub fn FlatSmileSection::volatility_impl(
  self : FlatSmileSection,
  _strike : Double,
) -> Double {
  self.volatility_
}

///|
impl @observe.Observable for FlatSmileSection with fn node(self) {
  self.base_.node()
}

///|
pub impl SmileSection for FlatSmileSection with fn min_strike(self) {
  @base.QL_MIN_REAL - self.base_.shift()
}

///|
pub impl SmileSection for FlatSmileSection with fn max_strike(self) {
  @base.QL_MAX_REAL
}

///|
pub impl SmileSection for FlatSmileSection with fn atm_level(self) raise @base.QlError {
  self.atm_level_
}

///|
pub impl SmileSection for FlatSmileSection with fn base(self) {
  self.base_
}

///|
pub impl SmileSection for FlatSmileSection with fn volatility_impl(self, strike) raise @base.QlError {
  self.volatility_
}
