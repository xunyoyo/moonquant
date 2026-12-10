// Ported from QuantLib v1.44 ql/experimental/credit/recoveryratemodel.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/recoveryratemodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Jose Aparicio

///|
pub struct RecoveryRateModelBase {
  node : @observe.Node
}

///|
pub fn RecoveryRateModelBase::new() -> RecoveryRateModelBase {
  { node: @observe.Node::new(), }
}

///|
pub fn RecoveryRateModelBase::node(
  self : RecoveryRateModelBase,
) -> @observe.Node {
  self.node
}

///|
pub(open) trait RecoveryRateModel: @observe.Observable {
  fn recovery_rate_model_base(Self) -> RecoveryRateModelBase
  fn applies_to_seniority(Self, Seniority) -> Bool
  /// Protected calculation hook in C++, exposed for derived models (K0016).
  fn recovery_value_impl(Self, @time.Date, DefaultProbKey) -> Double raise @base.QlError
  fn recovery_value(Self, @time.Date, default_key? : DefaultProbKey) -> Double raise @base.QlError = _
}

///|
impl RecoveryRateModel with fn recovery_value(self, default_date, default_key?) raise @base.QlError {
  self.recovery_value_impl(
    default_date,
    default_key.unwrap_or(DefaultProbKey::empty()),
  )
}

///|
pub struct ConstantRecoveryModel {
  priv base : RecoveryRateModelBase
  priv quote : @observe.Handle[RecoveryRateQuote]
}

///|
pub fn ConstantRecoveryModel::new(
  quote : @observe.Handle[RecoveryRateQuote],
) -> ConstantRecoveryModel raise @base.QlError {
  let base = RecoveryRateModelBase::new()
  base.node.register_with(@observe.Observable::node(quote))
  { base, quote, }
}

///|
pub fn ConstantRecoveryModel::with_recovery(
  recovery : Double,
  seniority? : Seniority,
) -> ConstantRecoveryModel raise @base.QlError {
  let recovery_quote = RecoveryRateQuote::new(
    value=recovery,
    seniority=seniority.unwrap_or(NoSeniority),
  )
  let quote = @observe.Handle::new(fn(value : RecoveryRateQuote) {
    @observe.Observable::node(value)
  })
  quote.link_to(Some(recovery_quote))
  { base: RecoveryRateModelBase::new(), quote, }
}

///|
pub fn ConstantRecoveryModel::update(self : ConstantRecoveryModel) -> Unit {
  self.base.node.touch()
}

///|
pub fn ConstantRecoveryModel::recovery_value(
  self : ConstantRecoveryModel,
  default_date : @time.Date,
  default_key? : DefaultProbKey,
) -> Double raise @base.QlError {
  RecoveryRateModel::recovery_value(self, default_date, default_key?)
}

///|
pub fn ConstantRecoveryModel::applies_to_seniority(
  self : ConstantRecoveryModel,
  seniority : Seniority,
) -> Bool {
  RecoveryRateModel::applies_to_seniority(self, seniority)
}

///|
pub impl RecoveryRateModel for ConstantRecoveryModel with fn recovery_rate_model_base(
  self,
) {
  self.base
}

///|
pub impl RecoveryRateModel for ConstantRecoveryModel with fn applies_to_seniority(
  _self,
  _seniority,
) {
  true
}

///|
pub impl RecoveryRateModel for ConstantRecoveryModel with fn recovery_value_impl(
  self,
  _default_date,
  _default_key,
) raise @base.QlError {
  self.quote.get().value()
}

///|
pub impl @observe.Observable for ConstantRecoveryModel with fn node(self) {
  self.base.node
}
