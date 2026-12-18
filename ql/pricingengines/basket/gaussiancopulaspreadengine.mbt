// Ported from QuantLib v1.44 ql/pricingengines/basket/gaussiancopulaspreadengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/gaussiancopulaspreadengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Yassine Idyiahia

///|
/// Gaussian copula engine for European spread options with smile marginals.
pub struct GaussianCopulaSpreadEngine {
  priv core : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  priv process1 : @equity.GeneralizedBlackScholesProcess
  priv process2 : @equity.GeneralizedBlackScholesProcess
  priv correlation : Double
  priv points : Int32
}

///|
pub fn GaussianCopulaSpreadEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
  n_points~ : Int32 = 64,
) -> Self raise @base.QlError {
  @base.ql_require(
    correlation >= -1.0 && correlation <= 1.0,
    "correlation must be in [-1, 1]",
  )
  @base.ql_require(
    physical_equal(
      process1.risk_free_rate().get(),
      process2.risk_free_rate().get(),
    ),
    "process1 and process2 must share the risk-free term structure",
  )
  let core = @valuation.GenericEngine::new(
    @options.BasketOptionArguments::new(),
    @instruments.MultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process1),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(process2),
  )
  { core, process1, process2, correlation, points: n_points, }
}

///|
pub impl @observe.Observable for GaussianCopulaSpreadEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for GaussianCopulaSpreadEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for GaussianCopulaSpreadEngine with fn calculate(
  self,
) raise {
  let arguments = self.core.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise.as_european_exercise()
    None => None
  }
  @base.ql_require(exercise is Some(_), "not a European exercise")
  let payoff = match arguments.payoff {
    Some(basket_payoff) =>
      match @options.as_spread_basket_payoff(basket_payoff) {
        Some(spread_payoff) =>
          match
            @instruments.as_plain_vanilla_payoff(
              @options.BasketPayoff::base_payoff(spread_payoff),
            ) {
            Some(payoff) => payoff
            None => @base.ql_fail("non-plain payoff given")
          }
        None => @base.ql_fail("spread payoff expected")
      }
    None => @base.ql_fail("spread payoff expected")
  }
  let maturity = @valuation.Exercise::last_date(exercise.unwrap())
  let fwd1 = self.process1.state_variable().get().value() *
    @yield.YieldTermStructure::discount(
      self.process1.dividend_yield().get(),
      maturity,
    ) /
    @yield.YieldTermStructure::discount(
      self.process1.risk_free_rate().get(),
      maturity,
    )
  let fwd2 = self.process2.state_variable().get().value() *
    @yield.YieldTermStructure::discount(
      self.process2.dividend_yield().get(),
      maturity,
    ) /
    @yield.YieldTermStructure::discount(
      self.process2.risk_free_rate().get(),
      maturity,
    )
  let discount = @yield.YieldTermStructure::discount(
    self.process1.risk_free_rate().get(),
    maturity,
  )
  let vol1 = self.process1.black_volatility().get()
  let vol2 = self.process2.black_volatility().get()
  let t1 = @curvebase.TermStructure::time_from_reference(vol1, maturity)
  let t2 = @curvebase.TermStructure::time_from_reference(vol2, maturity)
  let smile1 : &@volatility.SmileSection = @volatility.AtmSmileSection::new(
    @equityfx.BlackVolTermStructure::smile_section_time(vol1, t1),
    atm=fwd1,
  )
  let smile2 : &@volatility.SmileSection = @volatility.AtmSmileSection::new(
    @equityfx.BlackVolTermStructure::smile_section_time(vol2, t2),
    atm=fwd2,
  )
  let rnd1 = @models.SmileSectionRNDCalculator::new(smile1)
  let rnd2 = @models.SmileSectionRNDCalculator::new(smile2)
  let quadrature = @integrals.GaussianQuadrature::new(
    self.points,
    @integrals.GaussHermitePolynomial::new(),
  )
  let x = quadrature.x()
  let w = quadrature.weights()
  let normal = @distributions.CumulativeNormalDistribution::new()
  let rho_complement = (1.0 - self.correlation * self.correlation)
    .max(0.0)
    .sqrt()
  let norm_factor = 1.0 / @math.PI
  let mut sum = 0.0
  for i in 0..<quadrature.order() {
    let z1 = 1.4142135623730951 * x[i]
    let u1 = normal
      .evaluate(z1)
      .max(@base.QL_EPSILON)
      .min(1.0 - @base.QL_EPSILON)
    let s1 = @math.exp(rnd1.invcdf(u1))
    let exp_x1_squared = @math.exp(-x[i] * x[i])
    let mut inner_sum = 0.0
    for j in 0..<quadrature.order() {
      let z2_perp = 1.4142135623730951 * x[j]
      let z2 = self.correlation * z1 + rho_complement * z2_perp
      let u2 = normal
        .evaluate(z2)
        .max(@base.QL_EPSILON)
        .min(1.0 - @base.QL_EPSILON)
      let s2 = @math.exp(rnd2.invcdf(u2))
      let value = @valuation.Payoff::evaluate(payoff, s1 - s2)
      let kernel = exp_x1_squared * @math.exp(-x[j] * x[j])
      inner_sum += w[j] * kernel * value
    }
    sum += w[i] * inner_sum
  }
  @valuation.InstrumentResults::set_values(
    @valuation.InstrumentEngineResults::instrument_results(
      self.core.get_results(),
    ),
    value=discount * norm_factor * sum,
  )
}

///|
pub impl @options.BasketOptionEngine for GaussianCopulaSpreadEngine with fn core(
  self,
) {
  self.core
}
