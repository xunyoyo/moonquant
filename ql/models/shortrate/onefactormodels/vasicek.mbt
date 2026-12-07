// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/vasicek.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/vasicek.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2007 StatPro Italia srl

///|
pub struct Vasicek {
  priv model_base : @models.CalibratedModelBase
  priv mut r0 : Double
}

///|
pub fn Vasicek::new(
  r0~ : Double = 0.05,
  a~ : Double = 0.1,
  b~ : Double = 0.05,
  sigma~ : Double = 0.01,
  lambda~ : Double = 0.0,
) -> Vasicek raise {
  let positive = @optimization.PositiveConstraint::new()
  let unconstrained = @optimization.NoConstraint::new()
  let a_parameter = @models.ConstantParameter::with_value(a, positive)
  let b_parameter = @models.ConstantParameter::with_value(b, unconstrained)
  let sigma_parameter = @models.ConstantParameter::with_value(sigma, positive)
  let lambda_parameter = @models.ConstantParameter::with_value(
    lambda, unconstrained,
  )
  let a_parameter = @models.ParameterLike::parameter(a_parameter)
  let b_parameter = @models.ParameterLike::parameter(b_parameter)
  let sigma_parameter = @models.ParameterLike::parameter(sigma_parameter)
  let lambda_parameter = @models.ParameterLike::parameter(lambda_parameter)
  let model_base = @models.CalibratedModelBase::new(4)
  model_base.set_arguments([
    a_parameter, b_parameter, sigma_parameter, lambda_parameter,
  ])
  { model_base, r0, }
}

///|
pub fn Vasicek::a(self : Vasicek) -> Double raise {
  self.model_base.arguments()[0].value(0.0)
}

///|
pub fn Vasicek::b(self : Vasicek) -> Double raise {
  self.model_base.arguments()[1].value(0.0)
}

///|
pub fn Vasicek::lambda(self : Vasicek) -> Double raise {
  self.model_base.arguments()[3].value(0.0)
}

///|
pub fn Vasicek::sigma(self : Vasicek) -> Double raise {
  self.model_base.arguments()[2].value(0.0)
}

///|
pub fn Vasicek::r0(self : Vasicek) -> Double {
  self.r0
}

///|
pub fn Vasicek::set_r0(self : Vasicek, r0 : Double) -> Unit {
  self.r0 = r0
  self.model_base.node().touch()
}

///|
priv struct VasicekDynamics {
  base : @shortrate.ShortRateDynamicsBase
  mean : Double
}

///|
fn Vasicek::vasicek_dynamics(self : Vasicek) -> VasicekDynamics raise {
  let a = self.a()
  let b = self.b()
  let sigma = self.sigma()
  let process : &@processes.StochasticProcess1D = @core.OrnsteinUhlenbeckProcess::new(
    a,
    sigma,
    x0=self.r0 - b,
  )
  { base: @shortrate.ShortRateDynamicsBase::new(process), mean: b, }
}

///|
impl @shortrate.ShortRateDynamics for VasicekDynamics with fn base(self) {
  self.base
}

///|
impl @shortrate.ShortRateDynamics for VasicekDynamics with fn variable(
  self,
  _time,
  rate,
) {
  rate - self.mean
}

///|
impl @shortrate.ShortRateDynamics for VasicekDynamics with fn short_rate(
  self,
  _time,
  state,
) {
  state + self.mean
}

///|
pub impl @observe.Observable for Vasicek with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.CalibratedModel for Vasicek with fn calibrated_model_base(self) {
  self.model_base
}

///|
pub impl @models.ShortRateModel for Vasicek with fn tree(self, grid) raise {
  @shortrate.OneFactorModel::one_factor_tree(self, grid)
}

///|
pub impl @shortrate.OneFactorModel for Vasicek with fn dynamics(self) raise {
  self.vasicek_dynamics()
}

///|
pub impl @shortrate.OneFactorAffineModel for Vasicek with fn a(
  self,
  t,
  maturity,
) raise {
  let a = self.a()
  let sigma = self.sigma()
  let tau = maturity - t
  if a < @base.QL_EPSILON.sqrt() {
    let sigma2 = sigma * sigma
    @math.exp(
      -0.5 * self.lambda() * sigma * tau * tau + sigma2 * tau * tau * tau / 6.0,
    )
  } else {
    let sigma2 = sigma * sigma
    let bond_b = @shortrate.OneFactorAffineModel::b(self, t, maturity)
    @math.exp(
      (self.b() + self.lambda() * sigma / a - 0.5 * sigma2 / (a * a)) *
      (bond_b - tau) -
      0.25 * sigma2 * bond_b * bond_b / a,
    )
  }
}

///|
pub impl @shortrate.OneFactorAffineModel for Vasicek with fn b(
  self,
  t,
  maturity,
) {
  let a = self.a()
  if a < @base.QL_EPSILON.sqrt() {
    maturity - t
  } else {
    (1.0 - @math.exp(-a * (maturity - t))) / a
  }
}

///|
pub impl @models.AffineModel for Vasicek with fn discount(self, t) raise {
  @shortrate.OneFactorAffineModel::affine_discount(self, t)
}

///|
pub impl @models.AffineModel for Vasicek with fn discount_bond(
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
pub impl @models.AffineModel for Vasicek with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  let a = self.a()
  let sigma = self.sigma()
  let bond_b = @shortrate.OneFactorAffineModel::b(self, maturity, bond_maturity)
  let std_dev = if maturity.abs() < @base.QL_EPSILON {
    0.0
  } else if a < @base.QL_EPSILON.sqrt() {
    sigma * bond_b * maturity.sqrt()
  } else {
    sigma * bond_b * (0.5 * (1.0 - @math.exp(-2.0 * a * maturity)) / a).sqrt()
  }
  let forward = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
    self,
    0.0,
    bond_maturity,
    self.r0,
  )
  let strike_price = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
      self,
      0.0,
      maturity,
      self.r0,
    ) *
    strike
  @formulas.black_formula(option_type, strike_price, forward, std_dev)
}
