// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/hestonrndcalculator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/hestonrndcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015 Klaus Spanderen

///|
/// Risk-neutral terminal density for the Heston stochastic-volatility model.
/// Prices passed to `pdf` and `cdf` and returned by `invcdf` are in log space.
pub struct HestonRNDCalculator {
  priv heston_process : @heston.HestonProcess
  priv x0 : Double
  priv integration_eps : Double
  priv max_integration_iterations : Int32
}

///|
pub fn HestonRNDCalculator::new(
  heston_process : @heston.HestonProcess,
  integration_eps~ : Double = 1.0e-6,
  max_integration_iterations~ : Int32 = 10000,
) -> Self raise @base.QlError {
  {
    heston_process,
    x0: @math.ln(heston_process.s0().get().value()),
    integration_eps,
    max_integration_iterations,
  }
}

///|
fn HestonRNDCalculator::x_t(
  self : HestonRNDCalculator,
  x : Double,
  t : Double,
) -> Double raise {
  let dr = self.heston_process.risk_free_rate().get().discount_time(t)
  let dq = self.heston_process.dividend_yield().get().discount_time(t)
  x - self.x0 + @math.ln(dr / dq)
}

///|
pub fn HestonRNDCalculator::pdf(
  self : HestonRNDCalculator,
  x : Double,
  t : Double,
) -> Double raise {
  let integrator = @integrals.GaussLobattoIntegral::new(
    self.max_integration_iterations,
    0.1 * self.integration_eps,
  )
  let parameters = HestonParameters::from_process(self.heston_process)
  let helper = HestonComplexProbabilityHelper::new(
    parameters,
    self.x_t(x, t),
    t,
  )
  @integrals.Integrator::call(
    integrator,
    u => helper.transform_phi(u).real(),
    0.0,
    1.0,
  ) /
  @base.M_TWOPI
}

///|
pub fn HestonRNDCalculator::cdf(
  self : HestonRNDCalculator,
  x : Double,
  t : Double,
) -> Double raise {
  let parameters = HestonParameters::from_process(self.heston_process)
  let helper = HestonComplexProbabilityHelper::new(
    parameters,
    self.x_t(x, t),
    t,
  )
  let integrator = @integrals.GaussLobattoIntegral::new(
    self.max_integration_iterations,
    0.1 * self.integration_eps,
  )
  @integrals.Integrator::call(integrator, p => helper.p0(p), 0.0, 1.0) /
  @base.M_TWOPI +
  0.5
}

///|
pub fn HestonRNDCalculator::invcdf(
  self : HestonRNDCalculator,
  q : Double,
  t : Double,
) -> Double raise {
  let process = self.heston_process
  let v0 = process.v0()
  let kappa = process.kappa()
  let theta = process.theta()
  let exp_vol = (theta +
  (v0 - theta) * (1.0 - @math.exp(-kappa * t)) / (t * kappa)).sqrt()
  let risk_free = process.risk_free_rate()
  let curve = risk_free.get()
  let constant_vol = @equityfx.BlackConstantVol::new(
    @curvebase.TermStructure::reference_date(curve),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    exp_vol,
    @curvebase.TermStructure::day_counter(curve),
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  volatility.link_to(Some(constant_vol))
  let bsm_process = @equity.BlackScholesMertonProcess::new(
    process.s0(),
    process.dividend_yield(),
    risk_free,
    volatility,
  )
  let guess = BSMRNDCalculator::new(bsm_process).invcdf(q, t)
  let calculator : &@densities.RiskNeutralDensityCalculator = self
  @densities.InvCDFHelper::new(
    calculator,
    guess,
    0.1 * self.integration_eps,
    self.max_integration_iterations,
  ).inverse_cdf(q, t)
}

///|
priv struct HestonParameters {
  v0 : Double
  kappa : Double
  theta : Double
  sigma : Double
  rho : Double
}

///|
fn HestonParameters::from_process(process : @heston.HestonProcess) -> Self {
  {
    v0: process.v0(),
    kappa: process.kappa(),
    theta: process.theta(),
    sigma: process.sigma(),
    rho: process.rho(),
  }
}

///|
priv struct HestonComplexProbabilityHelper {
  parameters : HestonParameters
  t : Double
  x : Double
  c_inf : Double
}

///|
fn HestonComplexProbabilityHelper::new(
  parameters : HestonParameters,
  x : Double,
  t : Double,
) -> Self {
  let rho = parameters.rho
  let sigma = parameters.sigma
  let c_inf = min_double(
      10.0,
      max_double(0.0001, (1.0 - rho * rho).sqrt() / sigma),
    ) *
    (parameters.v0 + parameters.kappa * parameters.theta * t)
  { parameters, t, x, c_inf, }
}

///|
fn HestonComplexProbabilityHelper::p0(
  self : HestonComplexProbabilityHelper,
  p_x : Double,
) -> Double {
  if p_x < @base.QL_EPSILON {
    return 0.0
  }
  let u_x = max_double(@base.QL_EPSILON, -@math.ln(p_x) / self.c_inf)
  let denominator = @complex.Complex::new(0.0, imag=u_x).mul_real(
    p_x * self.c_inf,
  )
  (self.phi(u_x) / denominator).real()
}

///|
fn HestonComplexProbabilityHelper::transform_phi(
  self : HestonComplexProbabilityHelper,
  x : Double,
) -> @complex.Complex {
  if x < @base.QL_EPSILON {
    return @complex.Complex::new(0.0)
  }
  let u_x = -@math.ln(x) / self.c_inf
  self.phi(u_x).div_real(x * self.c_inf)
}

///|
fn HestonComplexProbabilityHelper::phi(
  self : HestonComplexProbabilityHelper,
  p_x : Double,
) -> @complex.Complex {
  let parameters = self.parameters
  let sigma2 = parameters.sigma * parameters.sigma
  let g = heston_gamma(parameters, p_x)
  let omega = heston_omega(parameters, p_x)
  let gamma = (g - omega) / (g + omega)
  let exp_negative_omega_t = omega.mul_real(-self.t).exp()
  let numerator = @complex.Complex::new(1.0) - gamma * exp_negative_omega_t
  let denominator = @complex.Complex::new(1.0) - gamma
  let log_ratio = (numerator / denominator).log()
  let one = @complex.Complex::new(1.0)
  let variance_denominator = g +
    omega * (one + exp_negative_omega_t) / (one - exp_negative_omega_t)
  let drift_exponent = @complex.Complex::new(0.0, imag=p_x * self.x)
  let variance_exponent = @complex.Complex::new(p_x * p_x, imag=-p_x).mul_real(
      -parameters.v0,
    ) /
    variance_denominator
  let mean_reversion_exponent = ((g - omega).mul_real(self.t) -
  log_ratio.mul_real(2.0)).mul_real(
    parameters.kappa * parameters.theta / sigma2,
  )
  (drift_exponent + variance_exponent + mean_reversion_exponent)
  .exp()
  .mul_real(2.0)
}

///|
fn heston_gamma(
  parameters : HestonParameters,
  p_x : Double,
) -> @complex.Complex {
  @complex.Complex::new(
    parameters.kappa,
    imag=parameters.rho * parameters.sigma * p_x,
  )
}

///|
fn heston_omega(
  parameters : HestonParameters,
  p_x : Double,
) -> @complex.Complex {
  let gamma = heston_gamma(parameters, p_x)
  let radicand = gamma * gamma +
    @complex.Complex::new(p_x * p_x, imag=-p_x).mul_real(
      parameters.sigma * parameters.sigma,
    )
  radicand.sqrt()
}

///|
fn min_double(left : Double, right : Double) -> Double {
  if right < left {
    right
  } else {
    left
  }
}

///|
fn max_double(left : Double, right : Double) -> Double {
  if left < right {
    right
  } else {
    left
  }
}

///|
pub impl @densities.RiskNeutralDensityCalculator for HestonRNDCalculator with fn pdf(
  self,
  x,
  t,
) raise {
  self.pdf(x, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for HestonRNDCalculator with fn cdf(
  self,
  x,
  t,
) raise {
  self.cdf(x, t)
}

///|
pub impl @densities.RiskNeutralDensityCalculator for HestonRNDCalculator with fn invcdf(
  self,
  q,
  t,
) raise {
  self.invcdf(q, t)
}
