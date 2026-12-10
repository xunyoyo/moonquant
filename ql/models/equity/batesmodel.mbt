// Ported from QuantLib v1.44 ql/models/equity/batesmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/batesmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen

///|
fn equity_model_parameter(
  value : Double,
  constraint : @optimization.Constraint,
) -> @models.Parameter raise @base.QlError {
  @base.ql_wrap(() => {
    @models.ParameterLike::parameter(
      @models.ConstantParameter::with_value(value, constraint),
    )
  })
}

///|
/// Heston stochastic volatility with log-normal jumps.
pub struct BatesModel {
  priv calibrated_model : @models.CalibratedModelBase
  priv mut process_ : @heston.BatesProcess
  priv mut market_revision : UInt64
}

///|
pub fn BatesModel::new(
  process : @heston.BatesProcess,
) -> BatesModel raise @base.QlError {
  let heston = HestonModel::new(process.heston)
  let calibrated_model = @models.CalibratedModel::calibrated_model_base(heston)
  let arguments = calibrated_model.arguments()
  arguments.push(
    equity_model_parameter(process.nu(), @optimization.NoConstraint::new()),
  )
  arguments.push(
    equity_model_parameter(
      process.delta(),
      @optimization.PositiveConstraint::new(),
    ),
  )
  arguments.push(
    equity_model_parameter(
      process.lambda(),
      @optimization.PositiveConstraint::new(),
    ),
  )
  calibrated_model.set_arguments(arguments)
  let model : BatesModel = {
    calibrated_model,
    process_: process,
    market_revision: 0UL,
  }
  model.rebuild_process()
  model
}

///|
/// Returns a Heston view sharing this model's calibrated parameters and node.
pub fn BatesModel::heston_model(self : BatesModel) -> HestonModel {
  let process = self.process().heston
  {
    calibrated_model: self.calibrated_model,
    process_: process,
    market_revision: heston_market_revision(process),
  }
}

///|
pub fn BatesModel::theta(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[0].value(0.0)
}

///|
pub fn BatesModel::kappa(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[1].value(0.0)
}

///|
pub fn BatesModel::sigma(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[2].value(0.0)
}

///|
pub fn BatesModel::rho(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[3].value(0.0)
}

///|
pub fn BatesModel::v0(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[4].value(0.0)
}

///|
pub fn BatesModel::nu(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[5].value(0.0)
}

///|
pub fn BatesModel::delta(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[6].value(0.0)
}

///|
pub fn BatesModel::lambda(self : BatesModel) -> Double raise {
  self.calibrated_model.arguments()[7].value(0.0)
}

///|
/// Keeps the jump process concrete so the inherited accessor retains its dynamics.
pub fn BatesModel::process(self : BatesModel) -> @heston.BatesProcess {
  // Sample market changes on access in the pull observer graph (K0046).
  if self.market_revision != bates_market_revision(self.process_) {
    @models.CalibratedModel::generate_arguments(self)
  }
  self.process_
}

///|
fn BatesModel::rebuild_process(self : BatesModel) -> Unit raise @base.QlError {
  let process = self.process_
  self.process_ = @base.ql_wrap(() => {
    @heston.BatesProcess::new(
      process.risk_free_rate(),
      process.dividend_yield(),
      process.s0(),
      self.v0(),
      self.kappa(),
      self.theta(),
      self.sigma(),
      self.rho(),
      self.lambda(),
      self.nu(),
      self.delta(),
    )
  })
  self.market_revision = bates_market_revision(self.process_)
}

///|
fn bates_market_revision(process : @heston.BatesProcess) -> UInt64 {
  let risk_free = @observe.Observable::node(process.risk_free_rate()).verify()
  let dividend = @observe.Observable::node(process.dividend_yield()).verify()
  let spot = @observe.Observable::node(process.s0()).verify()
  risk_free.max(dividend).max(spot)
}

///|
pub impl @observe.Observable for BatesModel with fn node(self) {
  self.calibrated_model.node()
}

///|
pub impl @models.CalibratedModel for BatesModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
/// Regenerates the jump process through the protected QuantLib hook.
pub impl @models.CalibratedModel for BatesModel with fn generate_arguments(self) {
  self.rebuild_process() catch {
    _ => ()
  }
}

///|
/// Bates model with deterministic mean-reverting jump intensity.
pub struct BatesDetJumpModel {
  priv bates : BatesModel
}

///|
pub fn BatesDetJumpModel::new(
  process : @heston.BatesProcess,
  kappa_lambda~ : Double = 1.0,
  theta_lambda~ : Double = 0.1,
) -> BatesDetJumpModel raise @base.QlError {
  let bates = BatesModel::new(process)
  let calibrated_model = bates.calibrated_model
  let arguments = calibrated_model.arguments()
  arguments.push(
    equity_model_parameter(
      kappa_lambda,
      @optimization.PositiveConstraint::new(),
    ),
  )
  arguments.push(
    equity_model_parameter(
      theta_lambda,
      @optimization.PositiveConstraint::new(),
    ),
  )
  calibrated_model.set_arguments(arguments)
  { bates, }
}

///|
/// Returns the shared Heston parameter view used by the Fourier engine.
pub fn BatesDetJumpModel::heston_model(self : BatesDetJumpModel) -> HestonModel {
  self.bates.heston_model()
}

///|
pub fn BatesDetJumpModel::theta(self : BatesDetJumpModel) -> Double raise {
  self.bates.theta()
}

///|
pub fn BatesDetJumpModel::kappa(self : BatesDetJumpModel) -> Double raise {
  self.bates.kappa()
}

///|
pub fn BatesDetJumpModel::sigma(self : BatesDetJumpModel) -> Double raise {
  self.bates.sigma()
}

///|
pub fn BatesDetJumpModel::rho(self : BatesDetJumpModel) -> Double raise {
  self.bates.rho()
}

///|
pub fn BatesDetJumpModel::v0(self : BatesDetJumpModel) -> Double raise {
  self.bates.v0()
}

///|
pub fn BatesDetJumpModel::nu(self : BatesDetJumpModel) -> Double raise {
  self.bates.nu()
}

///|
pub fn BatesDetJumpModel::delta(self : BatesDetJumpModel) -> Double raise {
  self.bates.delta()
}

///|
pub fn BatesDetJumpModel::lambda(self : BatesDetJumpModel) -> Double raise {
  self.bates.lambda()
}

///|
pub fn BatesDetJumpModel::kappa_lambda(
  self : BatesDetJumpModel,
) -> Double raise {
  self.bates.calibrated_model.arguments()[8].value(0.0)
}

///|
pub fn BatesDetJumpModel::theta_lambda(
  self : BatesDetJumpModel,
) -> Double raise {
  self.bates.calibrated_model.arguments()[9].value(0.0)
}

///|
pub fn BatesDetJumpModel::process(
  self : BatesDetJumpModel,
) -> @heston.BatesProcess {
  self.bates.process()
}

///|
pub impl @observe.Observable for BatesDetJumpModel with fn node(self) {
  @observe.Observable::node(self.bates)
}

///|
pub impl @models.CalibratedModel for BatesDetJumpModel with fn calibrated_model_base(
  self,
) {
  self.bates.calibrated_model
}

///|
pub impl @models.CalibratedModel for BatesDetJumpModel with fn generate_arguments(
  self,
) {
  @models.CalibratedModel::generate_arguments(self.bates)
}

///|
/// Heston stochastic volatility with double-exponential jump parameters.
pub struct BatesDoubleExpModel {
  priv heston : HestonModel
}

///|
pub fn BatesDoubleExpModel::new(
  process : @heston.HestonProcess,
  lambda~ : Double = 0.1,
  nu_up~ : Double = 0.1,
  nu_down~ : Double = 0.1,
  p~ : Double = 0.5,
) -> BatesDoubleExpModel raise @base.QlError {
  let heston = HestonModel::new(process)
  let calibrated_model = heston.calibrated_model
  let arguments = calibrated_model.arguments()
  arguments.push(
    equity_model_parameter(p, @optimization.BoundaryConstraint::new(0.0, 1.0)),
  )
  arguments.push(
    equity_model_parameter(nu_down, @optimization.PositiveConstraint::new()),
  )
  arguments.push(
    equity_model_parameter(nu_up, @optimization.PositiveConstraint::new()),
  )
  arguments.push(
    equity_model_parameter(lambda, @optimization.PositiveConstraint::new()),
  )
  calibrated_model.set_arguments(arguments)
  { heston, }
}

///|
/// Returns the Heston base model sharing this model's calibrated parameters.
pub fn BatesDoubleExpModel::heston_model(
  self : BatesDoubleExpModel,
) -> HestonModel {
  self.heston
}

///|
pub fn BatesDoubleExpModel::theta(self : BatesDoubleExpModel) -> Double raise {
  self.heston.theta()
}

///|
pub fn BatesDoubleExpModel::kappa(self : BatesDoubleExpModel) -> Double raise {
  self.heston.kappa()
}

///|
pub fn BatesDoubleExpModel::sigma(self : BatesDoubleExpModel) -> Double raise {
  self.heston.sigma()
}

///|
pub fn BatesDoubleExpModel::rho(self : BatesDoubleExpModel) -> Double raise {
  self.heston.rho()
}

///|
pub fn BatesDoubleExpModel::v0(self : BatesDoubleExpModel) -> Double raise {
  self.heston.v0()
}

///|
pub fn BatesDoubleExpModel::p(self : BatesDoubleExpModel) -> Double raise {
  self.heston.calibrated_model.arguments()[5].value(0.0)
}

///|
pub fn BatesDoubleExpModel::nu_down(self : BatesDoubleExpModel) -> Double raise {
  self.heston.calibrated_model.arguments()[6].value(0.0)
}

///|
pub fn BatesDoubleExpModel::nu_up(self : BatesDoubleExpModel) -> Double raise {
  self.heston.calibrated_model.arguments()[7].value(0.0)
}

///|
pub fn BatesDoubleExpModel::lambda(self : BatesDoubleExpModel) -> Double raise {
  self.heston.calibrated_model.arguments()[8].value(0.0)
}

///|
pub fn BatesDoubleExpModel::process(
  self : BatesDoubleExpModel,
) -> @heston.HestonProcess {
  self.heston.process()
}

///|
pub impl @observe.Observable for BatesDoubleExpModel with fn node(self) {
  @observe.Observable::node(self.heston)
}

///|
pub impl @models.CalibratedModel for BatesDoubleExpModel with fn calibrated_model_base(
  self,
) {
  self.heston.calibrated_model
}

///|
pub impl @models.CalibratedModel for BatesDoubleExpModel with fn generate_arguments(
  self,
) {
  @models.CalibratedModel::generate_arguments(self.heston)
}

///|
/// Double-exponential jump model with deterministic mean-reverting intensity.
pub struct BatesDoubleExpDetJumpModel {
  priv bates : BatesDoubleExpModel
}

///|
pub fn BatesDoubleExpDetJumpModel::new(
  process : @heston.HestonProcess,
  lambda~ : Double = 0.1,
  nu_up~ : Double = 0.1,
  nu_down~ : Double = 0.1,
  p~ : Double = 0.5,
  kappa_lambda~ : Double = 1.0,
  theta_lambda~ : Double = 0.1,
) -> BatesDoubleExpDetJumpModel raise @base.QlError {
  let bates = BatesDoubleExpModel::new(process, lambda~, nu_up~, nu_down~, p~)
  let calibrated_model = bates.heston.calibrated_model
  let arguments = calibrated_model.arguments()
  arguments.push(
    equity_model_parameter(
      kappa_lambda,
      @optimization.PositiveConstraint::new(),
    ),
  )
  arguments.push(
    equity_model_parameter(
      theta_lambda,
      @optimization.PositiveConstraint::new(),
    ),
  )
  calibrated_model.set_arguments(arguments)
  { bates, }
}

///|
/// Returns the shared Heston parameter view used by the Fourier engine.
pub fn BatesDoubleExpDetJumpModel::heston_model(
  self : BatesDoubleExpDetJumpModel,
) -> HestonModel {
  self.bates.heston_model()
}

///|
pub fn BatesDoubleExpDetJumpModel::theta(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.theta()
}

///|
pub fn BatesDoubleExpDetJumpModel::kappa(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.kappa()
}

///|
pub fn BatesDoubleExpDetJumpModel::sigma(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.sigma()
}

///|
pub fn BatesDoubleExpDetJumpModel::rho(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.rho()
}

///|
pub fn BatesDoubleExpDetJumpModel::v0(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.v0()
}

///|
pub fn BatesDoubleExpDetJumpModel::p(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.p()
}

///|
pub fn BatesDoubleExpDetJumpModel::nu_down(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.nu_down()
}

///|
pub fn BatesDoubleExpDetJumpModel::nu_up(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.nu_up()
}

///|
pub fn BatesDoubleExpDetJumpModel::lambda(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.lambda()
}

///|
pub fn BatesDoubleExpDetJumpModel::kappa_lambda(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.heston.calibrated_model.arguments()[9].value(0.0)
}

///|
pub fn BatesDoubleExpDetJumpModel::theta_lambda(
  self : BatesDoubleExpDetJumpModel,
) -> Double raise {
  self.bates.heston.calibrated_model.arguments()[10].value(0.0)
}

///|
pub fn BatesDoubleExpDetJumpModel::process(
  self : BatesDoubleExpDetJumpModel,
) -> @heston.HestonProcess {
  self.bates.process()
}

///|
pub impl @observe.Observable for BatesDoubleExpDetJumpModel with fn node(self) {
  @observe.Observable::node(self.bates)
}

///|
pub impl @models.CalibratedModel for BatesDoubleExpDetJumpModel with fn calibrated_model_base(
  self,
) {
  self.bates.heston.calibrated_model
}

///|
pub impl @models.CalibratedModel for BatesDoubleExpDetJumpModel with fn generate_arguments(
  self,
) {
  @models.CalibratedModel::generate_arguments(self.bates)
}
