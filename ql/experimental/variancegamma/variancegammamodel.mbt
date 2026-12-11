// Ported from QuantLib v1.44 ql/experimental/variancegamma/variancegammamodel.hpp.
// Ported from QuantLib v1.44 ql/experimental/variancegamma/variancegammamodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
/// Calibrated-model wrapper around a Variance-Gamma process.
pub struct VarianceGammaModel {
  priv calibrated_model : @models.CalibratedModelBase
  priv mut process_ : VarianceGammaProcess
  priv mut market_revision : UInt64
}

///|
fn variance_gamma_parameter(
  value : Double,
  constraint : @optimization.Constraint,
) -> @models.Parameter raise @base.QlError {
  let parameter = @base.ql_wrap(() => {
    @models.ConstantParameter::with_value(value, constraint)
  })
  @models.ParameterLike::parameter(parameter)
}

///|
fn variance_gamma_market_revision(process : VarianceGammaProcess) -> UInt64 {
  let risk_free = @observe.Observable::node(process.risk_free_rate()).verify()
  let dividend = @observe.Observable::node(process.dividend_yield()).verify()
  let spot = @observe.Observable::node(process.s0()).verify()
  risk_free.max(dividend).max(spot)
}

///|
pub fn VarianceGammaModel::new(
  process : VarianceGammaProcess,
) -> VarianceGammaModel raise @base.QlError {
  let calibrated_model = @models.CalibratedModelBase::new(3)
  let arguments = calibrated_model.arguments()
  arguments[0] = variance_gamma_parameter(
    process.sigma(),
    @optimization.PositiveConstraint::new(),
  )
  arguments[1] = variance_gamma_parameter(
    process.nu(),
    @optimization.PositiveConstraint::new(),
  )
  arguments[2] = variance_gamma_parameter(
    process.theta(),
    @optimization.NoConstraint::new(),
  )
  calibrated_model.set_arguments(arguments)
  let model : VarianceGammaModel = {
    calibrated_model,
    process_: process,
    market_revision: 0UL,
  }
  @base.ql_wrap(() => model.rebuild_process())
  @observe.Node::register_with(
    calibrated_model.node(),
    @observe.Observable::node(process.risk_free_rate()),
  )
  @observe.Node::register_with(
    calibrated_model.node(),
    @observe.Observable::node(process.dividend_yield()),
  )
  @observe.Node::register_with(
    calibrated_model.node(),
    @observe.Observable::node(process.s0()),
  )
  model
}

///|
pub fn VarianceGammaModel::sigma(self : VarianceGammaModel) -> Double raise {
  self.calibrated_model.arguments()[0].value(0.0)
}

///|
pub fn VarianceGammaModel::nu(self : VarianceGammaModel) -> Double raise {
  self.calibrated_model.arguments()[1].value(0.0)
}

///|
pub fn VarianceGammaModel::theta(self : VarianceGammaModel) -> Double raise {
  self.calibrated_model.arguments()[2].value(0.0)
}

///|
pub fn VarianceGammaModel::process(
  self : VarianceGammaModel,
) -> VarianceGammaProcess {
  // Sample observed market revisions on access (K0046).
  if self.market_revision != variance_gamma_market_revision(self.process_) {
    @models.CalibratedModel::generate_arguments(self)
  }
  self.process_
}

///|
pub impl @observe.Observable for VarianceGammaModel with fn node(self) {
  self.calibrated_model.node()
}

///|
pub impl @models.CalibratedModel for VarianceGammaModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
pub impl @models.CalibratedModel for VarianceGammaModel with fn generate_arguments(
  self,
) {
  self.rebuild_process() catch {
    _ => ()
  }
}

///|
fn VarianceGammaModel::rebuild_process(self : VarianceGammaModel) -> Unit raise {
  self.process_ = VarianceGammaProcess::new(
    self.process_.s0(),
    self.process_.dividend_yield(),
    self.process_.risk_free_rate(),
    self.sigma(),
    self.nu(),
    self.theta(),
  )
  self.market_revision = variance_gamma_market_revision(self.process_)
}
