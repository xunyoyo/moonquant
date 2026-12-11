// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmvolmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmvolmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Shared protected size and argument state for Libor volatility models.
pub struct LmVolatilityModelBase {
  size_ : Int32
  mut arguments_ : Array[@models.Parameter]
}

///|
pub fn LmVolatilityModelBase::new(
  size : Int32,
  argument_count : Int32,
) -> LmVolatilityModelBase {
  {
    size_: size,
    arguments_: Array::make(argument_count, @models.Parameter::new()),
  }
}

///|
pub fn LmVolatilityModelBase::size(self : LmVolatilityModelBase) -> Int32 {
  self.size_
}

///|
/// Protected C++ `arguments_` state used by derived volatility models.
pub fn LmVolatilityModelBase::arguments(
  self : LmVolatilityModelBase,
) -> Array[@models.Parameter] {
  self.arguments_
}

///|
/// Replaces protected parameter state and rebuilds derived arguments.
pub fn LmVolatilityModelBase::set_params(
  self : LmVolatilityModelBase,
  arguments : Array[@models.Parameter],
) -> Unit raise @base.QlError {
  self.arguments_ = arguments.copy()
}

///|
/// Caplet volatility model.
pub(open) trait LmVolatilityModel {
  fn base(Self) -> LmVolatilityModelBase
  fn volatility(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn generate_arguments(Self) -> Unit
  fn size(Self) -> Int32 = _
  fn params(Self) -> Array[@models.Parameter] = _
  fn setParams(Self, Array[@models.Parameter]) -> Unit raise @base.QlError = _
  fn volatility_at(Self, Int32, Double, @linear_algebra.QlArray) -> Double raise @base.QlError = _
  fn integratedVariance(Self, Int32, Int32, Double, @linear_algebra.QlArray) -> Double raise @base.QlError = _
}

///|

///|
impl LmVolatilityModel with fn size(self) {
  self.base().size()
}

///|
impl LmVolatilityModel with fn params(self) {
  self.base().arguments()
}

///|
impl LmVolatilityModel with fn setParams(self, arguments) raise @base.QlError {
  self.base().set_params(arguments)
  self.generate_arguments()
}

///|
/// Inefficient C++ fallback. Derived models can provide a direct implementation.
impl LmVolatilityModel with fn volatility_at(self, i, time, state) raise @base.QlError {
  self.volatility(time, state)[i]
}

///|
impl LmVolatilityModel with fn integratedVariance(_, _, _, _, _) raise @base.QlError {
  @base.ql_fail("integratedVariance() method is not supported")
}
