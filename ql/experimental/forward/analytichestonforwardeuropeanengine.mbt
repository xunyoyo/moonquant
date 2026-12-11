// Ported from QuantLib v1.44 ql/experimental/forward/analytichestonforwardeuropeanengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/forward/analytichestonforwardeuropeanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Jack Gillett

///|
/// Analytic Heston engine for forward-starting European options.
pub struct AnalyticHestonForwardEuropeanEngine {
  priv core : @valuation.GenericEngine[
    @options.ForwardOptionArguments[@valuation.OptionArguments],
    @instruments.OneAssetOptionResults,
  ]
  priv process : @heston.HestonProcess
  priv integration_order : Int32
  priv v0 : Double
  priv rho : Double
  priv kappa : Double
  priv theta : Double
  priv sigma : Double
  priv dividend_yield : @observe.Handle[&@yield.YieldTermStructure]
  priv risk_free_rate : @observe.Handle[&@yield.YieldTermStructure]
  priv s0 : @observe.Handle[&@quotes.Quote]
  priv kappa_hat : Double
  priv theta_hat : Double
  priv r_parameter : Double
  priv outer_integrator : @integrals.GaussLegendreIntegration
}

///|
pub fn AnalyticHestonForwardEuropeanEngine::new(
  process : @heston.HestonProcess,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  let sigma = process.sigma()
  @base.ql_require(
    sigma > 0.1,
    "Very low values (<~10%) for Heston Vol-of-Vol cause numerical issues in this implementation of the propagator function, try using MCForwardEuropeanHestonEngine Monte-Carlo engine instead",
  )
  let kappa = process.kappa()
  let rho = process.rho()
  let theta = process.theta()
  let kappa_hat = kappa - rho * sigma
  let theta_hat = kappa * theta / kappa_hat
  let core = @valuation.GenericEngine::new(
    @options.ForwardOptionArguments::for_vanilla(),
    @instruments.OneAssetOptionResults::new(),
  )
  {
    core,
    process,
    integration_order,
    v0: process.v0(),
    rho,
    kappa,
    theta,
    sigma,
    dividend_yield: process.dividend_yield(),
    risk_free_rate: process.risk_free_rate(),
    s0: process.s0(),
    kappa_hat,
    theta_hat,
    r_parameter: 4.0 * kappa_hat * theta_hat / (sigma * sigma),
    outer_integrator: @integrals.GaussLegendreIntegration::new(128),
  }
}

///|
pub fn AnalyticHestonForwardEuropeanEngine::calculate(
  self : Self,
) -> Unit raise {
  let core = self.core
  let arguments = core.get_arguments()
  let results = core.get_results()
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  let option_arguments = arguments.base_arguments
  let exercise = option_arguments.exercise.unwrap()
  @base.ql_require(
    @valuation.Exercise::type_(exercise) == @valuation.European,
    "not an European option",
  )
  let payoff = match option_arguments.payoff {
    Some(payoff) => @instruments.as_plain_vanilla_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non plain vanilla payoff given")
  }

  let reset_date = arguments.reset_date.unwrap()
  let reset_time = @processes.StochasticProcess::time(self.process, reset_date)
  let expiry_time = @processes.StochasticProcess::time(
    self.process,
    @valuation.Exercise::last_date(exercise),
  )
  let tenor = expiry_time - reset_time
  let moneyness = arguments.moneyness.unwrap()
  let risk_free = self.risk_free_rate.get()
  let dividend = self.dividend_yield.get()
  let expiry_dcf = @yield.YieldTermStructure::discount_time(
    risk_free, expiry_time,
  )
  let reset_dcf = @yield.YieldTermStructure::discount_time(
    risk_free, reset_time,
  )
  let expiry_dividend_discount = @yield.YieldTermStructure::discount_time(
    dividend, expiry_time,
  )
  let reset_dividend_discount = @yield.YieldTermStructure::discount_time(
    dividend, reset_time,
  )
  let expiry_ratio = expiry_dcf / expiry_dividend_discount
  let reset_ratio = reset_dcf / reset_dividend_discount

  @base.ql_require(reset_time >= 0.0, "Reset Date cannot be in the past")
  @base.ql_require(expiry_time >= 0.0, "Expiry Date cannot be in the past")
  let phi_right_limit = 100.0
  let positive_rho = if self.rho > 0.0 { self.rho } else { 0.0 }
  let largest_variance = if self.v0 > self.theta { self.v0 } else { self.theta }
  let estimated_nu_right_limit = 10.0 *
    (1.0 + positive_rho) *
    self.sigma *
    (reset_time * largest_variance).sqrt()
  let nu_right_limit = if estimated_nu_right_limit > 2.0 {
    estimated_nu_right_limit
  } else {
    2.0
  }
  let probabilities = if reset_time <= 1.0e-3 {
    let reset_spot = @quotes.make_quote_handle(self.s0.get().value())
    self.calculate_p1p2(
      tenor,
      reset_spot,
      moneyness * self.s0.get().value(),
      expiry_ratio,
      phi_right_limit,
    )
  } else {
    self.calculate_p1p2_hat(
      tenor,
      reset_time,
      moneyness,
      expiry_ratio / reset_ratio,
      phi_right_limit,
      nu_right_limit,
    )
  }
  let spot = self.s0.get().value()
  let forward = spot / expiry_ratio
  let value = match @instruments.TypePayoff::option_type(payoff) {
    @valuation.Call =>
      expiry_dcf *
      (
        forward * probabilities.0 -
        moneyness * spot * probabilities.1 / reset_ratio
      )
    @valuation.Put =>
      expiry_dcf *
      (
        moneyness * spot * (1.0 - probabilities.1) / reset_ratio -
        forward * (1.0 - probabilities.0)
      )
  }
  results.instrument_results.set_values(value~)
  let additional = results.instrument_results.additional_results
  additional.set("dcf", @valuation.AdditionalResult::Real(expiry_dcf))
  additional.set(
    "qf",
    @valuation.AdditionalResult::Real(expiry_dividend_discount),
  )
  additional.set("expiryRatio", @valuation.AdditionalResult::Real(expiry_ratio))
  additional.set("resetRatio", @valuation.AdditionalResult::Real(reset_ratio))
  additional.set("moneyness", @valuation.AdditionalResult::Real(moneyness))
  additional.set("s0", @valuation.AdditionalResult::Real(spot))
  additional.set("fwd", @valuation.AdditionalResult::Real(forward))
  additional.set("resetTime", @valuation.AdditionalResult::Real(reset_time))
  additional.set("expiryTime", @valuation.AdditionalResult::Real(expiry_time))
  additional.set("P1Hat", @valuation.AdditionalResult::Real(probabilities.0))
  additional.set("P2Hat", @valuation.AdditionalResult::Real(probabilities.1))
  additional.set(
    "phiRightLimit",
    @valuation.AdditionalResult::Real(phi_right_limit),
  )
  additional.set(
    "nuRightLimit",
    @valuation.AdditionalResult::Real(nu_right_limit),
  )
}

///|
fn AnalyticHestonForwardEuropeanEngine::calculate_p1p2_hat(
  self : Self,
  tenor : Double,
  reset_time : Double,
  moneyness : Double,
  ratio : Double,
  phi_right_limit : Double,
  nu_right_limit : Double,
) -> (Double, Double) raise {
  let unit_quote = @quotes.make_quote_handle(1.0)
  let log_moneyness = @math.ln(moneyness * ratio)
  let integrator = @integrals.GaussLegendreIntegration::new(128)
  let p1_integral = @integrals.QuadratureRule::call(self.outer_integrator, fn(
      nu,
    ) raise {
      let variance = nu_right_limit * (0.5 * nu + 0.5 + 1.0e-8)
      let engine = self.forward_chf(unit_quote, variance)
      let integral = integrate_forward_heston_probability(
        integrator, engine, log_moneyness, tenor, true, phi_right_limit,
      )
      self.propagator(reset_time, variance) *
      (0.5 + integral / 3.141592653589793)
    }) *
    (0.5 * nu_right_limit)
  let p2_integral = @integrals.QuadratureRule::call(self.outer_integrator, fn(
      nu,
    ) raise {
      let variance = nu_right_limit * (0.5 * nu + 0.5 + 1.0e-8)
      let engine = self.forward_chf(unit_quote, variance)
      let integral = integrate_forward_heston_probability(
        integrator, engine, log_moneyness, tenor, false, phi_right_limit,
      )
      self.propagator(reset_time, variance) *
      (0.5 + integral / 3.141592653589793)
    }) *
    (0.5 * nu_right_limit)
  (p1_integral, p2_integral)
}

///|
pub fn AnalyticHestonForwardEuropeanEngine::propagator(
  self : Self,
  reset_time : Double,
  var_reset : Double,
) -> Double raise @base.QlError {
  let exp_term = @math.exp(-self.kappa_hat * reset_time)
  let b = 4.0 * self.kappa_hat / (self.sigma * self.sigma * (1.0 - exp_term))
  let lambda = b * exp_term * self.v0
  let term1 = @math.exp(-0.5 * (b * var_reset + lambda)) * b / 2.0
  let term2 = @math.pow(
    b * var_reset / lambda,
    0.5 * (self.r_parameter / 2.0 - 1.0),
  )
  let term3 = @distributions.modified_bessel_function_i(
    self.r_parameter / 2.0 - 1.0,
    (lambda * b * var_reset).sqrt(),
  )
  term1 * term2 * term3
}

///|
pub fn AnalyticHestonForwardEuropeanEngine::forward_chf(
  self : Self,
  spot_reset : @observe.Handle[&@quotes.Quote],
  var_reset : Double,
) -> @vanilla_heston.AnalyticHestonEngine raise @base.QlError {
  let process = @heston.HestonProcess::new(
    self.risk_free_rate,
    self.dividend_yield,
    spot_reset,
    var_reset,
    self.kappa,
    self.theta,
    self.sigma,
    self.rho,
  )
  let model = @equity.HestonModel::new(process)
  @vanilla_heston.AnalyticHestonEngine::new(
    model,
    integration_order=self.integration_order,
  )
}

///|
fn AnalyticHestonForwardEuropeanEngine::calculate_p1p2(
  self : Self,
  tenor : Double,
  spot : @observe.Handle[&@quotes.Quote],
  strike : Double,
  ratio : Double,
  phi_right_limit : Double,
) -> (Double, Double) raise {
  let engine = self.forward_chf(spot, self.v0)
  let log_strike = @math.ln(strike * ratio / spot.get().value())
  let integrator = @integrals.GaussLegendreIntegration::new(128)
  let p1 = integrate_forward_heston_probability(
    integrator, engine, log_strike, tenor, true, phi_right_limit,
  )
  let p2 = integrate_forward_heston_probability(
    integrator, engine, log_strike, tenor, false, phi_right_limit,
  )
  (0.5 + p1 / 3.141592653589793, 0.5 + p2 / 3.141592653589793)
}

///|
fn integrate_forward_heston_probability(
  integrator : @integrals.GaussLegendreIntegration,
  engine : @vanilla_heston.AnalyticHestonEngine,
  log_strike : Double,
  tenor : Double,
  p1 : Bool,
  phi_right_limit : Double,
) -> Double raise {
  @integrals.QuadratureRule::call(integrator, fn(phi) raise {
    let phi_dash = (0.5 + 1.0e-8 + 0.5 * phi) * phi_right_limit
    let imaginary = @complex.Complex::new(0.0, imag=1.0)
    let exponent = @complex.Complex::new(0.0, imag=-phi_dash * log_strike).exp()
    let denominator = imaginary.mul_real(phi_dash)
    let ratio = exponent * @complex.Complex::real_div(1.0, denominator)
    let adjustment = if p1 {
      @complex.Complex::new(0.0, imag=-1.0)
    } else {
      @complex.Complex::new(0.0)
    }
    let characteristic = @vanilla_heston.AnalyticHestonEngine::chf(
      engine,
      @complex.Complex::new(phi_dash) + adjustment,
      tenor,
    )
    0.5 * phi_right_limit * (ratio * characteristic).real()
  })
}

///|
pub impl @observe.Observable for AnalyticHestonForwardEuropeanEngine with fn node(
  self,
) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonForwardEuropeanEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHestonForwardEuropeanEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.ForwardVanillaOptionEngine for AnalyticHestonForwardEuropeanEngine with fn core(
  self,
) {
  self.core
}
