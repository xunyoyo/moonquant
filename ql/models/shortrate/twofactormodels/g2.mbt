// Ported from QuantLib v1.44 ql/models/shortrate/twofactormodels/g2.hpp.
// Ported from QuantLib v1.44 ql/models/shortrate/twofactormodels/g2.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004 Mike Parker
// Copyright (C) 2021 Magnus Mencke

///|
/// Two-factor Gaussian short-rate model with independent mean reversion for
/// each factor, correlated Brownian shocks and a deterministic curve fit.
pub struct G2 {
  priv model_base : @models.CalibratedModelBase
  priv term_structure_base : @models.TermStructureConsistentModelBase
  priv mut fitting_parameter : G2FittingParameter
}

///|
pub fn G2::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  a~ : Double = 0.1,
  sigma~ : Double = 0.01,
  b~ : Double = 0.1,
  eta~ : Double = 0.01,
  rho~ : Double = -0.75,
) -> G2 raise {
  let positive = @optimization.PositiveConstraint::new()
  let correlation = @optimization.BoundaryConstraint::new(-1.0, 1.0)
  let model_base = @models.CalibratedModelBase::new(5)
  model_base.set_arguments([
    @models.ParameterLike::parameter(
      @models.ConstantParameter::with_value(a, positive),
    ),
    @models.ParameterLike::parameter(
      @models.ConstantParameter::with_value(sigma, positive),
    ),
    @models.ParameterLike::parameter(
      @models.ConstantParameter::with_value(b, positive),
    ),
    @models.ParameterLike::parameter(
      @models.ConstantParameter::with_value(eta, positive),
    ),
    @models.ParameterLike::parameter(
      @models.ConstantParameter::with_value(rho, correlation),
    ),
  ])
  model_base.node().register_with(@observe.Observable::node(term_structure))
  {
    model_base,
    term_structure_base: @models.TermStructureConsistentModelBase::new(
      term_structure,
    ),
    fitting_parameter: { term_structure, a, sigma, b, eta, rho, },
  }
}

///|
pub fn G2::a(self : G2) -> Double raise {
  self.model_base.arguments()[0].value(0.0)
}

///|
pub fn G2::sigma(self : G2) -> Double raise {
  self.model_base.arguments()[1].value(0.0)
}

///|
pub fn G2::b(self : G2) -> Double raise {
  self.model_base.arguments()[2].value(0.0)
}

///|
pub fn G2::eta(self : G2) -> Double raise {
  self.model_base.arguments()[3].value(0.0)
}

///|
pub fn G2::rho(self : G2) -> Double raise {
  self.model_base.arguments()[4].value(0.0)
}

///|
pub impl @observe.Observable for G2 with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.CalibratedModel for G2 with fn calibrated_model_base(self) {
  self.model_base
}

///|
pub impl @models.CalibratedModel for G2 with fn generate_arguments(self) {
  let params = @models.CalibratedModel::params(self)
  self.fitting_parameter = {
    term_structure: self.term_structure(),
    a: params[0],
    sigma: params[1],
    b: params[2],
    eta: params[3],
    rho: params[4],
  }
}

///|
pub impl @models.TermStructureConsistentModel for G2 with fn term_structure_base(
  self,
) {
  self.term_structure_base
}

///|
pub impl @models.TermStructureConsistentModel for G2 with fn node(self) {
  self.model_base.node()
}

///|
pub impl @models.ShortRateModel for G2 with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub impl @models.ShortRateModel for G2 with fn tree(self, grid) raise {
  @shortrate.TwoFactorModel::two_factor_tree(self, grid)
}

///|
pub impl @models.AffineModel for G2 with fn as_term_structure_consistent_model(
  self,
) {
  Some(self)
}

///|
pub extend G2 with @models.TermStructureConsistentModel::{term_structure}

///|
pub extend G2 with @models.AffineModel::{
  discount,
  discount_bond,
  discount_bond_option,
}

///|
pub extend G2 with @shortrate.TwoFactorModel::{dynamics}

///|
priv struct G2Dynamics {
  base : @shortrate.TwoFactorShortRateDynamicsBase
  fitting : @models.Parameter
}

///|
impl @shortrate.TwoFactorShortRateDynamics for G2Dynamics with fn base(self) {
  self.base
}

///|
impl @shortrate.TwoFactorShortRateDynamics for G2Dynamics with fn short_rate(
  self,
  t,
  x,
  y,
) raise {
  self.fitting.value(t) + x + y
}

///|
priv struct G2FittingParameter {
  term_structure : @observe.Handle[&@yield.YieldTermStructure]
  a : Double
  sigma : Double
  b : Double
  eta : Double
  rho : Double
}

///|
impl @models.ParameterImpl for G2FittingParameter with fn value(
  self,
  _params,
  t,
) raise {
  let forward = @yield.YieldTermStructure::forward_rate_times(
    self.term_structure.get(),
    t,
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let x = self.sigma * (1.0 - @math.exp(-self.a * t)) / self.a
  let y = self.eta * (1.0 - @math.exp(-self.b * t)) / self.b
  0.5 * x * x + 0.5 * y * y + self.rho * x * y + forward
}

///|
pub impl @shortrate.TwoFactorModel for G2 with fn dynamics(self) raise {
  let fitting = @models.TermStructureFittingParameter::with_implementation(
    self.fitting_parameter,
  )
  G2Dynamics::{
    base: @shortrate.TwoFactorShortRateDynamicsBase::new(
      @core.OrnsteinUhlenbeckProcess::new(self.a(), self.sigma()),
      @core.OrnsteinUhlenbeckProcess::new(self.b(), self.eta()),
      self.rho(),
    ),
    fitting: @models.ParameterLike::parameter(fitting),
  }
}

///|
/// The bond loading for one mean-reverting factor. Corresponds to G2::B,
/// which is protected in QuantLib.
pub fn bond_loading(speed : Double, t : Double) -> Double {
  (1.0 - @math.exp(-speed * t)) / speed
}

///|
fn G2::integrated_variance(self : G2, t : Double) -> Double raise {
  let a = self.a()
  let b = self.b()
  let expat = @math.exp(-a * t)
  let expbt = @math.exp(-b * t)
  let cx = self.sigma() / a
  let cy = self.eta() / b
  let valuex = cx * cx * (t + (2.0 * expat - 0.5 * expat * expat - 1.5) / a)
  let valuey = cy * cy * (t + (2.0 * expbt - 0.5 * expbt * expbt - 1.5) / b)
  let cross = 2.0 *
    self.rho() *
    cx *
    cy *
    (
      t +
      (expat - 1.0) / a +
      (expbt - 1.0) / b -
      (expat * expbt - 1.0) / (a + b)
    )
  valuex + valuey + cross
}

///|
/// The state-independent coefficient of a discount bond. Corresponds to
/// G2::A, which is protected in QuantLib.
pub fn G2::bond_coefficient(
  self : G2,
  t : Double,
  maturity : Double,
) -> Double raise {
  let curve = self.term_structure().get()
  curve.discount_time(maturity) /
  curve.discount_time(t) *
  @math.exp(
    0.5 *
    (
      self.integrated_variance(maturity - t) -
      self.integrated_variance(maturity) +
      self.integrated_variance(t)
    ),
  )
}

///|
pub impl @models.AffineModel for G2 with fn discount(self, t) raise {
  self.term_structure().get().discount_time(t)
}

///|
pub impl @models.AffineModel for G2 with fn discount_bond(
  self,
  now,
  maturity,
  factors,
) raise {
  @base.ql_require(
    factors.length() > 1,
    "g2 model needs two factors to compute discount bond",
  )
  self.discount_bond_xy(now, maturity, factors[0], factors[1])
}

///|
/// Prices a discount bond given the two Gaussian factors at time `t`.
pub fn G2::discount_bond_xy(
  self : G2,
  t : Double,
  maturity : Double,
  x : Double,
  y : Double,
) -> Double raise {
  let coefficient = self.bond_coefficient(t, maturity)
  let tau = maturity - t
  coefficient *
  @math.exp(-bond_loading(self.a(), tau) * x - bond_loading(self.b(), tau) * y)
}

///|
fn G2::bond_std_dev(self : G2, t : Double, maturity : Double) -> Double raise {
  let a = self.a()
  let b = self.b()
  let sigma = self.sigma()
  let eta = self.eta()
  let temp = 1.0 - @math.exp(-(a + b) * t)
  let temp1 = 1.0 - @math.exp(-a * (maturity - t))
  let temp2 = 1.0 - @math.exp(-b * (maturity - t))
  let a3 = a * a * a
  let b3 = b * b * b
  let sigma2 = sigma * sigma
  let eta2 = eta * eta
  let variance = 0.5 *
    sigma2 *
    temp1 *
    temp1 *
    (1.0 - @math.exp(-2.0 * a * t)) /
    a3 +
    0.5 * eta2 * temp2 * temp2 * (1.0 - @math.exp(-2.0 * b * t)) / b3 +
    2.0 * self.rho() * sigma * eta / (a * b * (a + b)) * temp1 * temp2 * temp
  variance.sqrt()
}

///|
pub impl @models.AffineModel for G2 with fn discount_bond_option(
  self,
  option_type,
  strike,
  maturity,
  bond_maturity,
) raise {
  let std_dev = self.bond_std_dev(maturity, bond_maturity)
  let forward = self.discount(bond_maturity)
  let discounted_strike = self.discount(maturity) * strike
  @formulas.black_formula(option_type, discounted_strike, forward, std_dev)
}

///|
priv struct G2SwaptionPricingFunction {
  w : Double
  start : Double
  pay_times : Array[Double]
  fixed_rate : Double
  coefficients : Array[Double]
  ba : Array[Double]
  bb : Array[Double]
  mean_x : Double
  mean_y : Double
  sigma_x : Double
  sigma_y : Double
  rho_xy : Double
}

///|
fn G2SwaptionPricingFunction::new(
  model : G2,
  w : Double,
  start : Double,
  pay_times : Array[Double],
  fixed_rate : Double,
) -> G2SwaptionPricingFunction raise {
  let a = model.a()
  let sigma = model.sigma()
  let b = model.b()
  let eta = model.eta()
  let rho = model.rho()
  let sigma_x = sigma * (0.5 * (1.0 - @math.exp(-2.0 * a * start)) / a).sqrt()
  let sigma_y = eta * (0.5 * (1.0 - @math.exp(-2.0 * b * start)) / b).sqrt()
  let decay_ab = 1.0 - @math.exp(-(a + b) * start)
  let rho_xy = rho * eta * sigma * decay_ab / ((a + b) * sigma_x * sigma_y)
  let sigma_a2 = sigma * sigma / (a * a)
  let eta_b2 = eta * eta / (b * b)
  let cross = rho * sigma * eta / (a * b)
  let mean_x = -((sigma_a2 + cross) * (1.0 - @math.exp(-a * start)) -
    0.5 * sigma_a2 * (1.0 - @math.exp(-2.0 * a * start)) -
    rho * sigma * eta / (b * (a + b)) * decay_ab)
  let mean_y = -((eta_b2 + cross) * (1.0 - @math.exp(-b * start)) -
    0.5 * eta_b2 * (1.0 - @math.exp(-2.0 * b * start)) -
    rho * sigma * eta / (a * (a + b)) * decay_ab)
  let coefficients = []
  let ba = []
  let bb = []
  for t in pay_times {
    coefficients.push(model.bond_coefficient(start, t))
    ba.push(bond_loading(a, t - start))
    bb.push(bond_loading(b, t - start))
  }
  {
    w,
    start,
    pay_times,
    fixed_rate,
    coefficients,
    ba,
    bb,
    mean_x,
    mean_y,
    sigma_x,
    sigma_y,
    rho_xy,
  }
}

///|
priv struct G2SwaptionSolvingFunction {
  lambda : Array[Double]
  bb : Array[Double]
}

///|
impl @solvers1d.SolverFunction for G2SwaptionSolvingFunction with fn value(
  self,
  y,
) raise {
  let mut value = 1.0
  for i, lambda in self.lambda {
    value -= lambda * @math.exp(-self.bb[i] * y)
  }
  value
}

///|
impl @solvers1d.SolverFunction for G2SwaptionSolvingFunction with fn derivative(
  _self,
  _y,
) raise {
  None
}

///|
fn G2SwaptionPricingFunction::value(
  self : G2SwaptionPricingFunction,
  x : Double,
) -> Double raise {
  let phi = @distributions.CumulativeNormalDistribution::new()
  let standardized_x = (x - self.mean_x) / self.sigma_x
  let conditional_scale = (1.0 - self.rho_xy * self.rho_xy).sqrt()
  let lambda = []
  let mut previous_time = self.start
  for i, pay_time in self.pay_times {
    let tau = pay_time - previous_time
    let coupon = if i == self.pay_times.length() - 1 {
      1.0 + self.fixed_rate * tau
    } else {
      self.fixed_rate * tau
    }
    lambda.push(coupon * self.coefficients[i] * @math.exp(-self.ba[i] * x))
    previous_time = pay_time
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(1000)
  let bound = (10.0 * self.sigma_y).max(1.0)
  let function = G2SwaptionSolvingFunction::{ lambda, bb: self.bb, }
  let y_boundary = solver.solve_with_bracket(
    function,
    1.0e-6,
    0.0,
    -bound,
    bound,
  )
  let h1 = (y_boundary - self.mean_y) / (self.sigma_y * conditional_scale) -
    self.rho_xy * (x - self.mean_x) / (self.sigma_x * conditional_scale)
  let mut value = phi.evaluate(-self.w * h1)
  for i, bb in self.bb {
    let h2 = h1 + bb * self.sigma_y * conditional_scale
    let kappa = -bb *
      (
        self.mean_y -
        0.5 *
        conditional_scale *
        conditional_scale *
        self.sigma_y *
        self.sigma_y *
        bb +
        self.rho_xy * self.sigma_y * (x - self.mean_x) / self.sigma_x
      )
    value -= lambda[i] * @math.exp(kappa) * phi.evaluate(-self.w * h2)
  }
  @math.exp(-0.5 * standardized_x * standardized_x) *
  value /
  (self.sigma_x * (2.0 * @math.PI).sqrt())
}

///|
/// Prices a physically settled swaption by integrating its conditional value.
pub fn G2::swaption(
  self : G2,
  arguments : @rates_options.SwaptionArguments,
  fixed_rate : Double,
  range : Double,
  intervals : @base.Size,
) -> Double raise {
  @base.ql_require(
    !@base.is_null(arguments.nominal),
    "non-constant nominals are not supported yet",
  )
  let curve = self.term_structure().get()
  let settlement = @curvebase.TermStructure::reference_date(curve)
  let day_counter = @curvebase.TermStructure::day_counter(curve)
  guard arguments.floating_reset_dates.get(0) is Some(reset_date) else {
    @base.ql_fail("missing floating reset date")
  }
  let start = day_counter.year_fraction(settlement, reset_date)
  let w = if arguments.swap_type == @swapbase.Payer { 1.0 } else { -1.0 }
  let pay_times = []
  for pay_date in arguments.fixed_pay_dates {
    pay_times.push(day_counter.year_fraction(settlement, pay_date))
  }
  let function = G2SwaptionPricingFunction::new(
    self, w, start, pay_times, fixed_rate,
  )
  let upper = function.mean_x + range * function.sigma_x
  let lower = function.mean_x - range * function.sigma_x
  let integrator = @integrals.SegmentIntegral::new(intervals)
  arguments.nominal *
  w *
  curve.discount_time(start) *
  @integrals.Integrator::call(integrator, x => function.value(x), lower, upper)
}
