// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/coxingersollross.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/coxingersollross.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2021 Magnus Mencke

///|
pub struct CoxIngersollRoss {
  priv model_base : @models.CalibratedModelBase
}

///|
pub fn CoxIngersollRoss::new(
  r0~ : Double = 0.05,
  theta~ : Double = 0.1,
  k~ : Double = 0.1,
  sigma~ : Double = 0.1,
  with_feller_constraint~ : Bool = true,
) -> CoxIngersollRoss raise {
  let positive = @optimization.PositiveConstraint::new()
  let sigma_constraint = if with_feller_constraint {
    @optimization.Constraint::new(implementation=CirVolatilityConstraint::{
      k,
      theta,
    })
  } else {
    positive
  }
  let theta_parameter = @models.ConstantParameter::with_value(theta, positive)
  let k_parameter = @models.ConstantParameter::with_value(k, positive)
  let sigma_parameter = @models.ConstantParameter::with_value(
    sigma, sigma_constraint,
  )
  let r0_parameter = @models.ConstantParameter::with_value(r0, positive)
  let theta_parameter = @models.ParameterLike::parameter(theta_parameter)
  let k_parameter = @models.ParameterLike::parameter(k_parameter)
  let sigma_parameter = @models.ParameterLike::parameter(sigma_parameter)
  let r0_parameter = @models.ParameterLike::parameter(r0_parameter)
  let model_base = @models.CalibratedModelBase::new(4)
  model_base.set_arguments([
    theta_parameter, k_parameter, sigma_parameter, r0_parameter,
  ])
  { model_base, }
}

///|
priv struct CirVolatilityConstraint {
  k : Double
  theta : Double
}

///|
impl @optimization.ConstraintImpl for CirVolatilityConstraint with fn is_satisfied(
  self,
  params,
) {
  let sigma = params[0]
  sigma > 0.0 && sigma * sigma < 2.0 * self.k * self.theta
}

///|
pub fn CoxIngersollRoss::theta(self : CoxIngersollRoss) -> Double raise {
  self.model_base.arguments()[0].value(0.0)
}

///|
pub fn CoxIngersollRoss::k(self : CoxIngersollRoss) -> Double raise {
  self.model_base.arguments()[1].value(0.0)
}

///|
pub fn CoxIngersollRoss::sigma(self : CoxIngersollRoss) -> Double raise {
  self.model_base.arguments()[2].value(0.0)
}

///|
pub fn CoxIngersollRoss::x0(self : CoxIngersollRoss) -> Double raise {
  self.model_base.arguments()[3].value(0.0)
}

///|
pub struct CoxIngersollRossDynamics {
  priv base : @shortrate.ShortRateDynamicsBase
}

///|
pub fn CoxIngersollRossDynamics::new(
  theta : Double,
  k : Double,
  sigma : Double,
  x0 : Double,
) -> CoxIngersollRossDynamics raise @base.QlError {
  let process : &@processes.StochasticProcess1D = @core.CoxIngersollRossProcess::new(
    k,
    sigma,
    x0~,
    level=theta,
  )
  { base: @shortrate.ShortRateDynamicsBase::new(process), }
}

///|
pub impl @shortrate.ShortRateDynamics for CoxIngersollRossDynamics with fn base(
  self,
) {
  self.base
}

///|
pub impl @shortrate.ShortRateDynamics for CoxIngersollRossDynamics with fn variable(
  _self,
  _time,
  rate,
) {
  rate
}

///|
pub impl @shortrate.ShortRateDynamics for CoxIngersollRossDynamics with fn short_rate(
  _self,
  _time,
  state,
) {
  state
}

///|
pub impl @observe.Observable for CoxIngersollRoss with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.CalibratedModel for CoxIngersollRoss with fn calibrated_model_base(
  self,
) {
  self.model_base
}

///|
pub impl @models.ShortRateModel for CoxIngersollRoss with fn tree(self, grid) raise {
  let dynamics = CoxIngersollRossDynamics::new(
    self.theta(),
    self.k(),
    self.sigma(),
    self.x0(),
  )
  let trinomial = @lattices.TrinomialTree::new(
    @shortrate.ShortRateDynamics::process(dynamics),
    grid,
    is_positive=true,
  )
  @shortrate.ShortRateTree::new(trinomial, dynamics, grid)
}

///|
pub impl @shortrate.OneFactorModel for CoxIngersollRoss with fn dynamics(self) raise {
  CoxIngersollRossDynamics::new(self.theta(), self.k(), self.sigma(), self.x0())
}

///|
pub impl @shortrate.OneFactorAffineModel for CoxIngersollRoss with fn a(
  self,
  t,
  maturity,
) raise {
  let k = self.k()
  let theta = self.theta()
  let sigma = self.sigma()
  let sigma2 = sigma * sigma
  let h = (k * k + 2.0 * sigma2).sqrt()
  let numerator = 2.0 * h * @math.exp(0.5 * (k + h) * (maturity - t))
  let denominator = 2.0 * h + (k + h) * (@math.exp((maturity - t) * h) - 1.0)
  @math.exp(@math.ln(numerator / denominator) * 2.0 * k * theta / sigma2)
}

///|
pub impl @shortrate.OneFactorAffineModel for CoxIngersollRoss with fn b(
  self,
  t,
  maturity,
) raise {
  let k = self.k()
  let sigma = self.sigma()
  let h = (k * k + 2.0 * sigma * sigma).sqrt()
  let temp = @math.exp((maturity - t) * h) - 1.0
  2.0 * temp / (2.0 * h + (k + h) * temp)
}

///|
pub impl @models.AffineModel for CoxIngersollRoss with fn discount(self, t) raise {
  @shortrate.OneFactorAffineModel::affine_discount(self, t)
}

///|
pub impl @models.AffineModel for CoxIngersollRoss with fn discount_bond(
  self,
  now,
  maturity,
  factors,
) raise {
  @shortrate.OneFactorAffineModel::affine_discount_bond(
    self, now, maturity, factors,
  )
}

///|
pub impl @models.AffineModel for CoxIngersollRoss with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  @base.ql_require(strike > 0.0, "strike must be positive")
  let x0 = self.x0()
  let discount_t = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
    self, 0.0, maturity, x0,
  )
  let discount_s = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
    self, 0.0, bond_maturity, x0,
  )
  if maturity < @base.QL_EPSILON {
    match option_type {
      @valuation.Call => (discount_s - strike).max(0.0)
      @valuation.Put => (strike - discount_s).max(0.0)
    }
  } else {
    let k = self.k()
    let theta = self.theta()
    let sigma = self.sigma()
    let sigma2 = sigma * sigma
    let h = (k * k + 2.0 * sigma2).sqrt()
    let bond_b = @shortrate.OneFactorAffineModel::b(
      self, maturity, bond_maturity,
    )
    let rho = 2.0 * h / (sigma2 * (@math.exp(h * maturity) - 1.0))
    let psi = (k + h) / sigma2
    let df = 4.0 * k * theta / sigma2
    let ncp_s = 2.0 *
      rho *
      rho *
      x0 *
      @math.exp(h * maturity) /
      (rho + psi + bond_b)
    let ncp_t = 2.0 * rho * rho * x0 * @math.exp(h * maturity) / (rho + psi)
    let distribution_s = @distributions.NonCentralCumulativeChiSquareDistribution::new(
      df, ncp_s,
    )
    let distribution_t = @distributions.NonCentralCumulativeChiSquareDistribution::new(
      df, ncp_t,
    )
    let z = @math.ln(
        @shortrate.OneFactorAffineModel::a(self, maturity, bond_maturity) /
        strike,
      ) /
      bond_b
    let call = discount_s *
      distribution_s.evaluate(2.0 * z * (rho + psi + bond_b)) -
      strike * discount_t * distribution_t.evaluate(2.0 * z * (rho + psi))
    match option_type {
      @valuation.Call => call
      @valuation.Put => call - discount_s + strike * discount_t
    }
  }
}
