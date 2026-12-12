// Ported from QuantLib v1.44 ql/legacy/libormarketmodels/lmconstwrappercorrmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Klaus Spanderen

///|
/// Constant wrapper around a correlation model.
pub struct LmConstWrapperCorrelationModel {
  base : LmCorrelationModelBase
  model : &LmCorrelationModel
}

///|
pub fn LmConstWrapperCorrelationModel::new(model : &LmCorrelationModel) -> Self {
  {
    base: LmCorrelationModelBase::new(LmCorrelationModel::size(model), 0),
    model,
  }
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn base(
  self,
) {
  self.base
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn generate_arguments(
  _,
) {
  ()
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn correlation(
  self,
  time,
  state,
) raise @base.QlError {
  LmCorrelationModel::correlation(self.model, time, state)
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn pseudo_sqrt(
  self,
  time,
  state,
) raise @base.QlError {
  LmCorrelationModel::pseudo_sqrt(self.model, time, state)
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn correlation_at(
  self,
  i,
  j,
  time,
  state,
) raise @base.QlError {
  LmCorrelationModel::correlation_at(self.model, i, j, time, state)
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn factors(
  self,
) {
  LmCorrelationModel::factors(self.model)
}

///|
pub impl LmCorrelationModel for LmConstWrapperCorrelationModel with fn isTimeIndependent(
  self,
) {
  LmCorrelationModel::isTimeIndependent(self.model)
}
