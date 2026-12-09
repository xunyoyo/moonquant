// Ported from QuantLib v1.44 ql/models/equity/gjrgarchmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/gjrgarchmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Yee Man Chan

///|
/// GJR-GARCH model for the stochastic volatility of an asset.
pub struct GJRGARCHModel {
  priv calibrated_model : @models.CalibratedModelBase
  priv mut process_ : @heston.GJRGARCHProcess
  priv mut market_revision : UInt64
}

///|
/// The C++ header only forward-declares this nested constraint.
priv struct GJRGARCHVolatilityConstraint(Unit)

///|
impl @optimization.ConstraintImpl for GJRGARCHVolatilityConstraint with fn is_satisfied(
  _self,
  params,
) {
  params[2] + params[3] >= 0.0
}

///|
pub fn GJRGARCHModel::new(
  process : @heston.GJRGARCHProcess,
) -> GJRGARCHModel raise @base.QlError {
  let calibrated_model = @models.CalibratedModelBase::new(6)
  let positive = @optimization.PositiveConstraint::new()
  let unit_interval = @optimization.BoundaryConstraint::new(0.0, 1.0)
  calibrated_model.set_arguments([
    equity_model_parameter(process.omega(), positive),
    equity_model_parameter(process.alpha(), unit_interval),
    equity_model_parameter(process.beta(), unit_interval),
    equity_model_parameter(
      process.gamma(),
      @optimization.BoundaryConstraint::new(-1.0, 1.0),
    ),
    equity_model_parameter(process.lambda(), @optimization.NoConstraint::new()),
    equity_model_parameter(process.v0(), positive),
  ])
  let model : GJRGARCHModel = {
    calibrated_model,
    process_: process,
    market_revision: 0UL,
  }
  model.rebuild_process()
  let node = calibrated_model.node()
  node.register_with(@observe.Observable::node(process.riskFreeRate()))
  node.register_with(@observe.Observable::node(process.dividendYield()))
  node.register_with(@observe.Observable::node(process.s0()))
  model
}

///|
pub fn GJRGARCHModel::omega(self : GJRGARCHModel) -> Double raise {
  self.calibrated_model.arguments()[0].value(0.0)
}

///|
pub fn GJRGARCHModel::alpha(self : GJRGARCHModel) -> Double raise {
  self.calibrated_model.arguments()[1].value(0.0)
}

///|
pub fn GJRGARCHModel::beta(self : GJRGARCHModel) -> Double raise {
  self.calibrated_model.arguments()[2].value(0.0)
}

///|
pub fn GJRGARCHModel::gamma(self : GJRGARCHModel) -> Double raise {
  self.calibrated_model.arguments()[3].value(0.0)
}

///|
pub fn GJRGARCHModel::lambda(self : GJRGARCHModel) -> Double raise {
  self.calibrated_model.arguments()[4].value(0.0)
}

///|
pub fn GJRGARCHModel::v0(self : GJRGARCHModel) -> Double raise {
  self.calibrated_model.arguments()[5].value(0.0)
}

///|
fn gjrgarch_market_revision(process : @heston.GJRGARCHProcess) -> UInt64 {
  let risk_free = @observe.Observable::node(process.riskFreeRate()).verify()
  let dividend = @observe.Observable::node(process.dividendYield()).verify()
  let spot = @observe.Observable::node(process.s0()).verify()
  risk_free.max(dividend).max(spot)
}

///|
pub fn GJRGARCHModel::process(self : GJRGARCHModel) -> @heston.GJRGARCHProcess {
  // Sample market changes on access in the pull observer graph (K0046).
  if self.market_revision != gjrgarch_market_revision(self.process_) {
    @models.CalibratedModel::generate_arguments(self)
  }
  self.process_
}

///|
fn GJRGARCHModel::rebuild_process(
  self : GJRGARCHModel,
) -> Unit raise @base.QlError {
  let process = self.process_
  self.process_ = @base.ql_wrap(() => {
    @heston.GJRGARCHProcess::new(
      process.riskFreeRate(),
      process.dividendYield(),
      process.s0(),
      self.v0(),
      self.omega(),
      self.alpha(),
      self.beta(),
      self.gamma(),
      self.lambda(),
      days_per_year=process.daysPerYear(),
    )
  })
  self.market_revision = gjrgarch_market_revision(self.process_)
}

///|
pub impl @observe.Observable for GJRGARCHModel with fn node(self) {
  self.calibrated_model.node()
}

///|
pub impl @models.CalibratedModel for GJRGARCHModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
pub impl @models.CalibratedModel for GJRGARCHModel with fn constraint(self) {
  @optimization.CompositeConstraint::new(
    self.calibrated_model.constraint(),
    @optimization.Constraint::new(
      implementation=GJRGARCHVolatilityConstraint(()),
    ),
  )
}

///|
/// Regenerates the process through the protected QuantLib hook.
pub impl @models.CalibratedModel for GJRGARCHModel with fn generate_arguments(
  self,
) {
  self.rebuild_process() catch {
    _ => ()
  }
}
