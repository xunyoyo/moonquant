// Ported from QuantLib v1.44 ql/models/equity/piecewisetimedependenthestonmodel.hpp.
// Ported from QuantLib v1.44 ql/models/equity/piecewisetimedependenthestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Heston model with piecewise constant time dependent parameters.
pub struct PiecewiseTimeDependentHestonModel {
  priv calibrated_model : @models.CalibratedModelBase
  priv s0_ : @observe.Handle[&@quotes.Quote]
  priv risk_free_rate_ : @observe.Handle[&@yield.YieldTermStructure]
  priv dividend_yield_ : @observe.Handle[&@yield.YieldTermStructure]
  priv time_grid_ : @lattice.TimeGrid
}

///|
/// C++ Parameter copies its values and shares its implementation and constraint.
fn copy_model_parameter(
  source : @models.Parameter,
) -> @models.Parameter raise @base.QlError {
  let values = source.params()
  let copy = @models.Parameter::with_implementation(
    values.length(),
    source.implementation(),
    source.constraint(),
  ) catch {
    error => @base.ql_fail(error.to_string())
  }
  for i in 0..<values.length() {
    copy.set_param(i, values[i])
  }
  copy
}

///|
/// Creates a time dependent Heston model and observes its market inputs.
pub fn PiecewiseTimeDependentHestonModel::new(
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  s0 : @observe.Handle[&@quotes.Quote],
  v0 : Double,
  theta : @models.Parameter,
  kappa : @models.Parameter,
  sigma : @models.Parameter,
  rho : @models.Parameter,
  time_grid : @lattice.TimeGrid,
) -> PiecewiseTimeDependentHestonModel raise @base.QlError {
  let calibrated_model = @models.CalibratedModelBase::new(5)
  let arguments = calibrated_model.arguments()
  arguments[0] = copy_model_parameter(theta)
  arguments[1] = copy_model_parameter(kappa)
  arguments[2] = copy_model_parameter(sigma)
  arguments[3] = copy_model_parameter(rho)
  arguments[4] = constant_model_parameter(
    v0,
    @optimization.PositiveConstraint::new(),
  )
  calibrated_model.set_arguments(arguments)
  @observe.Node::register_with(
    calibrated_model.node(),
    @observe.Observable::node(s0),
  )
  @observe.Node::register_with(
    calibrated_model.node(),
    @observe.Observable::node(risk_free_rate),
  )
  @observe.Node::register_with(
    calibrated_model.node(),
    @observe.Observable::node(dividend_yield),
  )
  {
    calibrated_model,
    s0_: s0,
    risk_free_rate_: risk_free_rate,
    dividend_yield_: dividend_yield,
    time_grid_: time_grid,
  }
}

///|
pub fn PiecewiseTimeDependentHestonModel::theta(
  self : PiecewiseTimeDependentHestonModel,
  time : Double,
) -> Double raise {
  self.calibrated_model.arguments()[0].value(time)
}

///|
pub fn PiecewiseTimeDependentHestonModel::kappa(
  self : PiecewiseTimeDependentHestonModel,
  time : Double,
) -> Double raise {
  self.calibrated_model.arguments()[1].value(time)
}

///|
pub fn PiecewiseTimeDependentHestonModel::sigma(
  self : PiecewiseTimeDependentHestonModel,
  time : Double,
) -> Double raise {
  self.calibrated_model.arguments()[2].value(time)
}

///|
pub fn PiecewiseTimeDependentHestonModel::rho(
  self : PiecewiseTimeDependentHestonModel,
  time : Double,
) -> Double raise {
  self.calibrated_model.arguments()[3].value(time)
}

///|
pub fn PiecewiseTimeDependentHestonModel::v0(
  self : PiecewiseTimeDependentHestonModel,
) -> Double raise {
  self.calibrated_model.arguments()[4].value(0.0)
}

///|
pub fn PiecewiseTimeDependentHestonModel::s0(
  self : PiecewiseTimeDependentHestonModel,
) -> Double raise @base.QlError {
  self.s0_.get().value()
}

///|
pub fn PiecewiseTimeDependentHestonModel::time_grid(
  self : PiecewiseTimeDependentHestonModel,
) -> @lattice.TimeGrid {
  self.time_grid_
}

///|
pub fn PiecewiseTimeDependentHestonModel::dividend_yield(
  self : PiecewiseTimeDependentHestonModel,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.dividend_yield_
}

///|
pub fn PiecewiseTimeDependentHestonModel::risk_free_rate(
  self : PiecewiseTimeDependentHestonModel,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free_rate_
}

///|
pub impl @models.CalibratedModel for PiecewiseTimeDependentHestonModel with fn calibrated_model_base(
  self,
) {
  self.calibrated_model
}

///|
pub impl @observe.Observable for PiecewiseTimeDependentHestonModel with fn node(
  self,
) {
  self.calibrated_model.node()
}
