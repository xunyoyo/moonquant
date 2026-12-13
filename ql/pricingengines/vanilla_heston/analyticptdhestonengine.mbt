// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticptdhestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticptdhestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2017 Klaus Spanderen

///|
/// The two formulas supported by QuantLib's AnalyticPTDHestonEngine.
#derive(Eq)
pub(all) enum PTDHestonComplexLogFormula {
  Gatheral
  AndersenPiterbarg
}

///|
/// Analytic European option engine for the piecewise constant Heston model.
pub struct AnalyticPTDHestonEngine {
  priv base : @framework.GenericModelEngine[
    @equity.PiecewiseTimeDependentHestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv formula : PTDHestonComplexLogFormula
  priv integration : Integration
  priv epsilon : Double
  priv mut evaluations : Int32
}

///|
pub fn AnalyticPTDHestonEngine::new(
  model : @equity.PiecewiseTimeDependentHestonModel,
  integration_order~ : Int32 = 144,
) -> Self raise @base.QlError {
  AnalyticPTDHestonEngine::with_integration(
    model,
    Gatheral,
    Integration::gauss_laguerre(integration_order~),
    andersen_piterbarg_epsilon=@base.null(),
  )
}

///|
pub fn AnalyticPTDHestonEngine::with_tolerance(
  model : @equity.PiecewiseTimeDependentHestonModel,
  relative_tolerance : Double,
  max_evaluations : Int32,
) -> Self raise @base.QlError {
  AnalyticPTDHestonEngine::with_integration(
    model,
    Gatheral,
    Integration::gauss_lobatto(
      relative_tolerance,
      @base.null(),
      max_evaluations~,
    ),
    andersen_piterbarg_epsilon=@base.null(),
  )
}

///|
pub fn AnalyticPTDHestonEngine::with_integration(
  model : @equity.PiecewiseTimeDependentHestonModel,
  formula : PTDHestonComplexLogFormula,
  integration : Integration,
  andersen_piterbarg_epsilon~ : Double = 1.0e-8,
) -> Self raise @base.QlError {
  let base = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    base,
    formula,
    integration,
    epsilon: andersen_piterbarg_epsilon,
    evaluations: 0,
  }
}

///|
pub impl @observe.Observable for AnalyticPTDHestonEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPTDHestonEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPTDHestonEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPTDHestonEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticPTDHestonEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
#alias(numberOfEvaluations)
pub fn AnalyticPTDHestonEngine::number_of_evaluations(self : Self) -> Int32 {
  self.evaluations
}

///|
fn require_ptd_maturity(
  valid : Bool,
  term : Double,
  last_time : Double,
) -> Unit raise @base.QlError {
  if !valid {
    @base.ql_require(
      false,
      "maturity (\{term}) is too large, time grid is bounded by \{last_time}",
    )
  }
}

///|
fn ptd_last_interval(grid : @lattice.TimeGrid, term : Double) -> Int32 {
  let mut lower = 0
  let mut upper = grid.size()
  while lower < upper {
    let middle = lower + (upper - lower) / 2
    if grid[middle] < term {
      lower = middle + 1
    } else {
      upper = middle
    }
  }
  lower
}

///|
/// Propagates the affine coefficients across one interval, backward in time.
fn ptd_riccati_step(
  previous_d : @complex.Complex,
  k : @complex.Complex,
  root : @complex.Complex,
  sigma2 : Double,
  kappa_theta : Double,
  dt : Double,
) -> (@complex.Complex, @complex.Complex) {
  let minus = k - root
  let plus = k + root
  let g = minus / plus
  let shift = previous_d.mul_real(sigma2)
  let gt = (minus - shift) / (plus - shift)
  let decay = root.mul_real(-dt).exp()
  let denominator = @complex.Complex::real_sub(1.0, gt * decay)
  let log_ratio = (denominator / @complex.Complex::real_sub(1.0, gt)).log()
  let d = plus.div_real(sigma2) * (g - gt * decay) / denominator
  let c = (minus.mul_real(dt) - log_ratio.mul_real(2.0)).mul_real(
    kappa_theta / sigma2,
  )
  (d, c)
}

///|
#alias(lnChF)
pub fn AnalyticPTDHestonEngine::ln_chf(
  self : Self,
  z : @complex.Complex,
  term : Double,
) -> @complex.Complex raise {
  let model = self.base.model().get()
  let v0 = model.v0()
  let grid = model.time_grid()
  // D0317: QuantLib calls TimeGrid::back without checking for an empty grid.
  @base.ql_require(!grid.empty(), "empty model time grid in lnChF")
  let last_time = grid.back()
  require_ptd_maturity(term <= last_time, term, last_time)
  let mut d = c(0.0)
  let mut accumulated_c = c(0.0)
  let iz = c(-z.imag(), imag=z.real())
  let last = ptd_last_interval(grid, term)
  for i = last - 1; i >= 0; i = i - 1 {
    let begin = grid[i]
    let end = term.min(grid[i + 1])
    let t = 0.5 * (end + begin)
    let kappa = model.kappa(t)
    let sigma = model.sigma(t)
    let theta = model.theta(t)
    let rho = model.rho(t)
    let sigma2 = sigma * sigma
    let k = c(z.imag(), imag=-z.real()).mul_real(rho * sigma).add_real(kappa)
    let root = (k * k + (z * z + iz).mul_real(sigma2)).sqrt()
    let (next_d, increment_c) = ptd_riccati_step(
      d,
      k,
      root,
      sigma2,
      kappa * theta,
      end - begin,
    )
    accumulated_c = accumulated_c + increment_c
    d = next_d
  }
  d.mul_real(v0) + accumulated_c
}

///|
#alias(chF)
pub fn AnalyticPTDHestonEngine::chf(
  self : Self,
  z : @complex.Complex,
  term : Double,
) -> @complex.Complex raise {
  self.ln_chf(z, term).exp()
}

///|
fn ptd_fj_integrand(
  model : @equity.PiecewiseTimeDependentHestonModel,
  term : Double,
  strike : Double,
  j : Int32,
) -> ((Double) -> Double raise) raise {
  let v0 = model.v0()
  let x = @core_math.ln(model.s0())
  let sx = @core_math.ln(strike)
  let grid = model.time_grid()
  let rate_differences = Array::make(grid.size() - 1, 0.0)
  for i in 0..<rate_differences.length() {
    let begin = term.min(grid[i])
    let end = term.min(grid[i + 1])
    let r = @yield.YieldTermStructure::forward_rate_times(
      model.risk_free_rate().get(),
      begin,
      end,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ).rate()
    let q = @yield.YieldTermStructure::forward_rate_times(
      model.dividend_yield().get(),
      begin,
      end,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ).rate()
    rate_differences[i] = r - q
  }
  let sign = if j == 1 { 1.0 } else { -1.0 }
  fn(phi) raise {
    // QuantLib floors phi at single-precision epsilon.
    let phi = 1.1920928955078125e-7.max(phi)
    let mut d = c(0.0)
    let mut accumulated_c = c(0.0)
    for i = grid.size() - 1; i > 0; i = i - 1 {
      let begin = grid[i - 1]
      if begin < term {
        let end = term.min(grid[i])
        let dt = end - begin
        let t = 0.5 * (end + begin)
        let rho = model.rho(t)
        let sigma = model.sigma(t)
        let kappa = model.kappa(t)
        let theta = model.theta(t)
        let sigma2 = sigma * sigma
        let t0 = kappa - (if j == 1 { rho * sigma } else { 0.0 })
        let k = c(t0, imag=-(rho * sigma * phi))
        let root = (k * k - c(-phi, imag=sign).mul_real(sigma2 * phi)).sqrt()
        let (next_d, increment_c) = ptd_riccati_step(
          d,
          k,
          root,
          sigma2,
          kappa * theta,
          dt,
        )
        d = next_d
        let drift = c(0.0, imag=phi * rate_differences[i - 1] * dt)
        accumulated_c = increment_c + drift + accumulated_c
      }
    }
    (d.mul_real(v0) + accumulated_c + c(0.0, imag=phi * (x - sx))).exp().imag() /
    phi
  }
}

///|
fn ptd_ap_decay(
  model : @equity.PiecewiseTimeDependentHestonModel,
  grid : @lattice.TimeGrid,
  term : Double,
  v0 : Double,
) -> Double raise {
  let first_midpoint = 0.5 * grid[1]
  let rho = model.rho(first_midpoint)
  let d_inf = (-c((1.0 - rho * rho).sqrt(), imag=rho)).div_real(
    model.sigma(first_midpoint),
  )
  let last = ptd_last_interval(grid, term)
  let mut c_inf = c(0.0)
  for i in 0..<last {
    let begin = grid[i]
    let end = term.min(grid[i + 1])
    let t = 0.5 * (end + begin)
    let kappa = model.kappa(t)
    let theta = model.theta(t)
    let sigma = model.sigma(t)
    let rho = model.rho(t)
    c_inf = c_inf +
      c((1.0 - rho * rho).sqrt(), imag=rho).mul_real(
        -kappa * theta * (end - begin) / sigma,
      )
  }
  -(c_inf + d_inf.mul_real(v0)).real()
}

///|
pub fn AnalyticPTDHestonEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  // D0317: an unset exercise would be a null dereference in QuantLib.
  guard arguments.exercise is Some(exercise) else {
    return @base.ql_fail(
      "null exercise given in AnalyticPTDHestonEngine::calculate",
    )
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  guard arguments.payoff is Some(raw_payoff) &&
    @instruments.as_plain_vanilla_payoff(raw_payoff) is Some(payoff) else {
    return @base.ql_require(false, "non-striked payoff given")
  }
  let model = self.base.model().get()
  let v0 = model.v0()
  let spot = model.s0()
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let risk_free = model.risk_free_rate().get()
  let maturity = exercise.last_date()
  let term = @curvebase.TermStructure::day_counter(risk_free).year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    maturity,
  )
  let grid = model.time_grid()
  // D0317: QuantLib calls TimeGrid::back before checking the number of model points.
  @base.ql_require(!grid.empty(), "empty model time grid in calculate")
  let last_time = grid.back()
  // The outer check uses close_enough. Andersen–Piterbarg and lnChF
  // additionally enforce the exact grid bound, as in QuantLib v1.44.
  require_ptd_maturity(
    term < last_time || @special.close_enough(term, last_time),
    term,
    last_time,
  )
  let dr = @yield.YieldTermStructure::discount(risk_free, maturity)
  let dq = @yield.YieldTermStructure::discount(
    model.dividend_yield().get(),
    maturity,
  )
  @base.ql_require(grid.size() > 1, "at least two model points needed")
  let n = grid.size() - 1
  let mut kappa_avg = 0.0
  let mut theta_avg = 0.0
  let mut sigma_avg = 0.0
  let mut rho_avg = 0.0
  for i in 1..<=n {
    let t = 0.5 * (grid[i - 1] + grid[i])
    kappa_avg += model.kappa(t)
    theta_avg += model.theta(t)
    sigma_avg += model.sigma(t)
    rho_avg += model.rho(t)
  }
  kappa_avg /= n.to_double()
  theta_avg /= n.to_double()
  sigma_avg /= n.to_double()
  rho_avg /= n.to_double()
  self.evaluations = 0
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let value = match self.formula {
    Gatheral => {
      let c_inf = 0.2.min(
          0.0001.max((1.0 - rho_avg * rho_avg).sqrt() / sigma_avg),
        ) *
        (v0 + kappa_avg * theta_avg * term)
      let p1 = self.integration.calculate(
          c_inf,
          ptd_fj_integrand(model, term, strike, 1),
        ) /
        @base.M_PI
      self.evaluations += self.integration.number_of_evaluations()
      let p2 = self.integration.calculate(
          c_inf,
          ptd_fj_integrand(model, term, strike, 2),
        ) /
        @base.M_PI
      self.evaluations += self.integration.number_of_evaluations()
      let shift = match option_type {
        Call => 0.5
        Put => -0.5
      }
      spot * dq * (p1 + shift) - strike * dr * (p2 + shift)
    }
    AndersenPiterbarg => {
      require_ptd_maturity(term <= last_time, term, last_time)
      let decay = ptd_ap_decay(model, grid, term, v0)
      let ratio = dr / dq
      let forward = spot / ratio
      let epsilon = self.epsilon * @base.M_PI / ((strike * forward).sqrt() * dr)
      let average_variance = (1.0 - @core_math.exp(-kappa_avg * term)) *
        (v0 - theta_avg) /
        (kappa_avg * term) +
        theta_avg
      let bs_price = @formulas.BlackCalculator::new(
        @valuation.Call,
        strike,
        forward,
        (average_variance * term).sqrt(),
        discount=dr,
      ).value()
      let sigma_bs = average_variance.sqrt()
      let frequency = @core_math.ln(spot) -
        @core_math.ln(ratio) -
        @core_math.ln(strike)
      let integral = self.integration.calculate(
        decay,
        fn(u) raise {
          let z = c(u, imag=-0.5)
          let iz = c(-z.imag(), imag=z.real())
          let phi_bs = (z * z + iz)
            .mul_real(-0.5 * sigma_bs * sigma_bs * term)
            .exp()
          (c(0.0, imag=u * frequency).exp() * (phi_bs - self.chf(z, term)))
          .div_real(u * u + 0.25)
          .real()
        },
        max_bound=() => {
          Integration::andersen_piterbarg_integration_limit(
            decay, epsilon, v0, term,
          )
        },
      )
      let h_cv = integral * (strike * forward).sqrt() * dr / @base.M_PI
      self.evaluations += self.integration.number_of_evaluations()
      match option_type {
        Call => bs_price + h_cv
        Put => bs_price + h_cv - dr * (forward - strike)
      }
    }
  }
  self.base.get_results().instrument_results.set_values(value~)
}
