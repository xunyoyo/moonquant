// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticcevengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/analyticcevengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// CEV model calculator with an absorbing boundary at zero.
pub struct CEVCalculator {
  priv f0 : Double
  priv alpha : Double
  priv beta : Double
  priv delta : Double
  priv x0 : Double
}

///|
pub fn CEVCalculator::new(
  f0 : Double,
  alpha : Double,
  beta : Double,
) -> CEVCalculator {
  let delta = (1.0 - 2.0 * beta) / (1.0 - beta)
  let x0 = cev_x(f0, alpha, beta)
  { f0, alpha, beta, delta, x0, }
}

///|
pub fn CEVCalculator::f0(self : CEVCalculator) -> Double {
  self.f0
}

///|
pub fn CEVCalculator::alpha(self : CEVCalculator) -> Double {
  self.alpha
}

///|
pub fn CEVCalculator::beta(self : CEVCalculator) -> Double {
  self.beta
}

///|
pub fn CEVCalculator::value(
  self : CEVCalculator,
  option_type : @valuation.OptionType,
  strike : Double,
  t : Double,
) -> Double raise {
  let k_tilde = cev_x(strike, self.alpha, self.beta)
  let cdf = fn(df : Double, ncp : Double, x : Double) raise {
    @distributions.NonCentralCumulativeChiSquareDistribution::new(df, ncp).evaluate(
      x,
    ) catch {
      _ => @base.ql_fail("non-central chi-square evaluation failed")
    }
  }
  match option_type {
    Call =>
      if self.delta < 2.0 {
        self.f0 * (1.0 - cdf(4.0 - self.delta, self.x0 / t, k_tilde / t)) -
        strike * cdf(2.0 - self.delta, k_tilde / t, self.x0 / t)
      } else {
        let g = @distributions.CumulativeGammaDistribution::new(
          0.5 * self.delta - 1.0,
        ).evaluate(self.x0 / (2.0 * t))
        self.f0 * (g - cdf(self.delta - 2.0, self.x0 / t, k_tilde / t)) -
        strike * cdf(self.delta, k_tilde / t, self.x0 / t)
      }
    Put =>
      if self.delta < 2.0 {
        -self.f0 * cdf(4.0 - self.delta, self.x0 / t, k_tilde / t) +
        strike * (1.0 - cdf(2.0 - self.delta, k_tilde / t, self.x0 / t))
      } else {
        -self.f0 * cdf(self.delta - 2.0, self.x0 / t, k_tilde / t) +
        strike * (1.0 - cdf(self.delta, self.x0 / t, k_tilde / t))
      }
  }
}

///|
fn cev_x(f : Double, alpha : Double, beta : Double) -> Double {
  @math.pow(f, 2.0 * (1.0 - beta)) /
  (alpha * (1.0 - beta) * (alpha * (1.0 - beta)))
}

///|
pub struct AnalyticCEVEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv calculator : CEVCalculator
  priv discount_curve : &@yield.YieldTermStructure
}

///|
pub fn AnalyticCEVEngine::new(
  f0 : Double,
  alpha : Double,
  beta : Double,
  discount_curve : &@yield.YieldTermStructure,
) -> AnalyticCEVEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(discount_curve),
  )
  { engine, calculator: CEVCalculator::new(f0, alpha, beta), discount_curve, }
}

///|
pub fn AnalyticCEVEngine::calculate(self : AnalyticCEVEngine) -> Unit raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.engine)
  let results = @valuation.GenericEngine::get_results(self.engine)
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(exercise.type_() == European, "not an European option")
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_striked_type_payoff(payoff)
    None => None
  }
  let payoff = match payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("non-striked payoff given")
  }
  let expiry = exercise.last_date()
  let price = self.calculator.value(
      @instruments.TypePayoff::option_type(payoff),
      payoff.strike(),
      @curvebase.TermStructure::time_from_reference(self.discount_curve, expiry),
    ) *
    self.discount_curve.discount(expiry)
  results.instrument_results.set_values(value=price)
}

///|
pub impl @observe.Observable for AnalyticCEVEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCEVEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCEVEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for AnalyticCEVEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticCEVEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
