// Ported from QuantLib v1.44 ql/pricingengines/vanilla/hestonexpansionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/hestonexpansionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Fabien Le Floc'h

///|
/// Selects the implied-volatility expansion used by the pricing engine.
pub(all) enum HestonExpansionFormula {
  LPP2
  LPP3
  Forde
}

///|
/// Prices European plain-vanilla options with a Heston implied-volatility expansion.
pub struct HestonExpansionEngine {
  priv base : @framework.GenericModelEngine[
    @equity.HestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv formula : HestonExpansionFormula
}

///|
pub fn HestonExpansionEngine::new(
  model : @equity.HestonModel,
  formula : HestonExpansionFormula,
) -> Self raise @base.QlError {
  {
    base: @framework.GenericModelEngine::from_model(
      @valuation.OptionArguments::new(),
      @instruments.OneAssetOptionResults::new(),
      model,
    ),
    formula,
  }
}

///|
pub fn HestonExpansionEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.base.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  // QuantLib hestonexpansionengine.cpp:56 uses a dynamic cast to
  // PlainVanillaPayoff. Reuse the payoff publication slot (D0245, K0056).
  guard arguments.payoff is Some(raw) &&
    @instruments.as_plain_vanilla_payoff(raw) is Some(payoff) else {
    @base.ql_require(false, "non plain vanilla payoff given")
    return
  }

  let model = self.base.model().get()
  let process = model.process()
  let expiry = exercise.last_date()
  let risk_free = process.risk_free_rate().get()
  let risk_free_discount = @yield.YieldTermStructure::discount(
    risk_free, expiry,
  )
  let dividend = process.dividend_yield().get()
  let dividend_discount = @yield.YieldTermStructure::discount(dividend, expiry)
  let spot = process.s0().get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying given")

  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let term = @processes.StochasticProcess::time(process, expiry)
  let forward = spot * dividend_discount / risk_free_discount
  let kappa = model.kappa()
  let theta = model.theta()
  let sigma = model.sigma()
  let v0 = model.v0()
  let rho = model.rho()
  let volatility = match self.formula {
    LPP2 =>
      LPP2HestonExpansion::new(kappa, theta, sigma, v0, rho, term).implied_volatility(
        strike, forward,
      )
    LPP3 =>
      LPP3HestonExpansion::new(kappa, theta, sigma, v0, rho, term).implied_volatility(
        strike, forward,
      )
    Forde =>
      FordeHestonExpansion::new(kappa, theta, sigma, v0, rho, term).implied_volatility(
        strike, forward,
      )
  }
  let value = @formulas.black_formula_from_payoff(
    payoff,
    forward,
    volatility * term.sqrt(),
    discount=risk_free_discount,
  )
  self.base.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for HestonExpansionEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for HestonExpansionEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for HestonExpansionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for HestonExpansionEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for HestonExpansionEngine with fn core(
  self,
) {
  self.base.engine()
}

///|
/// A Heston expansion for one expiry, reusable across strikes.
pub(open) trait HestonExpansion {
  fn implied_volatility(Self, Double, Double) -> Double
}

///|
/// Second-order Lorig, Pagliarani and Pascucci expansion (arXiv:1306.5447v3).
pub struct LPP2HestonExpansion {
  priv coefficients : FixedArray[Double]
}

///|
pub fn LPP2HestonExpansion::new(
  kappa : Double,
  theta : Double,
  sigma : Double,
  v0 : Double,
  rho : Double,
  term : Double,
) -> Self {
  let terms = HestonExpansionTerms::new(term, kappa, theta, sigma, v0, rho)
  { coefficients: [terms.lpp2_z0(), terms.lpp2_z1(), terms.lpp2_z2()], }
}

///|
pub fn LPP2HestonExpansion::implied_volatility(
  self : Self,
  strike : Double,
  forward : Double,
) -> Double {
  let x = @core_math.ln(strike / forward)
  let c = self.coefficients
  heston_expansion_floor(c[0] + x * (c[1] + x * c[2]))
}

///|
pub impl HestonExpansion for LPP2HestonExpansion with fn implied_volatility(
  self,
  strike,
  forward,
) {
  self.implied_volatility(strike, forward)
}

///|
/// Third-order Lorig, Pagliarani and Pascucci expansion (arXiv:1306.5447v3).
pub struct LPP3HestonExpansion {
  priv coefficients : FixedArray[Double]
}

///|
pub fn LPP3HestonExpansion::new(
  kappa : Double,
  theta : Double,
  sigma : Double,
  v0 : Double,
  rho : Double,
  term : Double,
) -> Self {
  let terms = HestonExpansionTerms::new(term, kappa, theta, sigma, v0, rho)
  {
    coefficients: [
      terms.lpp3_z0(),
      terms.lpp3_z1(),
      terms.lpp3_z2(),
      terms.lpp3_z3(),
    ],
  }
}

///|
pub fn LPP3HestonExpansion::implied_volatility(
  self : Self,
  strike : Double,
  forward : Double,
) -> Double {
  let x = @core_math.ln(strike / forward)
  let c = self.coefficients
  heston_expansion_floor(c[0] + x * (c[1] + x * (c[2] + x * c[3])))
}

///|
pub impl HestonExpansion for LPP3HestonExpansion with fn implied_volatility(
  self,
  strike,
  forward,
) {
  self.implied_volatility(strike, forward)
}

///|
/// Small-time Forde, Jacquier and Lee expansion (SIAM Journal on Financial Mathematics, 2012).
pub struct FordeHestonExpansion {
  priv coefficients : FixedArray[Double]
}

///|
pub fn FordeHestonExpansion::new(
  kappa : Double,
  theta : Double,
  sigma : Double,
  v0 : Double,
  rho : Double,
  term : Double,
) -> Self {
  let v0_sqrt = v0.sqrt()
  let rho_bar_square = 1.0 - rho * rho
  let sigma00 = v0_sqrt
  let sigma01 = v0_sqrt * (rho * sigma / (4 * v0))
  let sigma02 = v0_sqrt *
    ((1 - 5 * rho * rho / 2) / 24 * sigma * sigma / (v0 * v0))
  let a00 = -sigma * sigma / 12 * (1 - rho * rho / 4) +
    v0 * rho * sigma / 4 +
    kappa / 2 * (theta - v0)
  let a01 = rho *
    sigma /
    (24 * v0) *
    (
      sigma * sigma * rho_bar_square -
      2 * kappa * (theta + v0) +
      v0 * rho * sigma
    )
  let a02 = (
      176.0 * sigma * sigma -
      480 * kappa * theta -
      712 * rho * rho * sigma * sigma +
      521 * rho * rho * rho * rho * sigma * sigma +
      40 * sigma * rho * rho * rho * v0 +
      1040 * kappa * theta * rho * rho -
      80 * v0 * kappa * rho * rho
    ) *
    sigma *
    sigma /
    (v0 * v0 * 7680)
  {
    coefficients: [
      sigma00 * sigma00 + a00 * term,
      sigma00 * sigma01 * 2 + a01 * term,
      sigma00 * sigma02 * 2 + sigma01 * sigma01 + a02 * term,
      sigma01 * sigma02 * 2,
      sigma02 * sigma02,
    ],
  }
}

///|
pub fn FordeHestonExpansion::implied_volatility(
  self : Self,
  strike : Double,
  forward : Double,
) -> Double {
  let x = @core_math.ln(strike / forward)
  let c = self.coefficients
  let variance = c[0] + x * (c[1] + x * (c[2] + x * (c[3] + x * c[4])))
  heston_expansion_floor(variance).sqrt()
}

///|
pub impl HestonExpansion for FordeHestonExpansion with fn implied_volatility(
  self,
  strike,
  forward,
) {
  self.implied_volatility(strike, forward)
}

///|
fn heston_expansion_floor(value : Double) -> Double {
  // std::max(1e-8, value) selects the first operand when value is NaN.
  if 1.0e-8 < value {
    value
  } else {
    1.0e-8
  }
}

///|
// Inputs and repeated subexpressions for the two LPP coefficient formulas.
// The three numerators retain their distinct forms and rounding from QuantLib.
priv struct HestonExpansionTerms {
  t : Double
  kappa : Double
  theta : Double
  delta : Double
  y : Double
  rho : Double
  ekt : Double
  e2kt : Double
  e3kt : Double
  e4kt : Double
  average_variance : Double
  variance_numerator : Double
  scaled_variance : Double
  skew_numerator : Double
}

///|
fn HestonExpansionTerms::new(
  t : Double,
  kappa : Double,
  theta : Double,
  delta : Double,
  y : Double,
  rho : Double,
) -> Self {
  let ekt = @core_math.exp(kappa * t)
  let e2kt = ekt * ekt
  let e3kt = e2kt * ekt
  let e4kt = e2kt * e2kt
  let variance_numerator = -theta + kappa * t * theta + (theta - y) / ekt + y
  let scaled_variance = (1.0 + ekt * (-1.0 + kappa * t)) * theta +
    (-1.0 + ekt) * y
  let skew_numerator = (2.0 + kappa * t + ekt * (-2.0 + kappa * t)) * theta +
    (-1.0 + ekt - kappa * t) * y
  {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    e3kt,
    e4kt,
    average_variance: variance_numerator / (kappa * t),
    variance_numerator,
    scaled_variance,
    skew_numerator,
  }
}

///|
fn HestonExpansionTerms::lpp2_z0(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    e3kt,
    average_variance,
    variance_numerator,
    scaled_variance,
    skew_numerator,
    ..
  } = self
  let delta2 = @core_math.pow(delta, 2)
  let rho2 = @core_math.pow(rho, 2)
  let kappa2 = @core_math.pow(kappa, 2)
  (
    4.0 *
    delta2 *
    kappa *
    (
      -theta -
      4.0 * ekt * (theta + kappa * t * (theta - y)) +
      e2kt * ((5.0 - 2.0 * kappa * t) * theta - 2.0 * y) +
      2.0 * y
    ) *
    scaled_variance +
    128.0 *
    ekt *
    @core_math.pow(kappa, 3.0) *
    @core_math.pow(scaled_variance, 2.0) +
    32.0 * delta * ekt * kappa2 * rho * scaled_variance * skew_numerator +
    delta2 *
    ekt *
    rho2 *
    variance_numerator *
    @core_math.pow(skew_numerator, 2.0) +
    48.0 *
    delta2 *
    e2kt *
    kappa2 *
    rho2 *
    @core_math.pow(skew_numerator, 2.0) /
    scaled_variance -
    delta2 * rho2 * scaled_variance * @core_math.pow(skew_numerator, 2.0) +
    2.0 *
    delta2 *
    kappa *
    scaled_variance *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) -
    8.0 *
    delta2 *
    kappa2 *
    scaled_variance *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    variance_numerator
  ) /
  (
    128.0 *
    e3kt *
    @core_math.pow(kappa, 5.0) *
    @core_math.pow(t, 2.0) *
    @core_math.pow(average_variance, 1.5)
  )
}

///|
fn HestonExpansionTerms::lpp2_z1(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    average_variance,
    scaled_variance,
    ..
  } = self
  let kappa2 = @core_math.pow(kappa, 2)
  delta *
  rho *
  (
    -(delta * @core_math.pow(-1.0 + ekt, 2.0) * rho * (4.0 * theta - y) * y) +
    2.0 *
    ekt *
    @core_math.pow(kappa, 3.0) *
    @core_math.pow(t, 2.0) *
    theta *
    ((2.0 + 2.0 * ekt + delta * rho * t) * theta - (2.0 + delta * rho * t) * y) -
    2.0 *
    (-1.0 + ekt) *
    kappa *
    (2.0 * theta - y) *
    (
      (-1.0 + ekt) * (-2.0 + delta * rho * t) * theta +
      (-2.0 + 2.0 * ekt + delta * rho * t) * y
    ) +
    kappa2 *
    t *
    (
      (-1.0 + ekt) *
      (-4.0 + delta * rho * t + ekt * (-12.0 + delta * rho * t)) *
      @core_math.pow(theta, 2.0) +
      2.0 *
      (-4.0 + 4.0 * e2kt + delta * rho * t + 3.0 * delta * ekt * rho * t) *
      theta *
      y -
      (-4.0 + delta * rho * t + 2.0 * ekt * (2.0 + delta * rho * t)) *
      @core_math.pow(y, 2.0)
    )
  ) /
  (
    8.0 *
    kappa2 *
    t *
    Double::sqrt(average_variance) *
    @core_math.pow(scaled_variance, 2.0)
  )
}

///|
fn HestonExpansionTerms::lpp2_z2(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    average_variance,
    variance_numerator,
    skew_numerator,
    ..
  } = self
  let rho2 = @core_math.pow(rho, 2)
  @core_math.pow(delta, 2.0) *
  Double::sqrt(average_variance) *
  (
    -12.0 * rho2 * @core_math.pow(skew_numerator, 2.0) +
    variance_numerator *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    )
  ) /
  (16.0 * e2kt * @core_math.pow(variance_numerator, 4.0))
}

///|
fn HestonExpansionTerms::lpp3_z0(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    e3kt,
    e4kt,
    average_variance,
    variance_numerator,
    scaled_variance,
    skew_numerator,
  } = self
  let delta2 = @core_math.pow(delta, 2)
  let delta3 = @core_math.pow(delta, 3)
  let rho2 = @core_math.pow(rho, 2)
  let rho3 = @core_math.pow(rho, 3)
  let kappa2 = @core_math.pow(kappa, 2)
  let kappa3 = @core_math.pow(kappa, 3)
  let kappa4 = @core_math.pow(kappa, 4)
  let t2 = @core_math.pow(t, 2)
  let t3 = @core_math.pow(t, 3)
  let theta2 = @core_math.pow(theta, 2)
  let y2 = @core_math.pow(y, 2)
  (
    96.0 *
    delta2 *
    ekt *
    kappa3 *
    (
      -theta -
      4.0 * ekt * (theta + kappa * t * (theta - y)) +
      e2kt * ((5.0 - 2.0 * kappa * t) * theta - 2.0 * y) +
      2.0 * y
    ) *
    scaled_variance +
    3072.0 *
    e2kt *
    @core_math.pow(kappa, 5.0) *
    @core_math.pow(scaled_variance, 2.0) +
    96.0 *
    delta3 *
    ekt *
    kappa2 *
    rho *
    scaled_variance *
    (
      -2.0 * theta -
      kappa * t * theta -
      2.0 * ekt * (2.0 + kappa * t) * (2.0 * theta + kappa * t * (theta - y)) +
      e2kt * ((10.0 - 3.0 * kappa * t) * theta - 3.0 * y) +
      3.0 * y +
      2.0 * kappa * t * y
    ) +
    768.0 * delta * e2kt * kappa4 * rho * scaled_variance * skew_numerator +
    6.0 *
    delta3 *
    kappa *
    rho *
    (
      -theta -
      4.0 * ekt * (theta + kappa * t * (theta - y)) +
      e2kt * ((5.0 - 2.0 * kappa * t) * theta - 2.0 * y) +
      2.0 * y
    ) *
    scaled_variance *
    skew_numerator +
    24.0 *
    delta2 *
    e2kt *
    kappa2 *
    rho2 *
    variance_numerator *
    @core_math.pow(skew_numerator, 2.0) +
    1152.0 *
    delta2 *
    e3kt *
    kappa4 *
    rho2 *
    @core_math.pow(skew_numerator, 2.0) /
    scaled_variance -
    24.0 *
    delta2 *
    ekt *
    kappa2 *
    rho2 *
    scaled_variance *
    @core_math.pow(skew_numerator, 2.0) +
    80.0 * delta3 * ekt * kappa * rho3 * @core_math.pow(skew_numerator, 3.0) +
    delta3 *
    ekt *
    rho3 *
    variance_numerator *
    @core_math.pow(skew_numerator, 3.0) -
    1440.0 *
    delta3 *
    e3kt *
    kappa3 *
    rho3 *
    @core_math.pow(skew_numerator, 3.0) /
    @core_math.pow(scaled_variance, 2.0) -
    528.0 *
    delta3 *
    e2kt *
    kappa2 *
    rho3 *
    @core_math.pow(skew_numerator, 3.0) /
    scaled_variance -
    3.0 * delta3 * rho3 * scaled_variance * @core_math.pow(skew_numerator, 3.0) +
    384.0 *
    delta3 *
    e2kt *
    kappa3 *
    rho *
    (
      (
        2.0 +
        kappa * t +
        2.0 * ekt * @core_math.pow(2.0 + kappa * t, 2.0) +
        e2kt * (-10.0 + 3.0 * kappa * t)
      ) *
      theta +
      (
        -3.0 +
        3.0 * e2kt -
        2.0 * kappa * t -
        2.0 * ekt * kappa * t * (2.0 + kappa * t)
      ) *
      y
    ) -
    576.0 *
    delta3 *
    e2kt *
    kappa3 *
    rho *
    skew_numerator *
    (
      (
        1.0 +
        e2kt * (-5.0 + 2.0 * kappa * t + 4.0 * rho2 * (-3.0 + kappa * t)) +
        2.0 *
        ekt *
        (2.0 + 2.0 * kappa * t + rho2 * (6.0 + 4.0 * kappa * t + kappa2 * t2))
      ) *
      theta +
      2.0 *
      (
        -1.0 +
        e2kt * (1.0 + 2.0 * rho2) -
        ekt * (2.0 * kappa * t + rho2 * (2.0 + 2.0 * kappa * t + kappa2 * t2))
      ) *
      y
    ) /
    scaled_variance +
    delta3 *
    rho *
    scaled_variance *
    skew_numerator *
    (
      theta *
      (
        12.0 * ekt * kappa3 * rho2 * t2 +
        8.0 * @core_math.pow(-1.0 + ekt, 2.0) * rho2 * theta -
        (-1.0 + ekt) *
        kappa *
        (
          3.0 +
          8.0 * rho2 * t * theta +
          ekt * (15.0 + 8.0 * rho2 * (9.0 + t * theta))
        ) +
        2.0 *
        kappa2 *
        t *
        (
          rho2 * t * theta +
          2.0 * ekt * (3.0 + rho2 * (12.0 + t * theta)) +
          e2kt * (3.0 + rho2 * (12.0 + t * theta))
        )
      ) -
      2.0 *
      (
        6.0 * ekt * kappa3 * rho2 * t2 +
        4.0 * @core_math.pow(-1.0 + ekt, 2.0) * rho2 * theta +
        2.0 *
        kappa2 *
        t *
        (rho2 * t * theta + ekt * (3.0 + rho2 * (6.0 + t * theta))) -
        (-1.0 + ekt) *
        kappa *
        (
          3.0 +
          6.0 * rho2 * t * theta +
          ekt * (3.0 + 2.0 * rho2 * (6.0 + t * theta))
        )
      ) *
      y +
      2.0 * rho2 * @core_math.pow(1.0 - ekt + kappa * t, 2.0) * y2
    ) -
    40.0 *
    delta3 *
    kappa *
    rho *
    scaled_variance *
    skew_numerator *
    (
      theta *
      (
        12.0 * ekt * kappa3 * rho2 * t2 +
        8.0 * @core_math.pow(-1.0 + ekt, 2.0) * rho2 * theta -
        (-1.0 + ekt) *
        kappa *
        (
          3.0 +
          8.0 * rho2 * t * theta +
          ekt * (15.0 + 8.0 * rho2 * (9.0 + t * theta))
        ) +
        2.0 *
        kappa2 *
        t *
        (
          rho2 * t * theta +
          2.0 * ekt * (3.0 + rho2 * (12.0 + t * theta)) +
          e2kt * (3.0 + rho2 * (12.0 + t * theta))
        )
      ) -
      2.0 *
      (
        6.0 * ekt * kappa3 * rho2 * t2 +
        4.0 * @core_math.pow(-1.0 + ekt, 2.0) * rho2 * theta +
        2.0 *
        kappa2 *
        t *
        (rho2 * t * theta + ekt * (3.0 + rho2 * (6.0 + t * theta))) -
        (-1.0 + ekt) *
        kappa *
        (
          3.0 +
          6.0 * rho2 * t * theta +
          ekt * (3.0 + 2.0 * rho2 * (6.0 + t * theta))
        )
      ) *
      y +
      2.0 * rho2 * @core_math.pow(1.0 - ekt + kappa * t, 2.0) * y2
    ) /
    variance_numerator -
    12.0 *
    delta3 *
    kappa *
    rho *
    scaled_variance *
    (
      2.0 * theta +
      kappa * t * theta -
      y -
      kappa * t * y +
      ekt * ((-2.0 + kappa * t) * theta + y)
    ) *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        4.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      2.0 *
      ekt *
      (
        2.0 * (theta + kappa * t * (theta - y)) +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) +
    288.0 *
    delta3 *
    kappa2 *
    rho *
    scaled_variance *
    (
      2.0 * theta +
      kappa * t * theta -
      y -
      kappa * t * y +
      ekt * ((-2.0 + kappa * t) * theta + y)
    ) *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        4.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      2.0 *
      ekt *
      (
        2.0 * (theta + kappa * t * (theta - y)) +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    variance_numerator +
    48.0 *
    delta2 *
    ekt *
    kappa3 *
    scaled_variance *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) -
    192.0 *
    delta2 *
    ekt *
    kappa4 *
    scaled_variance *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    variance_numerator +
    3.0 *
    delta3 *
    kappa *
    rho *
    scaled_variance *
    skew_numerator *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) -
    12.0 *
    delta3 *
    kappa2 *
    rho *
    scaled_variance *
    skew_numerator *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    variance_numerator +
    4.0 *
    delta3 *
    kappa *
    rho *
    scaled_variance *
    (
      3.0 *
      (theta - 2.0 * y) *
      ((2.0 + kappa * t) * theta - (1.0 + kappa * t) * y) +
      3.0 *
      ekt *
      (
        6.0 * theta2 +
        theta * y -
        2.0 * y2 +
        kappa *
        (
          13.0 * t * theta2 +
          theta * (8.0 - 18.0 * t * y) +
          4.0 * y * (-3.0 + t * y)
        ) +
        4.0 *
        kappa2 *
        t *
        (theta + t * theta2 - 2.0 * t * theta * y + y * (-2.0 + t * y))
      ) +
      3.0 *
      e3kt *
      (
        10.0 * theta2 +
        2.0 * kappa2 * t * theta * (6.0 + 8.0 * rho2 + t * theta) -
        9.0 * theta * y +
        2.0 * y2 +
        kappa *
        (
          -9.0 * t * theta2 +
          4.0 * (3.0 + 4.0 * rho2) * y +
          theta * (-40.0 - 64.0 * rho2 + 4.0 * t * y)
        )
      ) +
      e2kt *
      (
        -54.0 * theta2 +
        8.0 * kappa4 * rho2 * t3 * (theta - y) +
        39.0 * theta * y -
        6.0 * y2 +
        24.0 * kappa3 * t2 * (theta + 2.0 * rho2 * theta - (1.0 + rho2) * y) +
        6.0 *
        kappa2 *
        t *
        (
          3.0 * t * theta2 -
          8.0 * (1.0 + rho2) * y +
          theta * (16.0 + 24.0 * rho2 - 3.0 * t * y)
        ) -
        3.0 *
        kappa *
        (
          5.0 * t * theta2 +
          2.0 * y * (8.0 * rho2 + 3.0 * t * y) -
          theta * (32.0 + 64.0 * rho2 + 17.0 * t * y)
        )
      )
    ) -
    48.0 *
    delta3 *
    kappa2 *
    rho *
    scaled_variance *
    (
      3.0 *
      (theta - 2.0 * y) *
      ((2.0 + kappa * t) * theta - (1.0 + kappa * t) * y) +
      3.0 *
      ekt *
      (
        6.0 * theta2 +
        theta * y -
        2.0 * y2 +
        kappa *
        (
          13.0 * t * theta2 +
          theta * (8.0 - 18.0 * t * y) +
          4.0 * y * (-3.0 + t * y)
        ) +
        4.0 *
        kappa2 *
        t *
        (theta + t * theta2 - 2.0 * t * theta * y + y * (-2.0 + t * y))
      ) +
      3.0 *
      e3kt *
      (
        10.0 * theta2 +
        2.0 * kappa2 * t * theta * (6.0 + 8.0 * rho2 + t * theta) -
        9.0 * theta * y +
        2.0 * y2 +
        kappa *
        (
          -9.0 * t * theta2 +
          4.0 * (3.0 + 4.0 * rho2) * y +
          theta * (-40.0 - 64.0 * rho2 + 4.0 * t * y)
        )
      ) +
      e2kt *
      (
        -54.0 * theta2 +
        8.0 * kappa4 * rho2 * t3 * (theta - y) +
        39.0 * theta * y -
        6.0 * y2 +
        24.0 * kappa3 * t2 * (theta + 2.0 * rho2 * theta - (1.0 + rho2) * y) +
        6.0 *
        kappa2 *
        t *
        (
          3.0 * t * theta2 -
          8.0 * (1.0 + rho2) * y +
          theta * (16.0 + 24.0 * rho2 - 3.0 * t * y)
        ) -
        3.0 *
        kappa *
        (
          5.0 * t * theta2 +
          2.0 * y * (8.0 * rho2 + 3.0 * t * y) -
          theta * (32.0 + 64.0 * rho2 + 17.0 * t * y)
        )
      )
    ) /
    variance_numerator +
    240.0 *
    delta3 *
    e2kt *
    kappa2 *
    rho *
    skew_numerator *
    (
      12.0 * ekt * kappa3 * rho2 * t2 * (theta - y) +
      2.0 *
      @core_math.pow(-1.0 + ekt, 2.0) *
      rho2 *
      @core_math.pow(-2.0 * theta + y, 2.0) -
      (-1.0 + ekt) *
      kappa *
      (
        8.0 * (1.0 + ekt) * rho2 * t * theta2 +
        2.0 * y * (-3.0 - 3.0 * ekt * (1.0 + 4.0 * rho2) + 2.0 * rho2 * t * y) +
        theta *
        (3.0 - 12.0 * rho2 * t * y + ekt * (15.0 + rho2 * (72.0 - 4.0 * t * y)))
      ) +
      2.0 *
      kappa2 *
      t *
      (
        e2kt * theta * (3.0 + rho2 * (12.0 + t * theta)) +
        rho2 * t * @core_math.pow(theta - y, 2.0) +
        2.0 *
        ekt *
        (
          rho2 * t * theta2 -
          3.0 * (y + 2.0 * rho2 * y) +
          theta * (3.0 + rho2 * (12.0 - t * y))
        )
      )
    ) /
    scaled_variance
  ) /
  (
    3072.0 *
    e4kt *
    @core_math.pow(kappa, 7.0) *
    t2 *
    @core_math.pow(average_variance, 1.5)
  )
}

///|
fn HestonExpansionTerms::lpp3_z1(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    e3kt,
    average_variance,
    variance_numerator,
    scaled_variance,
    skew_numerator,
    ..
  } = self
  let delta2 = @core_math.pow(delta, 2)
  let rho2 = @core_math.pow(rho, 2)
  let rho3 = @core_math.pow(rho, 3)
  let kappa2 = @core_math.pow(kappa, 2)
  let kappa3 = @core_math.pow(kappa, 3)
  let kappa4 = @core_math.pow(kappa, 4)
  let t2 = @core_math.pow(t, 2)
  let t3 = @core_math.pow(t, 3)
  let theta2 = @core_math.pow(theta, 2)
  let y2 = @core_math.pow(y, 2)
  delta *
  (
    768.0 * e2kt * kappa4 * rho * skew_numerator -
    576.0 *
    delta *
    e2kt *
    kappa3 *
    rho2 *
    @core_math.pow(skew_numerator, 2.0) /
    scaled_variance -
    10.0 * delta2 * rho3 * @core_math.pow(skew_numerator, 3.0) +
    6.0 *
    delta2 *
    kappa *
    rho3 *
    @core_math.pow(skew_numerator, 3.0) /
    variance_numerator -
    3360.0 *
    delta2 *
    e3kt *
    kappa3 *
    rho3 *
    @core_math.pow(skew_numerator, 3.0) /
    @core_math.pow(scaled_variance, 3.0) -
    288.0 *
    delta2 *
    e2kt *
    kappa2 *
    rho3 *
    @core_math.pow(skew_numerator, 3.0) /
    @core_math.pow(scaled_variance, 2.0) +
    234.0 *
    delta2 *
    ekt *
    kappa *
    rho3 *
    @core_math.pow(skew_numerator, 3.0) /
    scaled_variance -
    96.0 *
    delta *
    ekt *
    kappa3 *
    (
      (1.0 + 4.0 * ekt * (1.0 + kappa * t) + e2kt * (-5.0 + 2.0 * kappa * t)) *
      theta +
      2.0 * (-1.0 + e2kt - 2.0 * ekt * kappa * t) * y
    ) -
    12.0 *
    delta2 *
    kappa *
    rho *
    skew_numerator *
    (
      (1.0 + 4.0 * ekt * (1.0 + kappa * t) + e2kt * (-5.0 + 2.0 * kappa * t)) *
      theta +
      2.0 * (-1.0 + e2kt - 2.0 * ekt * kappa * t) * y
    ) -
    192.0 *
    delta2 *
    ekt *
    kappa2 *
    rho *
    (
      (
        2.0 +
        kappa * t +
        2.0 * ekt * @core_math.pow(2.0 + kappa * t, 2.0) +
        e2kt * (-10.0 + 3.0 * kappa * t)
      ) *
      theta +
      (
        -3.0 +
        3.0 * e2kt -
        2.0 * kappa * t -
        2.0 * ekt * kappa * t * (2.0 + kappa * t)
      ) *
      y
    ) -
    12.0 *
    delta2 *
    ekt *
    kappa2 *
    rho *
    skew_numerator *
    (
      (
        1.0 +
        e2kt * (-5.0 + 2.0 * kappa * t + 8.0 * rho2 * (-3.0 + kappa * t)) +
        4.0 *
        ekt *
        (1.0 + kappa * t + rho2 * (6.0 + 4.0 * kappa * t + kappa2 * t2))
      ) *
      theta +
      2.0 *
      (
        -1.0 +
        e2kt * (1.0 + 4.0 * rho2) -
        2.0 * ekt * (kappa * t + rho2 * (2.0 + 2.0 * kappa * t + kappa2 * t2))
      ) *
      y
    ) /
    scaled_variance +
    576.0 *
    delta2 *
    ekt *
    kappa2 *
    rho *
    skew_numerator *
    (
      (
        1.0 +
        e2kt * (-5.0 + 2.0 * kappa * t + 4.0 * rho2 * (-3.0 + kappa * t)) +
        2.0 *
        ekt *
        (2.0 + 2.0 * kappa * t + rho2 * (6.0 + 4.0 * kappa * t + kappa2 * t2))
      ) *
      theta +
      2.0 *
      (
        -1.0 +
        e2kt * (1.0 + 2.0 * rho2) -
        ekt * (2.0 * kappa * t + rho2 * (2.0 + 2.0 * kappa * t + kappa2 * t2))
      ) *
      y
    ) /
    scaled_variance +
    5.0 *
    delta2 *
    rho *
    scaled_variance *
    skew_numerator *
    (
      theta *
      (
        12.0 * ekt * kappa3 * rho2 * t2 +
        8.0 * @core_math.pow(-1.0 + ekt, 2.0) * rho2 * theta -
        (-1.0 + ekt) *
        kappa *
        (
          3.0 +
          8.0 * rho2 * t * theta +
          ekt * (15.0 + 8.0 * rho2 * (9.0 + t * theta))
        ) +
        2.0 *
        kappa2 *
        t *
        (
          rho2 * t * theta +
          2.0 * ekt * (3.0 + rho2 * (12.0 + t * theta)) +
          e2kt * (3.0 + rho2 * (12.0 + t * theta))
        )
      ) -
      2.0 *
      (
        6.0 * ekt * kappa3 * rho2 * t2 +
        4.0 * @core_math.pow(-1.0 + ekt, 2.0) * rho2 * theta +
        2.0 *
        kappa2 *
        t *
        (rho2 * t * theta + ekt * (3.0 + rho2 * (6.0 + t * theta))) -
        (-1.0 + ekt) *
        kappa *
        (
          3.0 +
          6.0 * rho2 * t * theta +
          ekt * (3.0 + 2.0 * rho2 * (6.0 + t * theta))
        )
      ) *
      y +
      2.0 * rho2 * @core_math.pow(1.0 - ekt + kappa * t, 2.0) * y2
    ) /
    (ekt * variance_numerator) -
    48.0 *
    delta2 *
    kappa *
    rho *
    scaled_variance *
    (
      2.0 * theta +
      kappa * t * theta -
      y -
      kappa * t * y +
      ekt * ((-2.0 + kappa * t) * theta + y)
    ) *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        4.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      2.0 *
      ekt *
      (
        2.0 * (theta + kappa * t * (theta - y)) +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    (ekt * variance_numerator) +
    96.0 *
    delta *
    kappa3 *
    scaled_variance *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    variance_numerator +
    9.0 *
    delta2 *
    kappa *
    rho *
    scaled_variance *
    skew_numerator *
    (
      theta -
      2.0 * y +
      e2kt *
      (
        -5.0 * theta +
        2.0 * kappa * t * theta +
        2.0 * y +
        8.0 * rho2 * ((-3.0 + kappa * t) * theta + y)
      ) +
      4.0 *
      ekt *
      (
        theta +
        kappa * t * theta -
        kappa * t * y +
        rho2 *
        (
          (6.0 + kappa * t * (4.0 + kappa * t)) * theta -
          (2.0 + kappa * t * (2.0 + kappa * t)) * y
        )
      )
    ) /
    (ekt * variance_numerator) -
    48.0 *
    delta2 *
    ekt *
    kappa2 *
    rho *
    (
      3.0 *
      (theta - 2.0 * y) *
      ((2.0 + kappa * t) * theta - (1.0 + kappa * t) * y) +
      3.0 *
      ekt *
      (
        6.0 * theta2 +
        theta * y -
        2.0 * y2 +
        kappa *
        (
          13.0 * t * theta2 +
          theta * (8.0 - 18.0 * t * y) +
          4.0 * y * (-3.0 + t * y)
        ) +
        4.0 *
        kappa2 *
        t *
        (theta + t * theta2 - 2.0 * t * theta * y + y * (-2.0 + t * y))
      ) +
      3.0 *
      e3kt *
      (
        10.0 * theta2 +
        2.0 * kappa2 * t * theta * (6.0 + 8.0 * rho2 + t * theta) -
        9.0 * theta * y +
        2.0 * y2 +
        kappa *
        (
          -9.0 * t * theta2 +
          4.0 * (3.0 + 4.0 * rho2) * y +
          theta * (-40.0 - 64.0 * rho2 + 4.0 * t * y)
        )
      ) +
      e2kt *
      (
        -54.0 * theta2 +
        8.0 * kappa4 * rho2 * t3 * (theta - y) +
        39.0 * theta * y -
        6.0 * y2 +
        24.0 * kappa3 * t2 * (theta + 2.0 * rho2 * theta - (1.0 + rho2) * y) +
        6.0 *
        kappa2 *
        t *
        (
          3.0 * t * theta2 -
          8.0 * (1.0 + rho2) * y +
          theta * (16.0 + 24.0 * rho2 - 3.0 * t * y)
        ) -
        3.0 *
        kappa *
        (
          5.0 * t * theta2 +
          2.0 * y * (8.0 * rho2 + 3.0 * t * y) -
          theta * (32.0 + 64.0 * rho2 + 17.0 * t * y)
        )
      )
    ) /
    scaled_variance +
    12.0 *
    delta2 *
    kappa *
    rho *
    scaled_variance *
    (
      3.0 *
      (theta - 2.0 * y) *
      ((2.0 + kappa * t) * theta - (1.0 + kappa * t) * y) +
      3.0 *
      ekt *
      (
        6.0 * theta2 +
        theta * y -
        2.0 * y2 +
        kappa *
        (
          13.0 * t * theta2 +
          theta * (8.0 - 18.0 * t * y) +
          4.0 * y * (-3.0 + t * y)
        ) +
        4.0 *
        kappa2 *
        t *
        (theta + t * theta2 - 2.0 * t * theta * y + y * (-2.0 + t * y))
      ) +
      3.0 *
      e3kt *
      (
        10.0 * theta2 +
        2.0 * kappa2 * t * theta * (6.0 + 8.0 * rho2 + t * theta) -
        9.0 * theta * y +
        2.0 * y2 +
        kappa *
        (
          -9.0 * t * theta2 +
          4.0 * (3.0 + 4.0 * rho2) * y +
          theta * (-40.0 - 64.0 * rho2 + 4.0 * t * y)
        )
      ) +
      e2kt *
      (
        -54.0 * theta2 +
        8.0 * kappa4 * rho2 * t3 * (theta - y) +
        39.0 * theta * y -
        6.0 * y2 +
        24.0 * kappa3 * t2 * (theta + 2.0 * rho2 * theta - (1.0 + rho2) * y) +
        6.0 *
        kappa2 *
        t *
        (
          3.0 * t * theta2 -
          8.0 * (1.0 + rho2) * y +
          theta * (16.0 + 24.0 * rho2 - 3.0 * t * y)
        ) -
        3.0 *
        kappa *
        (
          5.0 * t * theta2 +
          2.0 * y * (8.0 * rho2 + 3.0 * t * y) -
          theta * (32.0 + 64.0 * rho2 + 17.0 * t * y)
        )
      )
    ) /
    (ekt * variance_numerator) +
    240.0 *
    delta2 *
    e2kt *
    kappa2 *
    rho *
    skew_numerator *
    (
      12.0 * ekt * kappa3 * rho2 * t2 * (theta - y) +
      2.0 *
      @core_math.pow(-1.0 + ekt, 2.0) *
      rho2 *
      @core_math.pow(-2.0 * theta + y, 2.0) -
      (-1.0 + ekt) *
      kappa *
      (
        8.0 * (1.0 + ekt) * rho2 * t * theta2 +
        2.0 * y * (-3.0 - 3.0 * ekt * (1.0 + 4.0 * rho2) + 2.0 * rho2 * t * y) +
        theta *
        (3.0 - 12.0 * rho2 * t * y + ekt * (15.0 + rho2 * (72.0 - 4.0 * t * y)))
      ) +
      2.0 *
      kappa2 *
      t *
      (
        e2kt * theta * (3.0 + rho2 * (12.0 + t * theta)) +
        rho2 * t * @core_math.pow(theta - y, 2.0) +
        2.0 *
        ekt *
        (
          rho2 * t * theta2 -
          3.0 * (y + 2.0 * rho2 * y) +
          theta * (3.0 + rho2 * (12.0 - t * y))
        )
      )
    ) /
    @core_math.pow(scaled_variance, 2.0) -
    120.0 *
    delta2 *
    ekt *
    kappa *
    rho *
    skew_numerator *
    (
      12.0 * ekt * kappa3 * rho2 * t2 * (theta - y) +
      2.0 *
      @core_math.pow(-1.0 + ekt, 2.0) *
      rho2 *
      @core_math.pow(-2.0 * theta + y, 2.0) -
      (-1.0 + ekt) *
      kappa *
      (
        8.0 * (1.0 + ekt) * rho2 * t * theta2 +
        2.0 * y * (-3.0 - 3.0 * ekt * (1.0 + 4.0 * rho2) + 2.0 * rho2 * t * y) +
        theta *
        (3.0 - 12.0 * rho2 * t * y + ekt * (15.0 + rho2 * (72.0 - 4.0 * t * y)))
      ) +
      2.0 *
      kappa2 *
      t *
      (
        e2kt * theta * (3.0 + rho2 * (12.0 + t * theta)) +
        rho2 * t * @core_math.pow(theta - y, 2.0) +
        2.0 *
        ekt *
        (
          rho2 * t * theta2 -
          3.0 * (y + 2.0 * rho2 * y) +
          theta * (3.0 + rho2 * (12.0 - t * y))
        )
      )
    ) /
    scaled_variance
  ) /
  (
    1536.0 *
    e3kt *
    @core_math.pow(kappa, 6.0) *
    t2 *
    @core_math.pow(average_variance, 1.5)
  )
}

///|
fn HestonExpansionTerms::lpp3_z2(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    e3kt,
    average_variance,
    scaled_variance,
    ..
  } = self
  let rho2 = @core_math.pow(rho, 2)
  let rho3 = @core_math.pow(rho, 3)
  let kappa2 = @core_math.pow(kappa, 2)
  let theta2 = @core_math.pow(theta, 2)
  let theta3 = @core_math.pow(theta, 3)
  let y2 = @core_math.pow(y, 2)
  let y3 = @core_math.pow(y, 3)
  @core_math.pow(delta, 2.0) *
  (
    8.0 *
    e3kt *
    @core_math.pow(kappa, 5.0) *
    rho2 *
    @core_math.pow(t, 4.0) *
    (2.0 + delta * rho * t) *
    theta2 *
    (theta - y) -
    delta *
    @core_math.pow(-1.0 + ekt, 3.0) *
    rho *
    (
      2.0 * (-1.0 + ekt * (-5.0 + 24.0 * rho2)) * theta3 +
      (7.0 + ekt * (3.0 + 56.0 * rho2)) * theta2 * y -
      3.0 * (1.0 + ekt * (-3.0 + 8.0 * rho2)) * theta * y2 +
      2.0 * (-1.0 + ekt * (-1.0 + 2.0 * rho2)) * y3
    ) -
    @core_math.pow(-1.0 + ekt, 2.0) *
    kappa *
    (
      (
        -4.0 +
        delta * rho * t -
        8.0 *
        ekt *
        (2.0 - 12.0 * rho2 - 4.0 * delta * rho * t + 25.0 * delta * rho3 * t) +
        e2kt *
        (20.0 - 96.0 * rho2 + 3.0 * delta * rho * t + 56.0 * delta * rho3 * t)
      ) *
      theta3 -
      2.0 *
      (
        -8.0 +
        2.0 * delta * rho * t +
        e2kt *
        (24.0 - 80.0 * rho2 - 9.0 * delta * rho * t + 24.0 * delta * rho3 * t) -
        4.0 *
        ekt *
        (4.0 - 20.0 * rho2 - 10.0 * delta * rho * t + 39.0 * delta * rho3 * t)
      ) *
      theta2 *
      y +
      (
        5.0 * (-4.0 + delta * rho * t) +
        ekt *
        (
          -16.0 +
          80.0 * rho2 +
          57.0 * delta * rho * t -
          140.0 * delta * rho3 * t
        ) +
        2.0 *
        e2kt *
        (18.0 - 40.0 * rho2 - 3.0 * delta * rho * t + 6.0 * delta * rho3 * t)
      ) *
      theta *
      y2 +
      2.0 *
      (
        4.0 +
        e2kt * (-4.0 + 8.0 * rho2) -
        delta * rho * t +
        ekt * rho * (-8.0 * rho - 7.0 * delta * t + 14.0 * delta * rho2 * t)
      ) *
      y3
    ) +
    ekt *
    (-1.0 + ekt) *
    kappa2 *
    t *
    (
      (
        -24.0 +
        128.0 * rho2 +
        9.0 * delta * rho * t -
        144.0 * delta * rho3 * t -
        4.0 *
        ekt *
        (6.0 - 8.0 * rho2 - 9.0 * delta * rho * t + 6.0 * delta * rho3 * t) +
        e2kt *
        (48.0 - 160.0 * rho2 - 9.0 * delta * rho * t + 24.0 * delta * rho3 * t)
      ) *
      theta3 -
      (
        -72.0 +
        320.0 * rho2 +
        27.0 * delta * rho * t -
        360.0 * delta * rho3 * t -
        ekt * rho * (160.0 * rho - 81.0 * delta * t + 348.0 * delta * rho2 * t) +
        2.0 *
        e2kt *
        (36.0 - 80.0 * rho2 - 3.0 * delta * rho * t + 6.0 * delta * rho3 * t)
      ) *
      theta2 *
      y -
      2.0 *
      (
        32.0 -
        128.0 * rho2 +
        12.0 * e2kt * (-1.0 + 2.0 * rho2) -
        15.0 * delta * rho * t +
        144.0 * delta * rho3 * t +
        2.0 *
        ekt *
        (-10.0 + 52.0 * rho2 - 13.0 * delta * rho * t + 58.0 * delta * rho3 * t)
      ) *
      theta *
      y2 +
      4.0 *
      (
        4.0 -
        16.0 * rho2 -
        3.0 * delta * rho * t +
        18.0 * delta * rho3 * t +
        ekt *
        (-4.0 + 16.0 * rho2 - 2.0 * delta * rho * t + 11.0 * delta * rho3 * t)
      ) *
      y3
    ) -
    4.0 *
    e2kt *
    @core_math.pow(kappa, 4.0) *
    @core_math.pow(t, 3.0) *
    theta *
    (
      2.0 * e2kt * (-1.0 + 2.0 * rho2) * theta2 +
      rho2 * (4.0 + 13.0 * delta * rho * t) * @core_math.pow(theta - y, 2.0) +
      ekt *
      (
        (-4.0 + 16.0 * rho2 - 2.0 * delta * rho * t + 9.0 * delta * rho3 * t) *
        theta2 +
        (4.0 - 32.0 * rho2 + 2.0 * delta * rho * t - 19.0 * delta * rho3 * t) *
        theta *
        y +
        4.0 * rho2 * (2.0 + delta * rho * t) * y2
      )
    ) -
    2.0 *
    ekt *
    @core_math.pow(kappa, 3.0) *
    @core_math.pow(t, 2.0) *
    (
      -4.0 *
      rho2 *
      (-4.0 + 3.0 * delta * rho * t) *
      @core_math.pow(theta - y, 3.0) +
      e3kt *
      theta2 *
      (
        (18.0 - 40.0 * rho2 - delta * rho * t + 2.0 * delta * rho3 * t) * theta +
        12.0 * (-1.0 + 2.0 * rho2) * y
      ) +
      2.0 *
      ekt *
      (
        (-9.0 + 36.0 * rho2 + 19.0 * delta * rho3 * t) * theta3 +
        2.0 * (9.0 - 30.0 * rho2 + 7.0 * delta * rho3 * t) * theta2 * y +
        (-8.0 + 20.0 * rho2 + delta * rho * t - 46.0 * delta * rho3 * t) *
        theta *
        y2 +
        rho2 * (4.0 + 13.0 * delta * rho * t) * y3
      ) +
      e2kt *
      (
        8.0 * theta * y * (-3.0 * theta + 2.0 * y) +
        delta * rho * t * theta * (7.0 * theta2 - 23.0 * theta * y + 8.0 * y2) -
        8.0 * rho2 * (6.0 * theta3 - 18.0 * theta2 * y + 11.0 * theta * y2 - y3) +
        4.0 *
        delta *
        rho3 *
        t *
        (-13.0 * theta3 + 31.0 * theta2 * y - 14.0 * theta * y2 + y3)
      )
    )
  ) /
  (
    64.0 *
    kappa2 *
    t *
    Double::sqrt(average_variance) *
    @core_math.pow(scaled_variance, 4.0)
  )
}

///|
fn HestonExpansionTerms::lpp3_z3(self : Self) -> Double {
  let {
    t,
    kappa,
    theta,
    delta,
    y,
    rho,
    ekt,
    e2kt,
    e3kt,
    e4kt,
    average_variance,
    scaled_variance,
    ..
  } = self
  let rho2 = @core_math.pow(rho, 2)
  let kappa2 = @core_math.pow(kappa, 2)
  let kappa3 = @core_math.pow(kappa, 3)
  let kappa4 = @core_math.pow(kappa, 4)
  let kappa5 = @core_math.pow(kappa, 5)
  let t2 = @core_math.pow(t, 2)
  let t3 = @core_math.pow(t, 3)
  let t4 = @core_math.pow(t, 4)
  let t5 = @core_math.pow(t, 5)
  @core_math.pow(delta, 3.0) *
  ekt *
  rho *
  (
    (
      -15.0 * (2.0 + kappa * t) +
      3.0 *
      e4kt *
      (
        50.0 -
        79.0 * kappa * t +
        35.0 * kappa2 * t2 -
        6.0 * kappa3 * t3 +
        8.0 *
        rho2 *
        (-18.0 + 15.0 * kappa * t - 6.0 * kappa2 * t2 + kappa3 * t3)
      ) +
      ekt *
      (
        -3.0 * (20.0 + 86.0 * kappa * t + 29.0 * kappa2 * t2) +
        rho2 *
        (432.0 + 936.0 * kappa * t + 552.0 * kappa2 * t2 + 92.0 * kappa3 * t3)
      ) +
      e2kt *
      (
        360.0 +
        324.0 * kappa * t -
        261.0 * kappa2 * t2 -
        48.0 * kappa3 * t3 -
        4.0 *
        rho2 *
        (
          324.0 +
          378.0 * kappa * t -
          12.0 * kappa2 * t2 -
          2.0 * kappa3 * t3 +
          23.0 * kappa4 * t4
        )
      ) +
      e3kt *
      (
        3.0 *
        (
          -140.0 +
          62.0 * kappa * t +
          81.0 * kappa2 * t2 -
          38.0 * kappa3 * t3 +
          8.0 * kappa4 * t4
        ) +
        4.0 *
        rho2 *
        (
          324.0 +
          54.0 * kappa * t -
          114.0 * kappa2 * t2 +
          77.0 * kappa3 * t3 -
          19.0 * kappa4 * t4 +
          2.0 * kappa5 * t5
        )
      )
    ) *
    @core_math.pow(theta, 3.0) +
    (
      15.0 * (7.0 + 4.0 * kappa * t) +
      3.0 *
      e4kt *
      (
        -79.0 +
        70.0 * kappa * t -
        18.0 * kappa2 * t2 +
        24.0 * rho2 * (5.0 - 4.0 * kappa * t + kappa2 * t2)
      ) -
      3.0 *
      ekt *
      (
        26.0 -
        200.0 * kappa * t -
        87.0 * kappa2 * t2 +
        4.0 *
        rho2 *
        (30.0 + 142.0 * kappa * t + 115.0 * kappa2 * t2 + 23.0 * kappa3 * t3)
      ) +
      2.0 *
      e2kt *
      (
        3.0 *
        (-66.0 - 195.0 * kappa * t + 63.0 * kappa2 * t2 + 16.0 * kappa3 * t3) +
        4.0 *
        rho2 *
        (
          135.0 +
          390.0 * kappa * t -
          9.0 * kappa2 * t2 -
          48.0 * kappa3 * t3 +
          23.0 * kappa4 * t4
        )
      ) +
      e3kt *
      (
        606.0 +
        300.0 * kappa * t -
        585.0 * kappa2 * t2 +
        210.0 * kappa3 * t3 -
        24.0 * kappa4 * t4 -
        4.0 *
        rho2 *
        (
          270.0 +
          282.0 * kappa * t -
          345.0 * kappa2 * t2 +
          153.0 * kappa3 * t3 -
          29.0 * kappa4 * t4 +
          2.0 * kappa5 * t5
        )
      )
    ) *
    @core_math.pow(theta, 2.0) *
    y +
    (
      -93.0 -
      75.0 * kappa * t +
      3.0 * e4kt * (35.0 - 18.0 * kappa * t + 24.0 * rho2 * (-2.0 + kappa * t)) +
      3.0 *
      ekt *
      (
        58.0 -
        123.0 * kappa * t -
        86.0 * kappa2 * t2 +
        4.0 *
        rho2 *
        (12.0 + 80.0 * kappa * t + 92.0 * kappa2 * t2 + 23.0 * kappa3 * t3)
      ) +
      e3kt *
      (
        -3.0 *
        (74.0 + 137.0 * kappa * t - 100.0 * kappa2 * t2 + 16.0 * kappa3 * t3) -
        16.0 *
        rho2 *
        (
          -27.0 -
          51.0 * kappa * t +
          45.0 * kappa2 * t2 -
          12.0 * kappa3 * t3 +
          kappa4 * t4
        )
      ) +
      e2kt *
      (
        36.0 +
        909.0 * kappa * t -
        42.0 * kappa2 * t2 -
        60.0 * kappa3 * t3 -
        4.0 *
        rho2 *
        (
          108.0 +
          462.0 * kappa * t +
          96.0 * kappa2 * t2 -
          117.0 * kappa3 * t3 +
          23.0 * kappa4 * t4
        )
      )
    ) *
    theta *
    @core_math.pow(y, 2.0) +
    2.0 *
    (
      9.0 +
      3.0 * e4kt * (-3.0 + 4.0 * rho2) +
      15.0 * kappa * t +
      e2kt *
      (
        -3.0 * kappa * t * (33.0 + 10.0 * kappa * t) +
        rho2 *
        (36.0 + 192.0 * kappa * t + 96.0 * kappa2 * t2 - 46.0 * kappa3 * t3)
      ) +
      e3kt *
      (
        18.0 +
        57.0 * kappa * t -
        12.0 * kappa2 * t2 -
        2.0 *
        rho2 *
        (18.0 + 48.0 * kappa * t - 21.0 * kappa2 * t2 + 2.0 * kappa3 * t3)
      ) +
      ekt *
      (
        3.0 * (-6.0 + 9.0 * kappa * t + 14.0 * kappa2 * t2) -
        2.0 *
        rho2 *
        (6.0 + 48.0 * kappa * t + 69.0 * kappa2 * t2 + 23.0 * kappa3 * t3)
      )
    ) *
    @core_math.pow(y, 3.0)
  ) /
  (
    96.0 *
    kappa *
    t *
    Double::sqrt(average_variance) *
    @core_math.pow(scaled_variance, 5.0)
  )
}
