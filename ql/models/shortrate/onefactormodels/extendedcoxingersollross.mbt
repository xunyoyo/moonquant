// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/extendedcoxingersollross.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/extendedcoxingersollross.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2021 Magnus Mencke

///|
/// CIR with an analytical term-structure fitting parameter.
pub struct ExtendedCoxIngersollRoss {
  priv cir : CoxIngersollRoss
  priv term_structure_base : @models.TermStructureConsistentModelBase
  priv mut phi : ExtendedCoxFittingParameterImpl
}

///|
pub fn ExtendedCoxIngersollRoss::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  theta~ : Double = 0.1,
  k~ : Double = 0.1,
  sigma~ : Double = 0.1,
  x0~ : Double = 0.05,
  with_feller_constraint~ : Bool = true,
) -> ExtendedCoxIngersollRoss raise {
  let cir = CoxIngersollRoss::new(
    r0=x0,
    theta~,
    k~,
    sigma~,
    with_feller_constraint~,
  )
  let phi = ExtendedCoxFittingParameterImpl::{
    term_structure,
    theta,
    k,
    sigma,
    x0,
  }
  let model_base = @models.CalibratedModel::calibrated_model_base(cir)
  model_base.node().register_with(@observe.Observable::node(term_structure))
  {
    cir,
    term_structure_base: @models.TermStructureConsistentModelBase::new(
      term_structure,
    ),
    phi,
  }
}

///|
priv struct ExtendedCoxFittingParameterImpl {
  term_structure : @observe.Handle[&@yield.YieldTermStructure]
  theta : Double
  k : Double
  sigma : Double
  x0 : Double
}

///|
impl @models.ParameterImpl for ExtendedCoxFittingParameterImpl with fn value(
  self,
  _params,
  time,
) raise {
  self.shift(time)
}

///|
fn ExtendedCoxFittingParameterImpl::shift(
  self : Self,
  time : Double,
) -> Double raise @base.QlError {
  let forward_rate = @yield.YieldTermStructure::forward_rate_times(
    self.term_structure.get(),
    time,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let h = (self.k * self.k + 2.0 * self.sigma * self.sigma).sqrt()
  let expth = @math.exp(time * h)
  let temp = 2.0 * h + (self.k + h) * (expth - 1.0)
  forward_rate -
  2.0 * self.k * self.theta * (expth - 1.0) / temp -
  self.x0 * 4.0 * h * h * expth / (temp * temp)
}

///|
priv struct ExtendedCoxDynamics {
  base : @shortrate.ShortRateDynamicsBase
  phi : @models.Parameter
}

///|
impl @shortrate.ShortRateDynamics for ExtendedCoxDynamics with fn base(self) {
  self.base
}

///|
impl @shortrate.ShortRateDynamics for ExtendedCoxDynamics with fn variable(
  self,
  time,
  rate,
) raise {
  rate - self.phi.value(time)
}

///|
impl @shortrate.ShortRateDynamics for ExtendedCoxDynamics with fn short_rate(
  self,
  time,
  state,
) raise {
  state + self.phi.value(time)
}

///|
fn extended_cox_dynamics(
  phi : @models.Parameter,
  cir : CoxIngersollRoss,
) -> ExtendedCoxDynamics raise {
  let dynamics = CoxIngersollRossDynamics::new(
    cir.theta(),
    cir.k(),
    cir.sigma(),
    cir.x0(),
  )
  { base: @shortrate.ShortRateDynamics::base(dynamics), phi, }
}

///|
pub impl @observe.Observable for ExtendedCoxIngersollRoss with fn node(self) {
  @observe.Observable::node(self.cir)
}

///|
pub impl @models.CalibratedModel for ExtendedCoxIngersollRoss with fn calibrated_model_base(
  self,
) {
  @models.CalibratedModel::calibrated_model_base(self.cir)
}

///|
/// Regenerates the analytical fitting parameter (protected in QuantLib).
pub impl @models.CalibratedModel for ExtendedCoxIngersollRoss with fn generate_arguments(
  self,
) {
  let params = @models.CalibratedModel::params(self)
  self.phi = {
    term_structure: self.phi.term_structure,
    theta: params[0],
    k: params[1],
    sigma: params[2],
    x0: params[3],
  }
}

///|
pub impl @models.TermStructureConsistentModel for ExtendedCoxIngersollRoss with fn term_structure_base(
  self,
) {
  self.term_structure_base
}

///|
pub impl @models.TermStructureConsistentModel for ExtendedCoxIngersollRoss with fn node(
  self,
) {
  @observe.Observable::node(self)
}

///|
pub impl @models.ShortRateModel for ExtendedCoxIngersollRoss with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.ShortRateModel for ExtendedCoxIngersollRoss with fn tree(
  self,
  grid,
) raise {
  @shortrate.OneFactorModel::one_factor_tree(self, grid)
}

///|
pub impl @shortrate.OneFactorModel for ExtendedCoxIngersollRoss with fn one_factor_tree(
  self,
  grid,
) raise {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  )
  let numerical = @models.NumericalImpl::new(term_structure)
  let fitting = @models.TermStructureFittingParameter::with_implementation(
    numerical,
  )
  let fitting_parameter = @models.ParameterLike::parameter(fitting)
  let dynamics = extended_cox_dynamics(fitting_parameter, self.cir)
  let trinomial = @lattices.TrinomialTree::new(
    @shortrate.ShortRateDynamics::process(dynamics),
    grid,
    is_positive=true,
  )
  @shortrate.ShortRateTree::new_fitted(trinomial, dynamics, numerical, grid)
}

///|
pub impl @shortrate.OneFactorModel for ExtendedCoxIngersollRoss with fn dynamics(
  self,
) raise {
  let fitting = @models.TermStructureFittingParameter::with_implementation(
    self.phi,
  )
  extended_cox_dynamics(@models.ParameterLike::parameter(fitting), self.cir)
}

///|
pub impl @shortrate.OneFactorAffineModel for ExtendedCoxIngersollRoss with fn a(
  self,
  t,
  maturity,
) raise {
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  ).get()
  let pt = term_structure.discount_time(t)
  let ps = term_structure.discount_time(maturity)
  let a = @shortrate.OneFactorAffineModel::a(self.cir, t, maturity)
  let b = @shortrate.OneFactorAffineModel::b(self.cir, t, maturity)
  let phi = self.phi.shift(t)
  a *
  @math.exp(b * phi) *
  self.scaled_cir_discount(ps, t) /
  self.scaled_cir_discount(pt, maturity)
}

///|
fn ExtendedCoxIngersollRoss::scaled_cir_discount(
  self : Self,
  scale : Double,
  maturity : Double,
) -> Double raise {
  let a = @shortrate.OneFactorAffineModel::a(self.cir, 0.0, maturity)
  let b = @shortrate.OneFactorAffineModel::b(self.cir, 0.0, maturity)
  scale * a * @math.exp(-b * self.cir.x0())
}

///|
pub impl @shortrate.OneFactorAffineModel for ExtendedCoxIngersollRoss with fn b(
  self,
  t,
  maturity,
) raise {
  @shortrate.OneFactorAffineModel::b(self.cir, t, maturity)
}

///|
pub impl @models.AffineModel for ExtendedCoxIngersollRoss with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.AffineModel for ExtendedCoxIngersollRoss with fn discount(
  self,
  time,
) raise {
  @shortrate.OneFactorAffineModel::affine_discount(self, time)
}

///|
pub impl @models.AffineModel for ExtendedCoxIngersollRoss with fn discount_bond(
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
pub impl @models.AffineModel for ExtendedCoxIngersollRoss with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  @base.ql_require(strike > 0.0, "strike must be positive")
  let term_structure = @models.TermStructureConsistentModelBase::term_structure(
    self.term_structure_base,
  ).get()
  let discount_t = term_structure.discount_time(maturity)
  let discount_s = term_structure.discount_time(bond_maturity)
  if maturity < @base.QL_EPSILON {
    match option_type {
      @valuation.Call => (discount_s - strike).max(0.0)
      @valuation.Put => (strike - discount_s).max(0.0)
    }
  } else {
    let sigma = self.cir.sigma()
    let sigma2 = sigma * sigma
    let k = self.cir.k()
    let h = (k * k + 2.0 * sigma2).sqrt()
    let r0 = @yield.YieldTermStructure::forward_rate_times(
      term_structure,
      0.0,
      0.0,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ).rate()
    let bond_b = @shortrate.OneFactorAffineModel::b(
      self, maturity, bond_maturity,
    )
    let rho = 2.0 * h / (sigma2 * (@math.exp(h * maturity) - 1.0))
    let psi = (k + h) / sigma2
    let df = 4.0 * k * self.cir.theta() / sigma2
    let phi0 = self.phi.shift(0.0)
    let ncps = 2.0 *
      rho *
      rho *
      (r0 - phi0) *
      @math.exp(h * maturity) /
      (rho + psi + bond_b)
    let ncpt = 2.0 *
      rho *
      rho *
      (r0 - phi0) *
      @math.exp(h * maturity) /
      (rho + psi)
    let chis = @distributions.NonCentralCumulativeChiSquareDistribution::new(
      df, ncps,
    )
    let chit = @distributions.NonCentralCumulativeChiSquareDistribution::new(
      df, ncpt,
    )
    let discount_shift = self.scaled_cir_discount(discount_t, bond_maturity) /
      self.scaled_cir_discount(discount_s, maturity)
    let z = (
        @math.ln(
          @shortrate.OneFactorAffineModel::a(self.cir, maturity, bond_maturity) /
          strike,
        ) -
        @math.ln(discount_shift)
      ) /
      bond_b
    let call = discount_s * chis.evaluate(2.0 * z * (rho + psi + bond_b)) -
      strike * discount_t * chit.evaluate(2.0 * z * (rho + psi))
    match option_type {
      @valuation.Call => call
      @valuation.Put => call - discount_s + strike * discount_t
    }
  }
}
