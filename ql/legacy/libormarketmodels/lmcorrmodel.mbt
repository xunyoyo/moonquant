// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmcorrmodel.hpp.
// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmcorrmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Shared protected size and argument state for Libor correlation models.
pub struct LmCorrelationModelBase {
  size_ : Int32
  mut arguments_ : Array[@models.Parameter]
}

///|
pub fn LmCorrelationModelBase::new(
  size : Int32,
  argument_count : Int32,
) -> LmCorrelationModelBase {
  {
    size_: size,
    arguments_: Array::make(argument_count, @models.Parameter::new()),
  }
}

///|
pub fn LmCorrelationModelBase::size(self : LmCorrelationModelBase) -> Int32 {
  self.size_
}

///|
/// Protected C++ `arguments_` state used by derived correlation models.
pub fn LmCorrelationModelBase::arguments(
  self : LmCorrelationModelBase,
) -> Array[@models.Parameter] {
  self.arguments_
}

///|
/// Replaces protected parameter state before the derived model rebuilds its arguments.
pub fn LmCorrelationModelBase::set_params(
  self : LmCorrelationModelBase,
  arguments : Array[@models.Parameter],
) -> Unit raise @base.QlError {
  self.arguments_ = arguments.copy()
}

///|
/// Libor forward correlation model.
pub(open) trait LmCorrelationModel {
  fn base(Self) -> LmCorrelationModelBase
  fn correlation(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError
  fn generate_arguments(Self) -> Unit
  fn size(Self) -> Int32 = _
  fn factors(Self) -> Int32 = _
  fn params(Self) -> Array[@models.Parameter] = _
  fn setParams(Self, Array[@models.Parameter]) -> Unit raise @base.QlError = _
  fn isTimeIndependent(Self) -> Bool = _
  fn pseudo_sqrt(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError = _
  fn correlation_at(Self, Int32, Int32, Double, @linear_algebra.QlArray) -> Double raise @base.QlError = _
}

///|

///|
impl LmCorrelationModel with fn size(self) {
  self.base().size()
}

///|
impl LmCorrelationModel with fn factors(self) {
  self.size()
}

///|
impl LmCorrelationModel with fn params(self) {
  self.base().arguments()
}

///|
impl LmCorrelationModel with fn setParams(self, arguments) raise @base.QlError {
  self.base().set_params(arguments)
  self.generate_arguments()
}

///|
impl LmCorrelationModel with fn isTimeIndependent(_) {
  false
}

///|
impl LmCorrelationModel with fn pseudo_sqrt(self, time, state) raise @base.QlError {
  @optimization.pseudoSqrt(
    self.correlation(time, state),
    salvaging_algorithm=@optimization.SalvagingAlgorithmType::Spectral,
  )
}

///|
impl LmCorrelationModel with fn correlation_at(self, i, j, time, state) raise @base.QlError {
  self.correlation(time, state)[(i, j)]
}
