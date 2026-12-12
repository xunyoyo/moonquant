// Ported from QuantLib v1.44 ql/pricingengines/vanilla/coshestonengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/coshestonengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2017 Klaus Spanderen
// Copyright (C) 2022 Ignacio Anguita

///|
pub struct COSHestonEngine {
  priv base : @framework.GenericModelEngine[
    @equity.HestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv l : Double
  priv n : Int32
  priv mut kappa : Double
  priv mut theta : Double
  priv mut sigma : Double
  priv mut rho : Double
  priv mut v0 : Double
}

///|
pub fn COSHestonEngine::new(
  model : @equity.HestonModel,
  l~ : Double = 16.0,
  n~ : Int32 = 200,
) -> Self raise @base.QlError {
  {
    base: @framework.GenericModelEngine::from_model(
      @valuation.OptionArguments::new(),
      @instruments.OneAssetOptionResults::new(),
      model,
    ),
    l,
    n,
    kappa: @base.ql_wrap(fn() raise { model.kappa() }),
    theta: @base.ql_wrap(fn() raise { model.theta() }),
    sigma: @base.ql_wrap(fn() raise { model.sigma() }),
    rho: @base.ql_wrap(fn() raise { model.rho() }),
    v0: @base.ql_wrap(fn() raise { model.v0() }),
  }
}

///|
pub fn COSHestonEngine::update(self : Self) -> Unit raise @base.QlError {
  self.refresh_parameters()
  self.base.update()
}

///|
fn COSHestonEngine::refresh_parameters(self : Self) -> Unit raise @base.QlError {
  let model = self.base.model().get()
  self.kappa = @base.ql_wrap(fn() raise { model.kappa() })
  self.theta = @base.ql_wrap(fn() raise { model.theta() })
  self.sigma = @base.ql_wrap(fn() raise { model.sigma() })
  self.rho = @base.ql_wrap(fn() raise { model.rho() })
  self.v0 = @base.ql_wrap(fn() raise { model.v0() })
}

///|
pub fn COSHestonEngine::chF(
  self : Self,
  u : Double,
  t : Double,
) -> @complex.Complex {
  let sigma2 = self.sigma * self.sigma
  let g = @complex.Complex::new(self.kappa, imag=-self.rho * self.sigma * u)
  let d = (g * g + @complex.Complex::new(u * u, imag=u).mul_real(sigma2)).sqrt()
  let big_g = (g - d) / (g + d)
  let e = @complex.Complex::new(-d.real() * t, imag=-d.imag() * t).exp()
  let first = (cosexp_fraction(e, big_g) * (g - d)).mul_real(self.v0 / sigma2)
  let ratio = (@complex.Complex::new(1.0) - big_g * e) /
    (@complex.Complex::new(1.0) - big_g)
  let second = ((g - d).mul_real(t) - ratio.log().mul_real(2.0)).mul_real(
    self.kappa * self.theta / sigma2,
  )
  (first + second).exp()
}

///|
fn cosexp_fraction(
  e : @complex.Complex,
  big_g : @complex.Complex,
) -> @complex.Complex {
  let one_minus_e = @complex.Complex::new(1.0) - e
  one_minus_e / (@complex.Complex::new(1.0) - big_g * e)
}

///|
fn COSHestonEngine::muT(self : Self, t : Double) -> Double raise @base.QlError {
  let process = self.base.model().get().process()
  let dividend = @heston.HestonProcess::dividend_yield(process).get()
  let risk_free = @heston.HestonProcess::risk_free_rate(process).get()
  @core_math.ln(
    @yield.YieldTermStructure::discount_time(dividend, t) /
    @yield.YieldTermStructure::discount_time(risk_free, t),
  )
}

///|
pub fn COSHestonEngine::c1(self : Self, t : Double) -> Double {
  (
    -self.theta +
    @core_math.exp(self.kappa * t) *
    (self.theta - self.kappa * t * self.theta - self.v0) +
    self.v0
  ) /
  (2.0 * @core_math.exp(self.kappa * t) * self.kappa)
}

///|
pub fn COSHestonEngine::c2(self : Self, t : Double) -> Double {
  let sigma2 = self.sigma * self.sigma
  let kappa2 = self.kappa * self.kappa
  let kappa3 = kappa2 * self.kappa
  (
    sigma2 * (self.theta - 2.0 * self.v0) +
    @core_math.exp(2.0 * self.kappa * t) *
    (
      8.0 * kappa3 * t * self.theta -
      8.0 *
      kappa2 *
      (self.theta + self.rho * self.sigma * t * self.theta - self.v0) +
      sigma2 * (-5.0 * self.theta + 2.0 * self.v0) +
      2.0 *
      self.kappa *
      self.sigma *
      (
        8.0 * self.rho * self.theta +
        self.sigma * t * self.theta -
        4.0 * self.rho * self.v0
      )
    ) +
    4.0 *
    @core_math.exp(self.kappa * t) *
    (
      sigma2 * self.theta -
      2.0 * kappa2 * (-1.0 + self.rho * self.sigma * t) * (self.theta - self.v0) +
      self.kappa *
      self.sigma *
      (
        self.sigma * t * (self.theta - self.v0) +
        2.0 * self.rho * (-2.0 * self.theta + self.v0)
      )
    )
  ) /
  (8.0 * @core_math.exp(2.0 * self.kappa * t) * kappa3)
}

///|
pub fn COSHestonEngine::c3(self : Self, t : Double) -> Double {
  let sigma2 = self.sigma * self.sigma
  let sigma3 = sigma2 * self.sigma
  let kappa2 = self.kappa * self.kappa
  let kappa3 = kappa2 * self.kappa
  let kappa4 = kappa3 * self.kappa
  let rho2 = self.rho * self.rho
  -(self.sigma *
  (
    sigma3 * (self.theta - 3.0 * self.v0) +
    @core_math.exp(3.0 * self.kappa * t) *
    (
      2.0 *
      (
        -11.0 * sigma3 -
        24.0 * kappa4 * self.rho * t +
        3.0 * self.kappa * sigma2 * (20.0 * self.rho + self.sigma * t) -
        6.0 *
        kappa2 *
        self.sigma *
        (5.0 + 3.0 * self.rho * (4.0 * self.rho + self.sigma * t)) +
        12.0 *
        kappa3 *
        (self.sigma * t + 2.0 * self.rho * (2.0 + self.rho * self.sigma * t))
      ) *
      self.theta -
      6.0 *
      (2.0 * self.kappa * self.rho - self.sigma) *
      (4.0 * kappa2 - 4.0 * self.kappa * self.rho * self.sigma + sigma2) *
      self.v0
    ) +
    6.0 *
    @core_math.exp(self.kappa * t) *
    self.sigma *
    (
      -2.0 *
      kappa2 *
      (-1.0 + self.rho * self.sigma * t) *
      (self.theta - 2.0 * self.v0) +
      sigma2 * (self.theta - self.v0) +
      self.kappa *
      self.sigma *
      (
        -4.0 * self.rho * self.theta +
        self.sigma * t * self.theta +
        6.0 * self.rho * self.v0 -
        2.0 * self.sigma * t * self.v0
      )
    ) +
    3.0 *
    @core_math.exp(2.0 * self.kappa * t) *
    (
      2.0 *
      self.kappa *
      sigma2 *
      (
        -16.0 * self.rho * self.theta +
        self.sigma * t * (3.0 * self.theta - self.v0)
      ) +
      8.0 *
      kappa4 *
      self.rho *
      t *
      (-2.0 + self.rho * self.sigma * t) *
      (self.theta - self.v0) +
      sigma3 * (5.0 * self.theta + self.v0) +
      8.0 *
      kappa3 *
      (
        -(self.rho * (4.0 + sigma2 * t * t) * self.theta) +
        2.0 * self.sigma * t * (self.theta - self.v0) +
        2.0 * rho2 * self.sigma * t * (2.0 * self.theta - self.v0) +
        self.rho * (2.0 + sigma2 * t * t) * self.v0
      ) +
      2.0 *
      kappa2 *
      self.sigma *
      (
        (8.0 + 24.0 * rho2 - 16.0 * self.rho * self.sigma * t + sigma2 * t * t) *
        self.theta -
        (8.0 * rho2 - 8.0 * self.rho * self.sigma * t + sigma2 * t * t) *
        self.v0
      )
    )
  )) /
  (16.0 * @core_math.exp(3.0 * self.kappa * t) * self.kappa * kappa4)
}

///|
pub fn COSHestonEngine::c4(self : Self, t : Double) -> Double {
  // The fourth cumulant expression follows the expanded QuantLib v1.44 formula.
  // Keep intermediate powers named to mirror the source and its operation order.
  let sigma2 = self.sigma * self.sigma
  let sigma3 = sigma2 * self.sigma
  let sigma4 = sigma2 * sigma2
  let kappa2 = self.kappa * self.kappa
  let kappa3 = kappa2 * self.kappa
  let kappa4 = kappa2 * kappa2
  let kappa5 = kappa2 * kappa3
  let kappa6 = kappa3 * kappa3
  let kappa7 = kappa4 * kappa3
  let rho2 = self.rho * self.rho
  let rho3 = rho2 * self.rho
  let t2 = t * t
  let t3 = t2 * t
  sigma2 *
  (
    3.0 * sigma4 * (self.theta - 4.0 * self.v0) +
    3.0 *
    @core_math.exp(4.0 * self.kappa * t) *
    (
      (
        -93.0 * sigma4 +
        64.0 * kappa5 * (t + 4.0 * rho2 * t) +
        4.0 * self.kappa * sigma3 * (176.0 * self.rho + 5.0 * self.sigma * t) -
        32.0 *
        kappa2 *
        sigma2 *
        (11.0 + 50.0 * rho2 + 5.0 * self.rho * self.sigma * t) +
        32.0 *
        kappa3 *
        self.sigma *
        (
          3.0 * self.sigma * t +
          4.0 * self.rho * (10.0 + 8.0 * rho2 + 3.0 * self.rho * self.sigma * t)
        ) -
        32.0 *
        kappa4 *
        (
          5.0 +
          4.0 *
          self.rho *
          (6.0 * self.rho + (3.0 + 2.0 * rho2) * self.sigma * t)
        )
      ) *
      self.theta +
      4.0 *
      (4.0 * kappa2 - 4.0 * self.kappa * self.rho * self.sigma + sigma2) *
      (
        4.0 * kappa2 * (1.0 + 4.0 * rho2) -
        20.0 * self.kappa * self.rho * self.sigma +
        5.0 * sigma2
      ) *
      self.v0
    ) +
    24.0 *
    @core_math.exp(self.kappa * t) *
    sigma2 *
    (
      -2.0 *
      kappa2 *
      (-1.0 + self.rho * self.sigma * t) *
      (self.theta - 3.0 * self.v0) +
      sigma2 * (self.theta - 2.0 * self.v0) +
      self.kappa *
      self.sigma *
      (
        -4.0 * self.rho * self.theta +
        self.sigma * t * self.theta +
        10.0 * self.rho * self.v0 -
        3.0 * self.sigma * t * self.v0
      )
    ) +
    12.0 *
    @core_math.exp(2.0 * self.kappa * t) *
    (
      sigma4 * (7.0 * self.theta - 4.0 * self.v0) +
      8.0 *
      kappa4 *
      (
        1.0 +
        2.0 * self.rho * self.sigma * t * (-2.0 + self.rho * self.sigma * t)
      ) *
      (self.theta - 2.0 * self.v0) +
      2.0 *
      self.kappa *
      sigma3 *
      (
        -24.0 * self.rho * self.theta +
        5.0 * self.sigma * t * self.theta +
        20.0 * self.rho * self.v0 -
        6.0 * self.sigma * t * self.v0
      ) +
      4.0 *
      kappa2 *
      sigma2 *
      (
        (6.0 + 20.0 * rho2 - 14.0 * self.rho * self.sigma * t + sigma2 * t2) *
        self.theta -
        2.0 *
        (3.0 + 12.0 * rho2 - 10.0 * self.rho * self.sigma * t + sigma2 * t2) *
        self.v0
      ) +
      8.0 *
      kappa3 *
      self.sigma *
      (
        (
          3.0 * self.sigma * t +
          2.0 *
          self.rho *
          (-4.0 + self.sigma * t * (4.0 * self.rho - self.sigma * t))
        ) *
        self.theta +
        2.0 *
        (
          -3.0 * self.sigma * t +
          2.0 *
          self.rho *
          (3.0 + self.sigma * t * (-3.0 * self.rho + self.sigma * t))
        ) *
        self.v0
      )
    ) -
    8.0 *
    @core_math.exp(3.0 * self.kappa * t) *
    (
      16.0 *
      kappa6 *
      rho2 *
      t2 *
      (-3.0 + self.rho * self.sigma * t) *
      (self.theta - self.v0) -
      3.0 * sigma4 * (7.0 * self.theta + 2.0 * self.v0) +
      2.0 *
      kappa3 *
      self.sigma *
      (
        (
          192.0 * (self.rho + rho3) -
          6.0 * (9.0 + 40.0 * rho2) * self.sigma * t +
          42.0 * self.rho * sigma2 * t2 -
          sigma3 * t3
        ) *
        self.theta +
        (
          -48.0 * rho3 +
          18.0 * (1.0 + 4.0 * rho2) * self.sigma * t -
          24.0 * self.rho * sigma2 * t2 +
          sigma3 * t3
        ) *
        self.v0
      ) +
      12.0 *
      kappa4 *
      (
        (
          -4.0 -
          24.0 * rho2 +
          8.0 * self.rho * (4.0 + 3.0 * rho2) * self.sigma * t -
          (3.0 + 14.0 * rho2) * sigma2 * t2 +
          self.rho * sigma3 * t3
        ) *
        self.theta +
        (
          8.0 * rho2 -
          8.0 * self.rho * (2.0 + rho2) * self.sigma * t +
          (3.0 + 8.0 * rho2) * sigma2 * t2 -
          self.rho * sigma3 * t3
        ) *
        self.v0
      ) -
      6.0 *
      kappa2 *
      sigma2 *
      (
        (
          15.0 +
          80.0 * rho2 -
          35.0 * self.rho * self.sigma * t +
          2.0 * sigma2 * t2
        ) *
        self.theta +
        (3.0 + self.sigma * t * (7.0 * self.rho - self.sigma * t)) * self.v0
      ) +
      24.0 *
      kappa5 *
      t *
      (
        (
          -2.0 +
          self.rho *
          (
            4.0 * self.sigma * t +
            self.rho *
            (-8.0 + self.sigma * t * (4.0 * self.rho - self.sigma * t))
          )
        ) *
        self.theta +
        (
          2.0 +
          self.rho *
          (
            -4.0 * self.sigma * t +
            self.rho *
            (4.0 + self.sigma * t * (-2.0 * self.rho + self.sigma * t))
          )
        ) *
        self.v0
      ) +
      3.0 *
      self.kappa *
      sigma3 *
      (
        self.sigma * t * (-9.0 * self.theta + self.v0) +
        10.0 * self.rho * (6.0 * self.theta + self.v0)
      )
    )
  ) /
  (64.0 * @core_math.exp(4.0 * self.kappa * t) * kappa7)
}

///|
pub fn COSHestonEngine::mu(self : Self, t : Double) -> Double {
  self.c1(t)
}

///|
#alias("var")
pub fn COSHestonEngine::variance(self : Self, t : Double) -> Double {
  self.c2(t)
}

///|
pub fn COSHestonEngine::skew(self : Self, t : Double) -> Double {
  self.c3(t) / @core_math.pow(self.c2(t), 1.5)
}

///|
pub fn COSHestonEngine::kurtosis(self : Self, t : Double) -> Double {
  self.c4(t) / (self.c2(t) * self.c2(t))
}

///|
pub fn COSHestonEngine::calculate(self : Self) -> Unit raise {
  self.refresh_parameters()
  let arguments = self.base.get_arguments()
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European option",
  )
  guard arguments.payoff is Some(raw) &&
    @instruments.as_plain_vanilla_payoff(raw) is Some(payoff) else {
    @base.ql_require(false, "non plain vanilla payoff given")
    return
  }
  let process = self.base.model().get().process()
  let maturity_date = exercise.last_date()
  let maturity = @processes.StochasticProcess::time(process, maturity_date)
  let cum1 = self.c1(maturity)
  let w = self.c2(maturity).abs().sqrt()
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let spot = @heston.HestonProcess::s0(process).get().value()
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let risk_free = @heston.HestonProcess::risk_free_rate(process).get()
  let dividend = @heston.HestonProcess::dividend_yield(process).get()
  let df = @yield.YieldTermStructure::discount(risk_free, maturity_date)
  let qf = @yield.YieldTermStructure::discount(dividend, maturity_date)
  let forward = spot * qf / df
  let x = @core_math.ln(forward / strike)
  let a = x + cum1 - self.l * w
  let b = x + cum1 + self.l * w
  let value = if x >= b / 2.0 || x <= a / 2.0 {
    match @instruments.TypePayoff::option_type(payoff) {
      @valuation.Put => (-spot * qf + strike * df).max(0.0)
      @valuation.Call => (spot * qf - strike * df).max(0.0)
    }
  } else {
    let d = 1.0 / (b - a)
    let exp_a = @core_math.exp(a)
    let mut sum = self.chF(0.0, maturity).real() * (exp_a - 1.0 - a) * d
    for i in 1..<self.n {
      let r = i.to_double() * @base.M_PI * d
      let u_n = 2.0 *
        d *
        (
          1.0 /
          (1.0 + r * r) *
          (exp_a + r * @core_math.sin(r * a) - @core_math.cos(r * a)) -
          1.0 / r * @core_math.sin(r * a)
        )
      let phase = @complex.Complex::new(0.0, imag=r * (x - a)).exp()
      sum += u_n * (self.chF(r, maturity) * phase).real()
    }
    match @instruments.TypePayoff::option_type(payoff) {
      @valuation.Put => strike * df * sum
      @valuation.Call => spot * qf - strike * df * (1.0 - sum)
    }
  }
  self.base.get_results().instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for COSHestonEngine with fn node(self) {
  @observe.Observable::node(self.base)
}

///|
pub impl @valuation.AbstractPricingEngine for COSHestonEngine with fn reset(
  self,
) {
  self.base.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for COSHestonEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for COSHestonEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @instruments.OneAssetOptionEngine for COSHestonEngine with fn core(
  self,
) {
  self.base.engine()
}
