// Ported from QuantLib v1.44 ql/experimental/varianceoption/integralhestonvarianceoptionengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/varianceoption/integralhestonvarianceoptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Lorella Fatone
// Copyright (C) 2008 Francesca Mariani
// Copyright (C) 2008 Maria Cristina Recchioni
// Copyright (C) 2008 Francesco Zirilli
// Copyright (C) 2008 StatPro Italia srl

///|
/// Prices options on integrated variance under the Heston process.
pub struct IntegralHestonVarianceOptionEngine {
  priv engine : @valuation.GenericEngine[
    VarianceOptionArguments,
    VarianceOptionResults,
  ]
  priv process : @heston.HestonProcess
}

///|
pub fn IntegralHestonVarianceOptionEngine::new(
  process : @heston.HestonProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    VarianceOptionArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for IntegralHestonVarianceOptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralHestonVarianceOptionEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralHestonVarianceOptionEngine with fn calculate(
  self,
) {
  self.calculate()
}

///|
pub impl VarianceOptionEngine for IntegralHestonVarianceOptionEngine with fn core(
  self,
) {
  self.engine
}

///|
pub fn IntegralHestonVarianceOptionEngine::calculate(self : Self) -> Unit raise {
  @base.ql_require(
    self.process.dividend_yield().empty(),
    "this engine does not manage dividend yields",
  )
  let arguments = self.engine.get_arguments()
  let risk_free = self.process.risk_free_rate().get()
  let sigma = self.process.sigma()
  let kappa = self.process.kappa()
  let theta = self.process.theta()
  let v0 = self.process.v0()
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let maturity = arguments.maturity_date
  let tau = day_counter.year_fraction(today, maturity)
  let rate = @yield.YieldTermStructure::zero_rate_date(
    risk_free,
    maturity,
    day_counter,
    @curvebase.Continuous,
  ).rate()
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("no payoff given")
  }
  let value = match @instruments.as_plain_vanilla_payoff(payoff) {
    Some(plain) if @instruments.TypePayoff::option_type(plain) ==
      @valuation.Call =>
      ivop_one_dim(
        sigma,
        kappa,
        theta,
        v0,
        @instruments.StrikedTypePayoff::strike(plain),
        tau,
        rate,
      )
    _ =>
      ivop_two_dim(sigma, kappa, theta, v0, tau, rate, fn(variance) raise {
        @valuation.Payoff::evaluate(payoff, variance)
      })
  }
  self.engine.get_results().set_values(value=value * arguments.notional)
}

///|
fn variance_shape(
  sigma : Double,
  kappa : Double,
  theta : Double,
) -> Double raise @base.QlError {
  let s = 2.0 * kappa * theta / (sigma * sigma) - 1.0
  if s <= 0.0 {
    @base.ql_fail("this parameter must be greater than zero-> \{s}")
  } else {
    s + 1.0
  }
}

///|
/// Characteristic function of integrated variance with initial integral zero.
fn integrated_variance_transform(
  frequency : Double,
  sigma : Double,
  kappa : Double,
  v0 : Double,
  tau : Double,
  shape : Double,
) -> @complex.Complex {
  let zeta = @complex.Complex::new(
      kappa * kappa,
      imag=2.0 * sigma * sigma * frequency,
    )
    .sqrt()
    .mul_real(0.5)
  let decay = zeta.mul_real(-2.0 * tau).exp()
  let delta = zeta.sub_real(0.5 * kappa)
  let beta = zeta.add_real(0.5 * kappa) + decay * delta
  let gamma = @complex.Complex::real_sub(1.0, decay)
  let log_term = (zeta / beta).mul_real(2.0).log().mul_real(shape)
  let initial_term = @complex.Complex::new(0.0, imag=-v0 * frequency) *
    (gamma / beta)
  (log_term + initial_term + delta.mul_real(-shape * tau)).exp()
}

///|
fn alternating_sign(index : Int32) -> Double {
  if index % 2 == 0 {
    1.0
  } else {
    -1.0
  }
}

///|
/// Bailey–Swarztrauber integration with the specialized call payoff transform.
fn ivop_one_dim(
  sigma : Double,
  kappa : Double,
  theta : Double,
  v0 : Double,
  strike : Double,
  tau : Double,
  rate : Double,
) -> Double raise @base.QlError {
  let shape = variance_shape(sigma, kappa, theta)
  let spacing = @base.M_TWOPI.sqrt() / 256.0
  let count = (@base.M_TWOPI / (spacing * spacing)).to_int()
  let count_real = count.to_double()
  let mut sum = @complex.Complex::new(0.0)
  for j in 0..<count {
    let index = j.to_double()
    let frequency = (index - count_real / 2.0) * spacing
    let transform = integrated_variance_transform(
      frequency, sigma, kappa, v0, tau, shape,
    )
    let payoff_transform = if (frequency * frequency).sqrt() > 1.0e-6 {
      let ixi = @complex.Complex::new(0.0, imag=frequency)
      @complex.Complex::real_div(-strike, ixi) +
      ixi.mul_real(strike).exp().sub_real(1.0) / (ixi * ixi)
    } else {
      @complex.Complex::new(strike * strike * 0.5)
    }
    let phase = -@base.M_TWOPI * count_real * index * 0.5 / count_real
    let rotation = @complex.Complex::new(0.0, imag=phase).exp()
    sum = sum +
      (transform * payoff_transform).mul_real(alternating_sign(j)) * rotation
  }
  let correction = sum.mul_real(spacing).div_real(@base.M_TWOPI)
  let expected_excess = 0.0 -
    strike +
    theta * tau +
    (1.0 - @core_math.exp(-kappa * tau)) * (v0 - theta) / kappa
  let value = correction.add_real(expected_excess)
  let price = @core_math.exp(-rate * tau) * value.real()
  @base.ql_ensure(
    value.imag() <= 1.0e-12,
    "imaginary part option (must be zero) = \{value.imag()}",
  )
  price
}

///|
/// Integrates the discounted payoff against the Fourier-inverted density.
fn ivop_two_dim(
  sigma : Double,
  kappa : Double,
  theta : Double,
  v0 : Double,
  tau : Double,
  rate : Double,
  payoff : (Double) -> Double raise,
) -> Double raise {
  let shape = variance_shape(sigma, kappa, theta)
  let spacing = @base.M_TWOPI.sqrt() / 64.0
  let count = (@base.M_TWOPI / (spacing * spacing)).to_int()
  let count_real = count.to_double()
  let coefficients = FixedArray::makei(count, fn(j) {
    let frequency = (j.to_double() - count_real / 2.0) * spacing
    integrated_variance_transform(frequency, sigma, kappa, v0, tau, shape).mul_real(
      alternating_sign(j),
    )
  })
  let mut sum = 0.0
  for k in 0..<count {
    let index = k.to_double()
    let variance_grid = (index - count_real / 2.0) *
      @base.M_TWOPI /
      (count_real * spacing)
    let payoff_value = payoff(0.0 - variance_grid)
    let phase_step = @base.M_TWOPI * index / count_real
    let mut density_sum = 0.0
    for j in 0..<count {
      let phase = -j.to_double() * phase_step
      let coefficient = coefficients[j]
      density_sum = density_sum +
        (
          coefficient.real() * @core_math.cos(phase) -
          coefficient.imag() * @core_math.sin(phase)
        )
    }
    let density = density_sum * alternating_sign(k) * spacing / @base.M_TWOPI
    sum += payoff_value * density
  }
  @core_math.exp(-rate * tau) * (sum * spacing)
}
