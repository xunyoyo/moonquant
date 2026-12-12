// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmconstwrappervolmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Constant wrapper around a volatility model.
pub struct LmConstWrapperVolatilityModel {
  base : LmVolatilityModelBase
  model : &LmVolatilityModel
}

///|
pub fn LmConstWrapperVolatilityModel::new(model : &LmVolatilityModel) -> Self {
  {
    base: LmVolatilityModelBase::new(LmVolatilityModel::size(model), 0),
    model,
  }
}

///|
pub impl LmVolatilityModel for LmConstWrapperVolatilityModel with fn base(self) {
  self.base
}

///|
pub impl LmVolatilityModel for LmConstWrapperVolatilityModel with fn generate_arguments(
  _,
) {
  ()
}

///|
pub impl LmVolatilityModel for LmConstWrapperVolatilityModel with fn volatility(
  self,
  time,
  state,
) raise @base.QlError {
  LmVolatilityModel::volatility(self.model, time, state)
}

///|
// The v1.44 scalar overload is non-const. Through LmVolatilityModel,
// the inherited scalar slot instead indexes the wrapper's vector result.
pub fn LmConstWrapperVolatilityModel::volatility_at(
  self : Self,
  i : Int32,
  time : Double,
  state : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  LmVolatilityModel::volatility_at(self.model, i, time, state)
}

///|
pub impl LmVolatilityModel for LmConstWrapperVolatilityModel with fn integratedVariance(
  self,
  i,
  j,
  time,
  state,
) raise @base.QlError {
  LmVolatilityModel::integratedVariance(self.model, i, j, time, state)
}
