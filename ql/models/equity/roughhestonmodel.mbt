// Ported from QuantLib v1.44 ql/models/equity/roughhestonmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/roughhestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
/// Rough Heston model for the stochastic volatility of an asset.
pub struct RoughHestonModel {
  priv calibrated_model : @models.CalibratedModelBase
  priv mut process_ : @heston.HestonProcess
  priv mut market_revision : UInt64
}

///|
/// Initializes the six constant model parameters from a Heston process.
pub fn RoughHestonModel::new(
  process : @heston.HestonProcess,
  hurst : Double,
) -> RoughHestonModel raise @base.QlError {
  let calibrated_model = @models.CalibratedModelBase::new(6)
  let arguments = calibrated_model.arguments()
  arguments[0] = constant_model_parameter(
    process.theta(),
    @optimization.PositiveConstraint::new(),
  )
  arguments[1] = constant_model_parameter(
    process.kappa(),
    @optimization.PositiveConstraint::new(),
  )
  arguments[2] = constant_model_parameter(
    process.sigma(),
    @optimization.PositiveConstraint::new(),
  )
  arguments[3] = constant_model_parameter(
    process.rho(),
    @optimization.BoundaryConstraint::new(-1.0, 1.0),
  )
  arguments[4] = constant_model_parameter(
    process.v0(),
    @optimization.PositiveConstraint::new(),
  )
  arguments[5] = constant_model_parameter(
    hurst,
    @optimization.BoundaryConstraint::new(0.0, 0.5),
  )
  calibrated_model.set_arguments(arguments)
  let model : RoughHestonModel = {
    calibrated_model,
    process_: process,
    market_revision: heston_market_revision(process),
  }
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
pub fn RoughHestonModel::theta(self : RoughHestonModel) -> Double raise {
  self.calibrated_model.arguments()[0].value(0.0)
}

///|
pub fn RoughHestonModel::kappa(self : RoughHestonModel) -> Double raise {
  self.calibrated_model.arguments()[1].value(0.0)
}

///|
pub fn RoughHestonModel::sigma(self : RoughHestonModel) -> Double raise {
  self.calibrated_model.arguments()[2].value(0.0)
}

///|
pub fn RoughHestonModel::rho(self : RoughHestonModel) -> Double raise {
  self.calibrated_model.arguments()[3].value(0.0)
}

///|
pub fn RoughHestonModel::v0(self : RoughHestonModel) -> Double raise {
  self.calibrated_model.arguments()[4].value(0.0)
}

///|
pub fn RoughHestonModel::hurst(self : RoughHestonModel) -> Double raise {
  self.calibrated_model.arguments()[5].value(0.0)
}

///|
pub fn RoughHestonModel::process(
  self : RoughHestonModel,
) -> @heston.HestonProcess {
  if self.market_revision != heston_market_revision(self.process_) {
    @models.CalibratedModel::generate_arguments(self)
  }
  self.process_
}

///|
pub impl @models.CalibratedModel for RoughHestonModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
pub impl @models.CalibratedModel for RoughHestonModel with fn generate_arguments(
  self,
) {
  self.process_ = @heston.HestonProcess::new(
    self.process_.risk_free_rate(),
    self.process_.dividend_yield(),
    self.process_.s0(),
    self.v0(),
    self.kappa(),
    self.theta(),
    self.sigma(),
    self.rho(),
  ) catch {
    _ => return
  }
  self.market_revision = heston_market_revision(self.process_)
}

///|
pub impl @observe.Observable for RoughHestonModel with fn node(self) {
  self.calibrated_model.node()
}
