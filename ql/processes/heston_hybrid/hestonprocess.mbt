// Ported from QuantLib v1.44 ql/processes/hestonprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/hestonprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2007, 2009, 2014 Klaus Spanderen

///|
/// Square-root stochastic-volatility Heston process.
#derive(Eq)
pub(all) enum Discretization {
  PartialTruncation
  FullTruncation
  Reflection
  NonCentralChiSquareVariance
  QuadraticExponential
  QuadraticExponentialMartingale
  BroadieKayaExactSchemeLobatto
  BroadieKayaExactSchemeLaguerre
  BroadieKayaExactSchemeTrapezoidal
}

///|
pub struct HestonProcess {
  base : @processes.StochasticProcessBase
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure]
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure]
  s0 : @observe.Handle[&@quotes.Quote]
  initial_variance : Double
  mean_reversion : Double
  long_run_variance : Double
  volatility_of_variance : Double
  correlation : Double
  discretization : Discretization
}

///|
pub fn HestonProcess::new(
  risk_free_rate : @observe.Handle[&@yield.YieldTermStructure],
  dividend_yield : @observe.Handle[&@yield.YieldTermStructure],
  s0 : @observe.Handle[&@quotes.Quote],
  v0 : Double,
  kappa : Double,
  theta : Double,
  sigma : Double,
  rho : Double,
  discretization~ : Discretization = QuadraticExponentialMartingale,
) -> HestonProcess raise @base.QlError {
  let base = @processes.StochasticProcessBase::new(
    discretization=Some(@core.EulerDiscretization::new()),
  )
  base.node().register_with(@observe.Observable::node(risk_free_rate))
  base.node().register_with(@observe.Observable::node(dividend_yield))
  base.node().register_with(@observe.Observable::node(s0))
  {
    base,
    risk_free_rate,
    dividend_yield,
    s0,
    initial_variance: v0,
    mean_reversion: kappa,
    long_run_variance: theta,
    volatility_of_variance: sigma,
    correlation: rho,
    discretization,
  }
}

///|
pub fn HestonProcess::size(_self : HestonProcess) -> Int32 {
  2
}

///|
pub fn HestonProcess::factors(self : HestonProcess) -> Int32 {
  match self.discretization {
    BroadieKayaExactSchemeLobatto
    | BroadieKayaExactSchemeLaguerre
    | BroadieKayaExactSchemeTrapezoidal => 3
    _ => 2
  }
}

///|
pub fn HestonProcess::initial_values(
  self : HestonProcess,
) -> @linear_algebra.QlArray raise @base.QlError {
  let values = @linear_algebra.QlArray::new(2)
  values.set(0, self.s0.get().value())
  values.set(1, self.initial_variance)
  values
}

///|
pub fn HestonProcess::v0(self : HestonProcess) -> Double {
  self.initial_variance
}

///|
pub fn HestonProcess::rho(self : HestonProcess) -> Double {
  self.correlation
}

///|
pub fn HestonProcess::kappa(self : HestonProcess) -> Double {
  self.mean_reversion
}

///|
pub fn HestonProcess::theta(self : HestonProcess) -> Double {
  self.long_run_variance
}

///|
pub fn HestonProcess::sigma(self : HestonProcess) -> Double {
  self.volatility_of_variance
}

///|
pub fn HestonProcess::s0(
  self : HestonProcess,
) -> @observe.Handle[&@quotes.Quote] {
  self.s0
}

///|
pub fn HestonProcess::dividend_yield(
  self : HestonProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.dividend_yield
}

///|
pub fn HestonProcess::risk_free_rate(
  self : HestonProcess,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.risk_free_rate
}

///|
pub impl @observe.Observable for HestonProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn base(self) {
  self.base
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn size(self) {
  HestonProcess::size(self)
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn factors(self) {
  HestonProcess::factors(self)
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn initial_values(
  self,
) raise {
  HestonProcess::initial_values(self)
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn drift(
  self,
  t,
  x,
) raise {
  let variance = x.at(1)
  let vol = if variance > 0.0 {
    variance.sqrt()
  } else if self.discretization == Reflection {
    -(-variance).sqrt()
  } else {
    0.0
  }
  let risk = self.risk_free_rate
    .get()
    .forward_rate_times(t, t, @curvebase.Continuous)
    .rate()
  let dividend = self.dividend_yield
    .get()
    .forward_rate_times(t, t, @curvebase.Continuous)
    .rate()
  let variance_drift = match self.discretization {
    PartialTruncation =>
      self.mean_reversion * (self.long_run_variance - variance)
    _ => self.mean_reversion * (self.long_run_variance - vol * vol)
  }
  @linear_algebra.QlArray::from_iter(
    [risk - dividend - 0.5 * vol * vol, variance_drift].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn diffusion(
  self,
  _t,
  x,
) raise {
  let variance = x.at(1)
  let vol = if variance > 0.0 {
    variance.sqrt()
  } else if self.discretization == Reflection {
    -(-variance).sqrt()
  } else {
    0.00000001
  }
  let sigma2 = self.volatility_of_variance * vol
  let matrix = @linear_algebra.Matrix::new(2, 2)
  matrix.set((0, 0), vol)
  matrix.set((0, 1), 0.0)
  matrix.set((1, 0), self.correlation * sigma2)
  matrix.set(
    (1, 1),
    (1.0 - self.correlation * self.correlation).sqrt() * sigma2,
  )
  matrix
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn apply(
  self,
  x0,
  dx,
) raise {
  @linear_algebra.QlArray::from_iter(
    [x0.at(0) * @math.exp(dx.at(0)), x0.at(1) + dx.at(1)].iter(),
  )
}

///|
fn HestonProcess::variance_distribution(
  self : HestonProcess,
  variance : Double,
  dw : Double,
  dt : Double,
) -> Double raise @base.QlError {
  let decay = @math.exp(-self.mean_reversion * dt)
  let degrees = 4.0 *
    self.long_run_variance *
    self.mean_reversion /
    (self.volatility_of_variance * self.volatility_of_variance)
  let noncentrality = 4.0 *
    self.mean_reversion *
    decay /
    (self.volatility_of_variance * self.volatility_of_variance * (1.0 - decay)) *
    variance
  let raw_probability = @distributions.CumulativeNormalDistribution::new().evaluate(
    dw,
  )
  let probability = if raw_probability < 0.0 {
    0.0
  } else if raw_probability > 1.0 - @base.QL_EPSILON {
    1.0 - @base.QL_EPSILON
  } else {
    raw_probability
  }
  let scale = self.volatility_of_variance *
    self.volatility_of_variance *
    (1.0 - decay) /
    (4.0 * self.mean_reversion)
  let inverse = @distributions.InverseNonCentralCumulativeChiSquareDistribution::new(
    degrees,
    noncentrality,
    max_evaluations=100,
  )
  let quantile = inverse.evaluate(probability) catch {
    _ => @base.ql_fail("noncentral chi-square inversion failed")
  }
  scale * quantile
}

///|
fn HestonProcess::heston_phi(
  self : HestonProcess,
  a : @complex.Complex,
  nu0 : Double,
  nut : Double,
  dt : Double,
) -> @complex.Complex raise @base.QlError {
  let kappa = self.mean_reversion
  let sigma2 = self.volatility_of_variance * self.volatility_of_variance
  let ga = @complex.Complex::new(
    kappa * kappa + 2.0 * sigma2 * a.imag(),
    imag=-2.0 * sigma2 * a.real(),
  )
  let ga = ga.sqrt()
  let exp_ga = ga.mul_real(-dt).exp()
  let exp_half_ga = ga.mul_real(-0.5 * dt).exp()
  let exp_kappa = @math.exp(-kappa * dt)
  let one_minus_ga = @complex.Complex::new(1.0) - exp_ga
  let one_plus_ga = @complex.Complex::new(1.0) + exp_ga
  let z = ga * exp_half_ga / one_minus_ga
  let log_z = ga.mul_real(-0.5 * dt) + (ga / one_minus_ga).log()
  let alpha = ga * exp_half_ga.mul_real(4.0 / sigma2) / one_minus_ga
  let beta = @complex.Complex::new(
    4.0 * kappa * @math.exp(-0.5 * kappa * dt) / (sigma2 * (1.0 - exp_kappa)),
  )
  let nu = 2.0 * self.long_run_variance * kappa / sigma2 - 1.0
  let drift0 = kappa * (1.0 + exp_kappa) / (1.0 - exp_kappa)
  let drift1 = ga * one_plus_ga / one_minus_ga
  let exponent = (@complex.Complex::new(drift0) - drift1)
    .mul_real((nu0 + nut) / sigma2)
    .exp()
  let prefactor = ga *
    exp_half_ga *
    @complex.Complex::new(
      @math.exp(0.5 * kappa * dt) * (1.0 - exp_kappa) / kappa,
    ) /
    one_minus_ga
  let power = log_z.mul_real(nu).exp() / z.pow_real(nu)
  let bessel_ratio = if nut > 0.00000001 {
    let argument = @complex.Complex::new((nu0 * nut).sqrt()) * alpha
    let denominator = @complex.Complex::new((nu0 * nut).sqrt()) * beta
    @distributions.modified_bessel_function_i_complex(nu, argument) /
    @distributions.modified_bessel_function_i_complex(nu, denominator)
  } else {
    (alpha / beta).pow_real(nu)
  }
  prefactor * exponent * power * bessel_ratio
}

///|
fn HestonProcess::heston_ch(
  self : HestonProcess,
  x : Double,
  u : Double,
  nu0 : Double,
  nut : Double,
  dt : Double,
) -> Double raise @base.QlError {
  let characteristic = HestonProcess::heston_phi(
    self,
    @complex.Complex::new(u),
    nu0,
    nut,
    dt,
  )
  @base.M_2_PI * @math.sin(u * x) / u * characteristic.real()
}

///|
fn HestonProcess::heston_cdf_nu_ds(
  self : HestonProcess,
  x : Double,
  nu0 : Double,
  nut : Double,
  dt : Double,
) -> Double raise @base.QlError {
  let tolerance = 0.0001
  let mut upper = 1.0
  while HestonProcess::heston_phi(
          self,
          @complex.Complex::new(upper),
          nu0,
          nut,
          dt,
        ).abs() /
        upper >
        tolerance {
    upper *= 2.0
  }
  match self.discretization {
    BroadieKayaExactSchemeLaguerre => {
      let rule = @integrals.QuadratureRule::rule(
        @integrals.GaussLaguerreIntegration::new(128),
      )
      if x >= upper {
        1.0
      } else {
        let value = rule.call(fn(u) raise {
          HestonProcess::heston_ch(self, x, u, nu0, nut, dt)
        }) catch {
          _ => @base.ql_fail("Heston CDF quadrature failed")
        }
        if value < 0.0 {
          0.0
        } else if value > 1.0 {
          1.0
        } else {
          value
        }
      }
    }
    BroadieKayaExactSchemeLobatto =>
      if x >= upper {
        1.0
      } else {
        let integrator = @integrals.GaussLobattoIntegral::new(10000, tolerance)
        @integrals.Integrator::integrate(
          integrator,
          fn(u) raise { HestonProcess::heston_ch(self, x, u, nu0, nut, dt) },
          @base.QL_EPSILON,
          upper,
        ) catch {
          _ => @base.ql_fail("Heston CDF quadrature failed")
        }
      }
    BroadieKayaExactSchemeTrapezoidal => {
      let h = 0.05
      let mut sum = @base.M_2_PI * @integrals.si(0.5 * h * x)
      let mut si_previous = @integrals.si(0.5 * h * x)
      let mut index = 0
      let mut term = 1.0
      while term > tolerance && index < 100000 {
        index += 1
        let u = h * index.to_double()
        let si_next = @integrals.si(x * (u + 0.5 * h))
        let value = HestonProcess::heston_phi(
          self,
          @complex.Complex::new(u),
          nu0,
          nut,
          dt,
        )
        sum += @base.M_2_PI * value.real() * (si_next - si_previous)
        si_previous = si_next
        term = @base.M_2_PI * value.abs() / index.to_double()
      }
      sum
    }
    _ => @base.ql_fail("unknown integration method")
  }
}

///|
struct HestonCdfEquation {
  process : HestonProcess
  initial_variance : Double
  final_variance : Double
  dt : Double
  probability : Double
}

///|
impl @solvers1d.SolverFunction for HestonCdfEquation with fn value(self, x) raise {
  HestonProcess::heston_cdf_nu_ds(
    self.process,
    x,
    self.initial_variance,
    self.final_variance,
    self.dt,
  ) -
  self.probability
}

///|
impl @solvers1d.SolverFunction for HestonCdfEquation with fn derivative(_, _) {
  None
}

///|
fn HestonProcess::heston_cornish_fisher_eps(
  self : HestonProcess,
  nu0 : Double,
  nut : Double,
  dt : Double,
  epsilon : Double,
) -> Double raise @base.QlError {
  let d = 0.01
  let p2 = HestonProcess::heston_phi(
    self,
    @complex.Complex::new(0.0, imag=-2.0 * d),
    nu0,
    nut,
    dt,
  ).real()
  let p1 = HestonProcess::heston_phi(
    self,
    @complex.Complex::new(0.0, imag=-d),
    nu0,
    nut,
    dt,
  ).real()
  let p0 = HestonProcess::heston_phi(
    self,
    @complex.Complex::new(0.0),
    nu0,
    nut,
    dt,
  ).real()
  let pm1 = HestonProcess::heston_phi(
    self,
    @complex.Complex::new(0.0, imag=d),
    nu0,
    nut,
    dt,
  ).real()
  let pm2 = HestonProcess::heston_phi(
    self,
    @complex.Complex::new(0.0, imag=2.0 * d),
    nu0,
    nut,
    dt,
  ).real()
  let average = (pm2 - 8.0 * pm1 + 8.0 * p1 - p2) / (12.0 * d)
  let second_moment = (-pm2 + 16.0 * pm1 - 30.0 * p0 + 16.0 * p1 - p2) /
    (12.0 * d * d)
  let variance = second_moment - average * average
  let std_dev = variance.sqrt()
  let third_moment = (-0.5 * pm2 + pm1 - p1 + 0.5 * p2) / (d * d * d)
  let skew = (
      third_moment - 3.0 * variance * average - average * average * average
    ) /
    (variance * std_dev)
  let fourth_moment = (pm2 - 4.0 * pm1 + 6.0 * p0 - 4.0 * p1 + p2) /
    (d * d * d * d)
  let kurtosis = (
      fourth_moment -
      4.0 * third_moment * average +
      6.0 * second_moment * average * average -
      3.0 * average * average * average * average
    ) /
    (variance * variance)
  let q = @distributions.InverseCumulativeNormal::new().evaluate(1.0 - epsilon)
  let w = q +
    (q * q - 1.0) / 6.0 * skew +
    (q * q * q - 3.0 * q) / 24.0 * (kurtosis - 3.0) -
    (2.0 * q * q * q - 5.0 * q) / 36.0 * skew * skew
  average + w * std_dev
}

///|
fn HestonProcess::heston_int_ph(
  self : HestonProcess,
  a : Double,
  x : Double,
  y : Double,
  nu0 : Double,
  nut : Double,
  dt : Double,
) -> Double raise @base.QlError {
  let rule = @integrals.QuadratureRule::rule(
    @integrals.GaussLaguerreIntegration::new(128),
  )
  let fourier = rule.call(fn(u) raise {
    @base.M_2_PI *
    @math.cos(u * y) *
    HestonProcess::heston_phi(self, @complex.Complex::new(u), nu0, nut, dt).real()
  }) catch {
    _ => @base.ql_fail("Heston PDF Fourier integration failed")
  }
  let scaled = x -
    @math.ln(self.s0.get().value()) -
    a +
    y *
    (0.5 - self.correlation * self.mean_reversion / self.volatility_of_variance)
  let denominator = y * (1.0 - self.correlation * self.correlation)
  fourier /
  (2.0 * @base.M_PI * denominator).sqrt() *
  @math.exp(-0.5 * scaled * scaled / denominator)
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  let variance = x0.at(1)
  let vol = match self.discretization {
    Reflection => variance.abs().sqrt()
    _ => if variance > 0.0 { variance.sqrt() } else { 0.0 }
  }
  let rate = self.risk_free_rate
    .get()
    .forward_rate_times(t0, t0 + dt, @curvebase.Continuous)
    .rate()
  let dividend = self.dividend_yield
    .get()
    .forward_rate_times(t0, t0 + dt, @curvebase.Continuous)
    .rate()
  let sdt = dt.sqrt()
  let orthogonal = (1.0 - self.correlation * self.correlation).sqrt()
  let vol2 = self.volatility_of_variance * vol
  match self.discretization {
    PartialTruncation =>
      @linear_algebra.QlArray::from_iter(
        [
          x0.at(0) *
          @math.exp(
            (rate - dividend - 0.5 * vol * vol) * dt + vol * dw.at(0) * sdt,
          ),
          variance +
          self.mean_reversion * (self.long_run_variance - variance) * dt +
          vol2 * sdt * (self.correlation * dw.at(0) + orthogonal * dw.at(1)),
        ].iter(),
      )
    FullTruncation =>
      @linear_algebra.QlArray::from_iter(
        [
          x0.at(0) *
          @math.exp(
            (rate - dividend - 0.5 * vol * vol) * dt + vol * dw.at(0) * sdt,
          ),
          variance +
          self.mean_reversion * (self.long_run_variance - vol * vol) * dt +
          vol2 * sdt * (self.correlation * dw.at(0) + orthogonal * dw.at(1)),
        ].iter(),
      )
    Reflection =>
      @linear_algebra.QlArray::from_iter(
        [
          x0.at(0) *
          @math.exp(
            (rate - dividend - 0.5 * vol * vol) * dt + vol * dw.at(0) * sdt,
          ),
          vol * vol +
          self.mean_reversion * (self.long_run_variance - vol * vol) * dt +
          vol2 * sdt * (self.correlation * dw.at(0) + orthogonal * dw.at(1)),
        ].iter(),
      )
    NonCentralChiSquareVariance => {
      let next_variance = HestonProcess::variance_distribution(
        self,
        variance,
        dw.at(1),
        dt,
      )
      let drift = rate - dividend - 0.5 * vol * vol
      let decorrelated = (
          drift -
          self.correlation /
          self.volatility_of_variance *
          self.mean_reversion *
          (self.long_run_variance - vol * vol)
        ) *
        dt +
        vol * orthogonal * dw.at(0) * sdt
      let spot = x0.at(0) *
        @math.exp(
          decorrelated +
          self.correlation /
          self.volatility_of_variance *
          (next_variance - variance),
        )
      @linear_algebra.QlArray::from_iter([spot, next_variance].iter())
    }
    QuadraticExponential | QuadraticExponentialMartingale => {
      let decay = @math.exp(-self.mean_reversion * dt)
      let mean = self.long_run_variance +
        (variance - self.long_run_variance) * decay
      let variance2 = variance *
        self.volatility_of_variance *
        self.volatility_of_variance *
        decay /
        self.mean_reversion *
        (1.0 - decay) +
        self.long_run_variance *
        self.volatility_of_variance *
        self.volatility_of_variance /
        (2.0 * self.mean_reversion) *
        (1.0 - decay) *
        (1.0 - decay)
      let psi = variance2 / (mean * mean)
      let g1 = 0.5
      let g2 = 0.5
      let mut k0 = -self.correlation *
        self.mean_reversion *
        self.long_run_variance *
        dt /
        self.volatility_of_variance
      let k1 = g1 *
        dt *
        (
          self.mean_reversion * self.correlation / self.volatility_of_variance -
          0.5
        ) -
        self.correlation / self.volatility_of_variance
      let k2 = g2 *
        dt *
        (
          self.mean_reversion * self.correlation / self.volatility_of_variance -
          0.5
        ) +
        self.correlation / self.volatility_of_variance
      let k3 = g1 * dt * (1.0 - self.correlation * self.correlation)
      let k4 = g2 * dt * (1.0 - self.correlation * self.correlation)
      let a_coeff = k2 + 0.5 * k4
      let next_variance = if psi < 1.5 {
        let b2 = 2.0 / psi - 1.0 + (2.0 / psi * (2.0 / psi - 1.0)).sqrt()
        let b = b2.sqrt()
        let a = mean / (1.0 + b2)
        if self.discretization == QuadraticExponentialMartingale {
          @base.ql_require(a_coeff < 1.0 / (2.0 * a), "illegal value")
          k0 = -a_coeff * b2 * a / (1.0 - 2.0 * a_coeff * a) +
            0.5 * @math.ln(1.0 - 2.0 * a_coeff * a) -
            (k1 + 0.5 * k3) * variance
        }
        a * (b + dw.at(1)) * (b + dw.at(1))
      } else {
        let p = (psi - 1.0) / (psi + 1.0)
        let beta = (1.0 - p) / mean
        let u = @distributions.CumulativeNormalDistribution::new().evaluate(
          dw.at(1),
        )
        if self.discretization == QuadraticExponentialMartingale {
          @base.ql_require(a_coeff < beta, "illegal value")
          k0 = -@math.ln(p + beta * (1.0 - p) / (beta - a_coeff)) -
            (k1 + 0.5 * k3) * variance
        }
        if u <= p {
          0.0
        } else {
          @math.ln((1.0 - p) / (1.0 - u)) / beta
        }
      }
      let spot_drift = rate - dividend
      let spot = x0.at(0) *
        @math.exp(
          spot_drift * dt +
          k0 +
          k1 * variance +
          k2 * next_variance +
          (k3 * variance + k4 * next_variance).sqrt() * dw.at(0),
        )
      @linear_algebra.QlArray::from_iter([spot, next_variance].iter())
    }
    BroadieKayaExactSchemeLobatto
    | BroadieKayaExactSchemeLaguerre
    | BroadieKayaExactSchemeTrapezoidal => {
      let next_variance = HestonProcess::variance_distribution(
        self,
        variance,
        dw.at(1),
        dt,
      )
      let probability = @distributions.CumulativeNormalDistribution::new().evaluate(
        dw.at(2),
      )
      let bounded_probability = if probability < 0.0 {
        0.0
      } else if probability > 1.0 - @base.QL_EPSILON {
        1.0 - @base.QL_EPSILON
      } else {
        probability
      }
      let equation : &@solvers1d.SolverFunction = {
        process: self,
        initial_variance: variance,
        final_variance: next_variance,
        dt,
        probability: bounded_probability,
      }
      let integrated_variance = @solvers1d.Brent::new().solve_with_step(
        equation,
        0.00001,
        self.long_run_variance * dt,
        0.1 * self.long_run_variance * dt,
      ) catch {
        _ => @base.ql_fail("Broadie-Kaya integrated variance inversion failed")
      }
      let variance_brownian = (
          next_variance -
          variance -
          self.mean_reversion * self.long_run_variance * dt +
          self.mean_reversion * integrated_variance
        ) /
        self.volatility_of_variance
      let log_spot_drift = (rate - dividend) * dt -
        0.5 * integrated_variance +
        self.correlation * variance_brownian
      let spot = x0.at(0) *
        @math.exp(
          log_spot_drift +
          (1.0 - self.correlation * self.correlation).sqrt() *
          integrated_variance.sqrt() *
          dw.at(0),
        )
      @linear_algebra.QlArray::from_iter([spot, next_variance].iter())
    }
  }
}

///|
pub fn HestonProcess::pdf(
  self : HestonProcess,
  x : Double,
  v : Double,
  t : Double,
  eps~ : Double = 0.001,
) -> Double raise @base.QlError {
  let sigma2 = self.volatility_of_variance * self.volatility_of_variance
  let scale = sigma2 *
    (1.0 - @math.exp(-self.mean_reversion * t)) /
    (4.0 * self.mean_reversion)
  let a = @math.ln(
      self.dividend_yield.get().discount_time(t) /
      self.risk_free_rate.get().discount_time(t),
    ) +
    self.correlation /
    self.volatility_of_variance *
    (
      v -
      self.initial_variance -
      self.mean_reversion * self.long_run_variance * t
    )
  let df = 4.0 * self.long_run_variance * self.mean_reversion / sigma2
  let ncp = 4.0 *
    self.mean_reversion *
    @math.exp(-self.mean_reversion * t) /
    (sigma2 * (1.0 - @math.exp(-self.mean_reversion * t))) *
    self.initial_variance
  let epsilon_bound = 2.0 *
    HestonProcess::heston_cornish_fisher_eps(
      self,
      self.initial_variance,
      v,
      t,
      eps,
    )
  let upper = if epsilon_bound < 0.1 { 0.1 } else { epsilon_bound }
  let segment = @integrals.SegmentIntegral::new(100)
  let integral = @integrals.Integrator::integrate(
    segment,
    fn(y) raise {
      HestonProcess::heston_int_ph(self, a, x, y, self.initial_variance, v, t)
    },
    @base.QL_EPSILON,
    upper,
  ) catch {
    _ => @base.ql_fail("Heston PDF density integration failed")
  }
  let scaled_variance = v / scale
  let density = if ncp == 0.0 {
    @math.exp(-0.5 * scaled_variance) *
    @math.pow(scaled_variance, 0.5 * df - 1.0) /
    (
      @math.pow(2.0, 0.5 * df) *
      @distributions.GammaFunction::new().value(0.5 * df)
    )
  } else {
    0.5 *
    @math.exp(-0.5 * (scaled_variance + ncp)) *
    @math.pow(scaled_variance / ncp, 0.25 * df - 0.5) *
    @distributions.modified_bessel_function_i(
      0.5 * df - 1.0,
      (scaled_variance * ncp).sqrt(),
    )
  }
  integral * density / scale
}

///|
pub impl @processes.StochasticProcess for HestonProcess with fn time(self, date) raise {
  let curve = self.risk_free_rate.get()
  @curvebase.TermStructure::time_from_reference(curve, date)
}
