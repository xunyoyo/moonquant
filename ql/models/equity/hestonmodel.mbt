// Ported from QuantLib v1.44 ql/models/equity/hestonmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/hestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen

///|
/// Heston model for the stochastic volatility of an asset.
pub struct HestonModel {
  priv calibrated_model : @models.CalibratedModelBase
  priv mut process_ : @heston.HestonProcess
  priv mut market_revision : UInt64
}

///|
/// K0046: sample the three observed handles when the process is requested.
fn heston_market_revision(process : @heston.HestonProcess) -> UInt64 {
  let risk_free = @observe.Observable::node(process.risk_free_rate()).verify()
  let dividend = @observe.Observable::node(process.dividend_yield()).verify()
  let spot = @observe.Observable::node(process.s0()).verify()
  risk_free.max(dividend).max(spot)
}

///|
/// Feller condition constraint exposed as `HestonModel::FellerConstraint` in
/// QuantLib. MoonBit models the nested C++ type as a package-level type.
pub struct FellerConstraint(Unit)

///|
pub fn FellerConstraint::new() -> FellerConstraint {
  FellerConstraint(())
}

///|
/// Wraps this constraint in the optimization API's constraint value.
pub fn FellerConstraint::as_constraint(
  self : FellerConstraint,
) -> @optimization.Constraint {
  @optimization.Constraint::new(implementation=self)
}

///|
pub fn FellerConstraint::test_parameters(
  self : FellerConstraint,
  params : @linear_algebra.QlArray,
) -> Bool raise @base.QlError {
  @optimization.ConstraintImpl::is_satisfied(self, params)
}

///|
pub impl @optimization.ConstraintImpl for FellerConstraint with fn is_satisfied(
  _self,
  params,
) raise @base.QlError {
  let theta = params[0]
  let kappa = params[1]
  let sigma = params[2]
  sigma >= 0.0 && sigma * sigma < 2.0 * kappa * theta
}

///|
fn constant_model_parameter(
  value : Double,
  constraint : @optimization.Constraint,
) -> @models.Parameter raise @base.QlError {
  let parameter = @models.ConstantParameter::with_value(value, constraint) catch {
    _ => @base.ql_fail("invalid model parameter")
  }
  @models.ParameterLike::parameter(parameter)
}

///|
/// Initializes model parameters from the underlying Heston process.
pub fn HestonModel::new(
  process : @heston.HestonProcess,
) -> HestonModel raise @base.QlError {
  let calibrated_model = @models.CalibratedModelBase::new(5)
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
  calibrated_model.set_arguments(arguments)
  let model : HestonModel = {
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
  @models.CalibratedModel::generate_arguments(model)
  model
}

///|
/// Variance mean reversion level.
pub fn HestonModel::theta(self : HestonModel) -> Double raise {
  self.calibrated_model.arguments()[0].value(0.0)
}

///|
/// Variance mean reversion speed.
pub fn HestonModel::kappa(self : HestonModel) -> Double raise {
  self.calibrated_model.arguments()[1].value(0.0)
}

///|
/// Volatility of volatility.
pub fn HestonModel::sigma(self : HestonModel) -> Double raise {
  self.calibrated_model.arguments()[2].value(0.0)
}

///|
/// Correlation between the asset and variance processes.
pub fn HestonModel::rho(self : HestonModel) -> Double raise {
  self.calibrated_model.arguments()[3].value(0.0)
}

///|
/// Initial variance.
pub fn HestonModel::v0(self : HestonModel) -> Double raise {
  self.calibrated_model.arguments()[4].value(0.0)
}

///|
/// Returns the process currently parameterized by the model.
pub fn HestonModel::process(self : HestonModel) -> @heston.HestonProcess {
  if self.market_revision != heston_market_revision(self.process_) {
    @models.CalibratedModel::generate_arguments(self)
  }
  self.process_
}

///|
/// Rebuilds the process after calibrated parameters change.
pub impl @models.CalibratedModel for HestonModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
pub impl @models.CalibratedModel for HestonModel with fn generate_arguments(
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
pub impl @observe.Observable for HestonModel with fn node(self) {
  self.calibrated_model.node()
}
