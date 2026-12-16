// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytichestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analytichestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2008 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
#derive(Eq)
pub(all) enum ComplexLogFormula {
  Gatheral
  BranchCorrection
  AndersenPiterbarg
  AndersenPiterbargOptCV
  AsymptoticChF
  AngledContour
  AngledContourNoCV
  OptimalCV
}

///|
pub using @integrals {type FourierIntegration as Integration}

///|
/// Implements the protected C++ addOnTerm extension hook.
pub(open) trait HestonAddOn {
  fn add_on_term(Self, Double, Double, Int32) -> @complex.Complex raise
}

///|
pub struct AnalyticHestonEngine {
  priv base : @framework.GenericModelEngine[
    @equity.HestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv integration : Integration
  priv formula : ComplexLogFormula
  priv epsilon : Double
  priv alpha : Double
  priv add_on : &HestonAddOn?
  priv mut evaluations : Int32
}

///|
pub fn AnalyticHestonEngine::new(
  model : @equity.HestonModel,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  AnalyticHestonEngine::with_integration(
    model,
    OptimalCV,
    @integrals.FourierIntegration::gauss_laguerre(integration_order~),
    andersen_piterbarg_epsilon=@base.null(),
  )
}

///|
pub fn AnalyticHestonEngine::with_tolerance(
  model : @equity.HestonModel,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  AnalyticHestonEngine::with_integration(
    model,
    OptimalCV,
    @integrals.FourierIntegration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    andersen_piterbarg_epsilon=1.0e-40,
  )
}

///|
pub fn AnalyticHestonEngine::with_integration(
  model : @equity.HestonModel,
  formula : ComplexLogFormula,
  integration : Integration,
  andersen_piterbarg_epsilon~ : Double = 1.0e-25,
  alpha~ : Double = -0.5,
  add_on? : &HestonAddOn,
) -> Self raise @base.QlError {
  @base.ql_require(
    formula != BranchCorrection || !integration.is_adaptive_integration(),
    "Branch correction does not work in conjunction with adaptive integration methods",
  )
  let base = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    base,
    integration,
    formula,
    epsilon: andersen_piterbarg_epsilon,
    alpha,
    add_on,
    evaluations: 0,
  }
}

///|
pub impl @observe.Observable for AnalyticHestonEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticHestonEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
pub fn AnalyticHestonEngine::number_of_evaluations(self : Self) -> Int32 {
  self.evaluations
}

///|
priv struct HestonParameters {
  kappa : Double
  theta : Double
  sigma : Double
  v0 : Double
  rho : Double
}

///|
fn AnalyticHestonEngine::parameters(self : Self) -> HestonParameters raise {
  let model = self.base.model().get()
  {
    kappa: model.kappa(),
    theta: model.theta(),
    sigma: model.sigma(),
    v0: model.v0(),
    rho: model.rho(),
  }
}

///|
fn AnalyticHestonEngine::process(self : Self) -> @heston.HestonProcess raise {
  self.base.model().get().process()
}

///|
fn c(real : Double, imag~ : Double = 0.0) -> @complex.Complex {
  @complex.Complex::new(real, imag~)
}

///|
fn HestonParameters::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex {
  let sigma2 = self.sigma * self.sigma
  let g = c(z.imag(), imag=-z.real())
    .mul_real(self.rho * self.sigma)
    .add_real(self.kappa)
  let zpi = c(z.real(), imag=z.imag() + 1.0)
  let d = (g * g + (z * z + c(-z.imag(), imag=z.real())).mul_real(sigma2)).sqrt()
  let r = if g.real() * d.real() + g.imag() * d.imag() > 0.0 {
    z.mul_real(-sigma2) * zpi / (g + d)
  } else {
    g - d
  }
  let y = if d.real() != 0.0 || d.imag() != 0.0 {
    @special.expm1(d.mul_real(-t)) / d.mul_real(2.0)
  } else {
    c(-0.5 * t)
  }
  let a = (r.mul_real(t) - @special.log1p(-r * y).mul_real(2.0)).mul_real(
    self.kappa * self.theta / sigma2,
  )
  let b = z * zpi * y / (c(1.0) - r * y)
  a + b.mul_real(self.v0)
}

///|
pub fn AnalyticHestonEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.parameters().ln_chf(z, t)
}

///|
pub fn AnalyticHestonEngine::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex raise {
  self.parameters().chf(z, t)
}

///|
fn HestonParameters::chf(
  self : Self,
  z : @complex.Complex,
  t : Double,
) -> @complex.Complex {
  let { kappa, sigma, theta, rho, v0, } = self
  if sigma > 1.0e-6 || kappa < 1.0e-8 {
    return self.ln_chf(z, t).exp()
  }
  let kt = kappa * t
  let ekt = @core_math.exp(kt)
  let e2kt = @core_math.exp(2.0 * kt)
  let rho2 = rho * rho
  let zpi = z + c(0.0, imag=1.0)
  let common = (z.mul_real(theta - v0 + ekt * ((kt - 1.0) * theta + v0)) * zpi).div_real(
    ekt,
  )
  let exponent = -common.div_real(2.0 * kappa)
  let linear = 2.0 * theta +
    kt * theta -
    v0 -
    kt * v0 +
    ekt * ((kt - 2.0) * theta + v0)
  let first = (exponent.sub_real(kt).exp().mul_real(rho * linear) *
  (c(1.0) - c(-z.imag(), imag=z.real())) *
  z *
  z).div_real(2.0 * kappa * kappa)
  let second_coefficient = z.mul_real(-2.0 * rho2 * linear * linear) * z * zpi +
    (-zpi +
    (zpi + z.mul_real(4.0 * rho2)).mul_real(e2kt) -
    (z.mul_real(2.0 * rho2) + (zpi + z.mul_real(rho2 * (2.0 + kt))).mul_real(kt)).mul_real(
      2.0 * ekt,
    )).mul_real(2.0 * kappa * v0) +
    (zpi +
    (zpi.mul_real(-5.0) -
    z.mul_real(24.0 * rho2) +
    (zpi + z.mul_real(4.0 * rho2)).mul_real(2.0 * kt)).mul_real(e2kt) +
    (zpi +
    z.mul_real(6.0 * rho2) +
    (zpi + z.mul_real(rho2 * (4.0 + kt))).mul_real(kt)).mul_real(4.0 * ekt)).mul_real(
      kappa * theta,
    )
  let kappa2 = kappa * kappa
  let second = (exponent.sub_real(2.0 * kt).exp() *
  z *
  z *
  zpi *
  second_coefficient).div_real(16.0 * kappa2 * kappa2)
  exponent.exp() + first.mul_real(sigma) + second.mul_real(sigma * sigma)
}

///|
pub fn AnalyticHestonEngine::optimal_control_variate(
  t : Double,
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
) -> ComplexLogFormula {
  let variance = v0 + t * kappa * theta
  let rho_complement = 1.0 - rho * rho
  if t > 0.15 &&
    variance / sigma * rho_complement.sqrt() < 0.15 &&
    (
      (kappa - 0.5 * rho * sigma) * variance +
      kappa * theta * @core_math.ln(4.0 * rho_complement)
    ) /
    (sigma * sigma) <
    0.1 {
    AsymptoticChF
  } else {
    AngledContour
  }
}

///|
fn add_on_term(
  add_on : &HestonAddOn?,
  u : Double,
  t : Double,
  j : Int32,
) -> @complex.Complex raise {
  match add_on {
    Some(add_on) => add_on.add_on_term(u, t, j)
    None => c(0.0)
  }
}

///|
fn fj_integrand(
  params : HestonParameters,
  formula : ComplexLogFormula,
  t : Double,
  log_moneyness : Double,
  j : Int32,
  add_on : &HestonAddOn?,
) -> (Double) -> Double raise {
  let { kappa, theta, sigma, v0, rho, } = params
  let sigma2 = sigma * sigma
  let rsigma = rho * sigma
  let t0 = if j == 1 { kappa - rsigma } else { kappa }
  let sign = if j == 1 { 1.0 } else { -1.0 }
  let mut branch = 0
  let mut previous_imag = 0.0
  fn(phi) raise {
    let t1 = c(t0, imag=-rsigma * phi)
    let d = (t1 * t1 - c(-phi, imag=sign).mul_real(sigma2 * phi)).sqrt()
    let ex = d.mul_real(-t).exp()
    let extra = add_on_term(add_on, phi, t, j)
    let phase = c(0.0, imag=phi * log_moneyness) + extra
    if formula == Gatheral {
      if phi == 0.0 {
        if j == 1 {
          let kmr = rsigma - kappa
          if kmr.abs() > 1.0e-7 {
            let e = @core_math.exp(kmr * t)
            return log_moneyness +
              (e * kappa * theta - kappa * theta * (kmr * t + 1.0)) /
              (2.0 * kmr * kmr) -
              v0 * (1.0 - e) / (2.0 * kmr)
          }
          return log_moneyness + 0.25 * kappa * theta * t * t + 0.5 * v0 * t
        }
        let e = @core_math.exp(-kappa * t)
        return log_moneyness -
          (e * kappa * theta + kappa * theta * (kappa * t - 1.0)) /
          (2.0 * kappa * kappa) -
          v0 * (1.0 - e) / (2.0 * kappa)
      }
      let one_minus_ex = c(1.0) - ex
      if sigma > 1.0e-5 {
        let p = (t1 - d) / (t1 + d)
        let g = ((c(1.0) - p * ex) / (c(1.0) - p)).log()
        return ((t1 - d).mul_real(v0) *
          one_minus_ex /
          (c(1.0) - ex * p).mul_real(sigma2) +
          ((t1 - d).mul_real(t) - g.mul_real(2.0)).mul_real(
            kappa * theta / sigma2,
          ) +
          phase)
          .exp()
          .imag() /
          phi
      }
      let td = c(phi) / t1.mul_real(2.0) * c(-phi, imag=sign)
      let p = td.mul_real(sigma2) / (t1 + d)
      let g = p * one_minus_ex
      return (td.mul_real(v0) * one_minus_ex / (c(1.0) - p * ex) +
        (td.mul_real(t) - g.mul_real(2.0).div_real(sigma2)).mul_real(
          kappa * theta,
        ) +
        phase)
        .exp()
        .imag() /
        phi
    }
    let p = (t1 + d) / (t1 - d)
    let exponent = p.log() + d.mul_real(t)
    let g = if @core_math.exp(-exponent.real()) > @base.QL_EPSILON {
      ((c(1.0) - p / ex) / (c(1.0) - p)).log()
    } else {
      let g = d.mul_real(t) + (p / p.sub_real(1.0)).log()
      let mut imag = g.imag() % @base.M_TWOPI
      if imag > @base.M_PI {
        imag -= @base.M_TWOPI
      } else if imag <= -@base.M_PI {
        imag += @base.M_TWOPI
      }
      c(g.real(), imag~)
    }
    let change = g.imag() - previous_imag
    if change <= -@base.M_PI {
      branch += 1
    } else if change > @base.M_PI {
      branch -= 1
    }
    previous_imag = g.imag()
    let corrected = g + c(0.0, imag=2.0 * branch.to_double() * @base.M_PI)
    ((t1 + d).mul_real(v0) * ex.sub_real(1.0) / (ex - p).mul_real(sigma2) +
    ((t1 + d).mul_real(t) - corrected.mul_real(2.0)).mul_real(
      kappa * theta / sigma2,
    ) +
    phase)
    .exp()
    .imag() /
    phi
  }
}

///|
pub struct APHelper {
  term : Double
  forward : Double
  strike : Double
  frequency : Double
  formula : ComplexLogFormula
  engine : AnalyticHestonEngine
  alpha : Double
  s_alpha : Double
  average_variance : Double
  tan_phi : Double
  phi : @complex.Complex
  psi : @complex.Complex
}

///|
pub fn APHelper::new(
  term : Double,
  forward : Double,
  strike : Double,
  formula : ComplexLogFormula,
  engine : AnalyticHestonEngine,
  alpha~ : Double = -0.5,
) -> Self raise {
  let params = engine.parameters()
  let frequency = @core_math.ln(forward / strike)
  let average_variance = (1.0 - @core_math.exp(-params.kappa * term)) *
    (params.v0 - params.theta) /
    (params.kappa * term) +
    params.theta
  let (average_variance, tan_phi, phi, psi) = match formula {
    AndersenPiterbarg => (average_variance, 0.0, c(0.0), c(0.0))
    AndersenPiterbargOptCV => {
      let value = engine.chf(c(0.0, imag=alpha), term).real()
      (-8.0 * @core_math.ln(value) / term, 0.0, c(0.0), c(0.0))
    }
    AsymptoticChF | AngledContour | AngledContourNoCV => {
      let phi = if formula == AsymptoticChF {
        c(
          -(params.v0 + term * params.kappa * params.theta) /
          params.sigma *
          (1.0 - params.rho * params.rho).sqrt(),
          imag=-(params.v0 + term * params.kappa * params.theta) /
            params.sigma *
            params.rho,
        )
      } else {
        c(0.0)
      }
      let psi = if formula == AsymptoticChF {
        let rho_complement = (1.0 - params.rho * params.rho).sqrt()
        c(
          (
            (params.kappa - 0.5 * params.rho * params.sigma) *
            (params.v0 + term * params.kappa * params.theta) +
            params.kappa *
            params.theta *
            @core_math.ln(4.0 * rho_complement * rho_complement)
          ) /
          (params.sigma * params.sigma),
          imag=-((
              (
                0.5 * params.rho * params.rho * params.sigma -
                params.kappa * params.rho
              ) /
              rho_complement *
              (params.v0 + params.kappa * params.theta * term) -
              2.0 *
              params.kappa *
              params.theta *
              @core_math.atan(params.rho / rho_complement)
            ) /
            (params.sigma * params.sigma)),
        )
      } else {
        c(0.0)
      }
      let r = params.rho -
        params.sigma *
        frequency /
        (params.v0 + params.kappa * params.theta * term)
      let tan_phi = if formula == AngledContourNoCV ||
        formula == AngledContour ||
        formula == AsymptoticChF {
        if r * frequency < 0.0 {
          let sign = if frequency < 0.0 { -1.0 } else { 1.0 }
          @core_math.tan(@base.M_PI / 12.0 * sign)
        } else {
          0.0
        }
      } else {
        0.0
      }
      (average_variance, tan_phi, phi, psi)
    }
    _ => @base.ql_fail("unknown control variate")
  }
  {
    term,
    forward,
    strike,
    frequency,
    formula,
    engine,
    alpha,
    s_alpha: @core_math.exp(alpha * frequency),
    average_variance,
    tan_phi,
    phi,
    psi,
  }
}

///|
pub fn APHelper::evaluate(self : Self, u : Double) -> Double raise {
  @base.ql_require(
    add_on_term(self.engine.add_on, u, self.term, 1) == c(0.0) &&
    add_on_term(self.engine.add_on, u, self.term, 2) == c(0.0),
    "only Heston model is supported",
  )
  // Double-exponential rules sample far beyond the range where u² fits
  // in a Double. Use the zero limit once the Heston and control-variate
  // tails have both underflowed.
  if u > 1.0e150 {
    let params = self.engine.parameters()
    let rho_complement = (1.0 - params.rho * params.rho).sqrt()
    let scaled_frequency = u * params.sigma * rho_complement
    let variance = params.v0 + self.term * params.kappa * params.theta
    let decay = variance / params.sigma * rho_complement +
      self.tan_phi * (self.frequency - variance / params.sigma * params.rho)
    let black_decay = u * self.average_variance * self.term * u
    if scaled_frequency > 1.0e6 * (1.0 + params.kappa) &&
      scaled_frequency * self.term > 1.0e6 &&
      u * decay > 1500.0 &&
      (
        self.formula == AsymptoticChF ||
        self.formula == AngledContourNoCV ||
        black_decay > 3000.0
      ) {
      return 0.0
    }
  }
  let i = c(0.0, imag=1.0)
  if self.formula == AngledContour ||
    self.formula == AngledContourNoCV ||
    self.formula == AsymptoticChF {
    let h_u = c(u, imag=u * self.tan_phi - self.alpha)
    let h_prime = h_u - i
    let phi_bs = if self.formula == AngledContour {
      let rotated = c(-h_prime.imag(), imag=h_prime.real())
      (-(h_prime * h_prime + rotated).mul_real(
        0.5 * self.average_variance * self.term,
      )).exp()
    } else if self.formula == AsymptoticChF {
      (c(u, imag=u * self.tan_phi) * self.phi + self.psi).exp()
    } else {
      c(0.0)
    }
    let difference = phi_bs - self.engine.chf(h_prime, self.term)
    let numerator = (c(0.0, imag=u * self.frequency).exp() *
    c(1.0, imag=self.tan_phi) *
    difference /
    (h_u * h_prime)).real()
    @core_math.exp(-u * self.tan_phi * self.frequency) *
    numerator *
    self.s_alpha
  } else if self.formula == AndersenPiterbarg ||
    self.formula == AndersenPiterbargOptCV {
    let z = c(u, imag=-self.alpha)
    let z_prime = c(u, imag=-self.alpha - 1.0)
    let rotated = c(-z_prime.imag(), imag=z_prime.real())
    let phi_bs = (-(z_prime * z_prime + rotated).mul_real(
      0.5 * self.average_variance * self.term,
    )).exp()
    (c(0.0, imag=u * self.frequency).exp() *
    (phi_bs - self.engine.chf(z_prime, self.term)) /
    (z * z_prime)).real() *
    self.s_alpha
  } else {
    @base.ql_fail("unknown control variate")
  }
}

///|
pub fn APHelper::control_variate_value(self : Self) -> Double raise {
  if self.formula == AngledContour ||
    self.formula == AndersenPiterbarg ||
    self.formula == AndersenPiterbargOptCV {
    @formulas.black_formula(
      @valuation.Call,
      self.strike,
      self.forward,
      (self.average_variance * self.term).sqrt(),
    )
  } else if self.formula == AsymptoticChF {
    @base.ql_require(self.alpha == -0.5, "alpha must be equal to -0.5")
    let phi_frequency = self.phi + c(0.0, imag=self.frequency)
    let angle = phi_frequency.mul_real(0.5)
    let term = @integrals.ci_complex(angle.mul_real(-1.0)) *
      angle.sin().mul_real(-2.0) +
      angle.cos() *
      @integrals.si_complex(angle).mul_real(2.0).add_real(@base.M_PI)
    self.forward -
    (self.strike * self.forward).sqrt() /
    @base.M_PI *
    (self.psi.exp() * term).real()
  } else if self.formula == AngledContourNoCV {
    (if self.alpha <= 0.0 { self.forward } else { 0.0 }) -
    (if self.alpha <= -1.0 { self.strike } else { 0.0 }) -
    0.5 * (if self.alpha == 0.0 { self.forward } else { 0.0 }) +
    0.5 * (if self.alpha == -1.0 { self.strike } else { 0.0 })
  } else {
    @base.ql_fail("unknown control variate")
  }
}

///|
pub struct OptimalAlpha {
  priv term : Double
  priv forward : Double
  priv kappa : Double
  priv sigma : Double
  priv rho : Double
  priv epsilon : Double
  priv engine : AnalyticHestonEngine
  priv mut km : Double
  priv mut kp : Double
  priv mut evaluations : Int32
}

///|
fn alpha_moment(
  x : Double,
  kappa : Double,
  sigma : Double,
  rho : Double,
  km : Double,
  kp : Double,
) -> Double {
  let beta = kappa - sigma * rho * x
  let discriminant = beta * beta - sigma * sigma * x * (x - 1.0)
  if x >= km && x <= kp {
    let d = discriminant.sqrt()
    @core_math.ln((beta - d) / (beta + d)) / d
  } else {
    let d_imag = (-discriminant).sqrt()
    2.0 /
    d_imag *
    (
      (if beta > 0.0 { @base.M_PI } else { 0.0 }) -
      @core_math.atan(d_imag / beta)
    )
  }
}

///|
pub fn OptimalAlpha::new(
  term : Double,
  engine : AnalyticHestonEngine,
) -> OptimalAlpha raise {
  let process = engine.process()
  let spot = process.s0().get().value()
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let risk_free_discount = @yield.YieldTermStructure::discount_time(
    risk_free, term,
  )
  let dividend_discount = @yield.YieldTermStructure::discount_time(
    dividend, term,
  )
  let params = engine.parameters()
  let epsilon = 1.0 / 67108864.0
  let result : OptimalAlpha = {
    term,
    forward: spot * dividend_discount / risk_free_discount,
    kappa: params.kappa,
    sigma: params.sigma,
    rho: params.rho,
    epsilon,
    engine,
    km: 0.0,
    kp: 0.0,
    evaluations: 0,
  }
  result.km = result.k(0.0, -1)
  result.kp = result.k(0.0, 1)
  result
}

///|
pub impl @solvers1d.SolverFunction for OptimalAlpha with fn value(self, x) {
  self.m(x) - self.term
}

///|
pub impl @solvers1d.SolverFunction for OptimalAlpha with fn derivative(_, _) {
  None
}

///|
pub fn OptimalAlpha::alpha_max(
  self : OptimalAlpha,
  _strike : Double,
) -> Double raise {
  let adx = self.kappa - self.sigma * self.rho
  let alpha_max = if adx > 0.0 {
    let kp_2pi = self.k(2.0 * @base.M_PI, 1)
    @solvers1d.Brent::solve_with_bracket(
      @solvers1d.Brent::new(),
      self,
      self.epsilon,
      0.5 * (self.kp + kp_2pi),
      (1.0 + 1.0e-8) * self.kp,
      (1.0 - 1.0e-8) * kp_2pi,
    ) -
    1.0
  } else if adx < 0.0 {
    let t_cut = -2.0 / (self.kappa - self.sigma * self.rho * self.kp)
    if self.term < t_cut {
      let kp_pi = self.k(@base.M_PI, 1)
      @solvers1d.Brent::solve_with_bracket(
        @solvers1d.Brent::new(),
        self,
        self.epsilon,
        0.5 * (self.kp + kp_pi),
        (1.0 + 1.0e-8) * self.kp,
        (1.0 - 1.0e-8) * kp_pi,
      ) -
      1.0
    } else {
      @solvers1d.Brent::solve_with_bracket(
        @solvers1d.Brent::new(),
        self,
        self.epsilon,
        0.5 * (1.0 + self.kp),
        1.0 + 1.0e-8,
        (1.0 - 1.0e-8) * self.kp,
      ) -
      1.0
    }
  } else {
    let kp_pi = self.k(@base.M_PI, 1)
    @solvers1d.Brent::solve_with_bracket(
      @solvers1d.Brent::new(),
      self,
      self.epsilon,
      0.5 * (self.kp + kp_pi),
      (1.0 + 1.0e-8) * self.kp,
      (1.0 - 1.0e-8) * kp_pi,
    ) -
    1.0
  }
  @base.ql_require(alpha_max >= 0.0, "alpha max must be larger than zero")
  alpha_max
}

///|
pub fn OptimalAlpha::alpha_greater_zero(
  self : OptimalAlpha,
  strike : Double,
) -> (Double, Double) raise {
  let alpha_max = self.alpha_max(strike)
  self.find_minima(
    self.epsilon,
    (2.0 * self.epsilon).max((1.0 - 1.0e-6) * alpha_max),
    strike,
  )
}

///|
pub fn OptimalAlpha::alpha_min(
  self : OptimalAlpha,
  _strike : Double,
) -> Double raise {
  let km_2pi = self.k(2.0 * @base.M_PI, -1)
  let alpha_min = @solvers1d.Brent::solve_with_bracket(
      @solvers1d.Brent::new(),
      self,
      self.epsilon,
      0.5 * (km_2pi + self.km),
      (1.0 - 1.0e-8) * km_2pi,
      (1.0 + 1.0e-8) * self.km,
    ) -
    1.0
  @base.ql_require(
    alpha_min <= -1.0,
    "alpha min must be smaller than minus one",
  )
  alpha_min
}

///|
pub fn OptimalAlpha::alpha_smaller_minus_one(
  self : OptimalAlpha,
  strike : Double,
) -> (Double, Double) raise {
  let alpha_min = self.alpha_min(strike)
  self.find_minima(
    (-1.0 - 1.0e-6).min(-1.0 + (1.0 - 1.0e-6) * (alpha_min + 1.0)),
    -1.0 - self.epsilon,
    strike,
  )
}

///|
pub fn OptimalAlpha::operator(self : OptimalAlpha, strike : Double) -> Double {
  let minus_one = self.alpha_smaller_minus_one(strike) catch {
    _ => return -0.5
  }
  let greater_zero = self.alpha_greater_zero(strike) catch { _ => return -0.5 }
  if minus_one.1 < greater_zero.1 {
    minus_one.0
  } else {
    greater_zero.0
  }
}

///|
pub fn OptimalAlpha::number_of_evaluations(self : OptimalAlpha) -> Int32 {
  self.evaluations
}

///|
pub fn OptimalAlpha::m(self : OptimalAlpha, x : Double) -> Double {
  alpha_moment(x, self.kappa, self.sigma, self.rho, self.km, self.kp)
}

///|
pub fn OptimalAlpha::k(self : OptimalAlpha, x : Double, sign : Int32) -> Double {
  let shifted_sigma = self.sigma - 2.0 * self.rho * self.kappa
  (
    shifted_sigma +
    sign.to_double() *
    (shifted_sigma * shifted_sigma +
    4.0 *
    (self.kappa * self.kappa + x * x / (self.term * self.term)) *
    (1.0 - self.rho * self.rho)).sqrt()
  ) /
  (2.0 * self.sigma * (1.0 - self.rho * self.rho))
}

///|
fn OptimalAlpha::find_minima(
  self : OptimalAlpha,
  lower : Double,
  upper : Double,
  strike : Double,
) -> (Double, Double) raise {
  let frequency = @core_math.ln(self.forward / strike)
  let mut left = lower
  let mut right = upper
  // Boost's brent_find_minima starts at the upper bound and uses
  // 2^(1 - bits), with bits capped at half the Double mantissa width.
  let golden = 0.3819659948348999
  let tolerance = 2.0 * self.epsilon
  let mut x = right
  let mut w = x
  let mut v = x
  let mut fx = self.objective(x, frequency)
  let mut fw = fx
  let mut fv = fx
  let mut d = 0.0
  let mut e = 0.0
  while true {
    let midpoint = 0.5 * (left + right)
    let tolerance1 = tolerance * x.abs() + tolerance / 4.0
    let tolerance2 = 2.0 * tolerance1
    if (x - midpoint).abs() <= tolerance2 - 0.5 * (right - left) {
      break
    }
    if e.abs() > tolerance1 {
      let r = (x - w) * (fx - fv)
      let q0 = (x - v) * (fx - fw)
      let mut p = (x - v) * q0 - (x - w) * r
      let mut q = 2.0 * (q0 - r)
      if q > 0.0 {
        p = -p
      } else {
        q = -q
      }
      let previous_e = e
      e = d
      if p.abs() >= (0.5 * q * previous_e).abs() ||
        p <= q * (left - x) ||
        p >= q * (right - x) {
        e = if x >= midpoint { left - x } else { right - x }
        d = golden * e
      } else {
        d = p / q
        let candidate = x + d
        if candidate - left < tolerance2 || right - candidate < tolerance2 {
          d = if midpoint - x >= 0.0 { tolerance1 } else { -tolerance1 }
        }
      }
    } else {
      e = if x >= midpoint { left - x } else { right - x }
      d = golden * e
    }
    let candidate = if d.abs() >= tolerance1 {
      x + d
    } else if d > 0.0 {
      x + tolerance1
    } else {
      x - tolerance1
    }
    let candidate_value = self.objective(candidate, frequency)
    if candidate_value <= fx {
      if candidate >= x {
        left = x
      } else {
        right = x
      }
      v = w
      fv = fw
      w = x
      fw = fx
      x = candidate
      fx = candidate_value
    } else {
      if candidate < x {
        left = candidate
      } else {
        right = candidate
      }
      if candidate_value <= fw || w == x {
        v = w
        fv = fw
        w = candidate
        fw = candidate_value
      } else if candidate_value <= fv || v == x || v == w {
        v = candidate
        fv = candidate_value
      }
    }
  }
  (x, fx)
}

///|
fn OptimalAlpha::objective(
  self : OptimalAlpha,
  alpha : Double,
  frequency : Double,
) -> Double raise {
  self.evaluations += 1
  self.engine.ln_chf(c(0.0, imag=-(alpha + 1.0)), self.term).real() -
  @core_math.ln(alpha * (alpha + 1.0)) +
  alpha * frequency
}

///|
pub fn AnalyticHestonEngine::price_vanilla_payoff(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : Double,
) -> Double raise {
  let process = self.process()
  let spot = process.s0().get().value()
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let dr = @yield.YieldTermStructure::discount_time(risk_free, maturity)
  let dq = @yield.YieldTermStructure::discount_time(dividend, maturity)
  let forward = spot * dq / dr
  self.price_vanilla_payoff_with_forward(payoff, maturity, forward)
}

///|
pub fn AnalyticHestonEngine::price_vanilla_payoff_at_date(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  maturity : @time.Date,
) -> Double raise {
  let process = self.process()
  let spot = process.s0().get().value()
  let dividend_discount = @yield.YieldTermStructure::discount(
    process.dividend_yield().get(),
    maturity,
  )
  let risk_free_discount = @yield.YieldTermStructure::discount(
    process.risk_free_rate().get(),
    maturity,
  )
  let forward = spot * dividend_discount / risk_free_discount
  self.price_vanilla_payoff_with_forward(
    payoff,
    @processes.StochasticProcess::time(process, maturity),
    forward,
  )
}

///|
fn AnalyticHestonEngine::price_vanilla_payoff_with_forward(
  self : Self,
  payoff : &@instruments.StrikedTypePayoff,
  maturity : Double,
  forward : Double,
) -> Double raise {
  let process = self.process()
  let dr = @yield.YieldTermStructure::discount_time(
    process.risk_free_rate().get(),
    maturity,
  )
  let spot = process.s0().get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let df = spot / forward
  let dd = dr / df
  let strike = payoff.strike()
  let params = self.parameters()
  self.evaluations = 0
  match self.formula {
    Gatheral | BranchCorrection => {
      let c_inf = 0.2.min(
          0.0001.max((1.0 - params.rho * params.rho).sqrt() / params.sigma),
        ) *
        (params.v0 + params.kappa * params.theta * maturity)
      // C++ Fj_Helper: dd_ - sx_ = ln(s0) - ln(ratio) - ln(strike), ratio == df.
      let log_moneyness = @core_math.ln(spot) -
        @core_math.ln(df) -
        @core_math.ln(strike)
      let p1 = self.integration.calculate(
          c_inf,
          fj_integrand(
            params,
            self.formula,
            maturity,
            log_moneyness,
            1,
            self.add_on,
          ),
        ) /
        @base.M_PI
      self.evaluations += self.integration.number_of_evaluations()
      let p2 = self.integration.calculate(
          c_inf,
          fj_integrand(
            params,
            self.formula,
            maturity,
            log_moneyness,
            2,
            self.add_on,
          ),
        ) /
        @base.M_PI
      self.evaluations += self.integration.number_of_evaluations()
      match @instruments.TypePayoff::option_type(payoff) {
        Call => spot * dd * (p1 + 0.5) - strike * dr * (p2 + 0.5)
        Put => spot * dd * (p1 - 0.5) - strike * dr * (p2 - 0.5)
      }
    }
    AndersenPiterbarg
    | AndersenPiterbargOptCV
    | AsymptoticChF
    | AngledContour
    | AngledContourNoCV
    | OptimalCV => {
      let c_inf = (1.0 - params.rho * params.rho).sqrt() *
        (params.v0 + params.kappa * params.theta * maturity) /
        params.sigma
      let epsilon = self.epsilon * @base.M_PI / ((strike * forward).sqrt() * dr)
      let final_formula = if self.formula == OptimalCV {
        AnalyticHestonEngine::optimal_control_variate(
          maturity,
          params.v0,
          params.kappa,
          params.theta,
          params.sigma,
          params.rho,
        )
      } else {
        self.formula
      }
      let helper = APHelper::new(
        maturity,
        forward,
        strike,
        final_formula,
        self,
        alpha=self.alpha,
      )
      let cv_value = helper.control_variate_value()
      let average_variance = (1.0 - @core_math.exp(-params.kappa * maturity)) *
        (params.v0 - params.theta) /
        (params.kappa * maturity) +
        params.theta
      let scaling = if self.formula != OptimalCV &&
        self.formula != AsymptoticChF {
        0.25.max(1000.0.min(0.25 / (0.5 * average_variance * maturity).sqrt()))
      } else {
        1.0
      }
      let integral = self.integration.calculate(
        c_inf,
        fn(u) raise { helper.evaluate(u) },
        max_bound=() => {
          @integrals.FourierIntegration::andersen_piterbarg_integration_limit(
            c_inf,
            epsilon,
            params.v0,
            maturity,
          )
        },
        scaling~,
      )
      self.evaluations += self.integration.number_of_evaluations()
      let h_cv = forward / @base.M_PI * integral
      match @instruments.TypePayoff::option_type(payoff) {
        Call => (cv_value + h_cv) * dr
        Put => (cv_value + h_cv - (forward - strike)) * dr
      }
    }
  }
}

///|
pub fn AnalyticHestonEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  guard arguments.payoff is Some(raw_payoff) &&
    @instruments.as_striked_type_payoff(raw_payoff) is Some(payoff) &&
    @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
    @instruments.PlainVanilla else {
    @base.ql_require(false, "non plain vanilla payoff given")
    return
  }
  let plain_payoff = @instruments.PlainVanillaPayoff::new(
    @instruments.TypePayoff::option_type(payoff),
    payoff.strike(),
  )
  let maturity = exercise.last_date()
  let value = self.price_vanilla_payoff_at_date(plain_payoff, maturity)
  self.base.get_results().instrument_results.set_values(value~)
}

///|
pub fn AnalyticHestonEngine::operator(
  self : Self,
  strike : Double,
) -> Double raise {
  self.price_vanilla_payoff_with_forward(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
    1.0,
    self.process().s0().get().value(),
  )
}
