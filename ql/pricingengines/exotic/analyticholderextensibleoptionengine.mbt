// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticholderextensibleoptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticholderextensibleoptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
/// Analytic engine for holder-extensible options using Haug's formulas.
pub struct AnalyticHolderExtensibleOptionEngine {
  priv engine : @valuation.GenericEngine[
    @options.HolderExtensibleOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticHolderExtensibleOptionEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.HolderExtensibleOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for AnalyticHolderExtensibleOptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHolderExtensibleOptionEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @options.HolderExtensibleOptionEngine for AnalyticHolderExtensibleOptionEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticHolderExtensibleOptionEngine with fn calculate(
  self,
) raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let rate = self.risk_free_rate()
  let carry = rate - self.dividend_yield()
  let payoff = self.plain_payoff()
  let strike1 = @instruments.StrikedTypePayoff::strike(payoff)
  let strike2 = self.second_strike()
  let time2 = self.second_expiry_time()
  let time1 = self.first_expiry_time()
  let premium = self.premium()
  let z1 = self.z1()
  let z2 = self.z2()
  let rho = (time1 / time2).sqrt()
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let vol = self.volatility()
  let growth = self.dividend_discount(time1)
  let discount = self.risk_free_discount(time1)
  let y1 = self.y1(option_type)
  let y2 = self.y2(option_type)
  let std_dev1 = vol * time1.sqrt()
  let std_dev2 = vol * time2.sqrt()
  let vanilla = @formulas.BlackScholesCalculator::new(
    option_type, strike1, spot, growth, std_dev1, discount,
  ).value()
  let bivariate = @integrals.BivariateCumulativeNormalDistributionDr78::new(rho)
  let normal = @distributions.CumulativeNormalDistribution::new()
  let result = match option_type {
    @valuation.Call =>
      vanilla +
      spot *
      @math.exp((carry - rate) * time2) *
      holder_m2(bivariate, y1, y2, @double.neg_infinity, z1) -
      strike2 *
      @math.exp(-rate * time2) *
      holder_m2(
        bivariate,
        y1 - std_dev1,
        y2 - std_dev1,
        @double.neg_infinity,
        z1 - std_dev2,
      ) -
      spot * @math.exp((carry - rate) * time1) * holder_n2(normal, y1, z2) +
      strike1 *
      @math.exp(-rate * time1) *
      holder_n2(normal, y1 - std_dev1, z2 - std_dev1) -
      premium *
      @math.exp(-rate * time1) *
      holder_n2(normal, y1 - std_dev1, y2 - std_dev1)
    @valuation.Put =>
      vanilla -
      spot *
      @math.exp((carry - rate) * time2) *
      holder_m2(bivariate, y1, y2, @double.neg_infinity, -z1) +
      strike2 *
      @math.exp(-rate * time2) *
      holder_m2(
        bivariate,
        y1 - std_dev1,
        y2 - std_dev1,
        @double.neg_infinity,
        -z1 + std_dev2,
      ) +
      spot * @math.exp((carry - rate) * time1) * holder_n2(normal, z2, y2) -
      strike1 *
      @math.exp(-rate * time1) *
      holder_n2(normal, z2 - std_dev1, y2 - std_dev1) -
      premium *
      @math.exp(-rate * time1) *
      holder_n2(normal, y1 - std_dev1, y2 - std_dev1)
  }
  self.engine.get_results().instrument_results.set_values(value=result)
}

///|
fn AnalyticHolderExtensibleOptionEngine::plain_payoff(
  self : Self,
) -> @instruments.PlainVanillaPayoff raise @base.QlError {
  let payoff = match self.engine.get_arguments().payoff {
    Some(payoff) => @instruments.as_plain_vanilla_payoff(payoff)
    None => None
  }
  @base.ql_require(payoff is Some(_), "non-plain payoff given")
  payoff.unwrap()
}

///|
fn AnalyticHolderExtensibleOptionEngine::first_expiry_time(
  self : Self,
) -> Double raise @base.QlError {
  guard self.engine.get_arguments().exercise is Some(exercise) else {
    // D0317: Map the null exercise dereference in firstExpiryTime to QlError.
    @base.ql_fail("first expiry time: no exercise given")
  }
  @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(exercise),
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::second_expiry_time(
  self : Self,
) -> Double raise @base.QlError {
  guard self.engine.get_arguments().second_expiry_date is Some(date) else {
    @base.ql_fail("no extending date given")
  }
  @processes.StochasticProcess1D::time(self.process, date)
}

///|
fn AnalyticHolderExtensibleOptionEngine::second_strike(
  self : Self,
) -> Double raise @base.QlError {
  guard self.engine.get_arguments().second_strike is Some(strike) else {
    @base.ql_fail("no second strike given")
  }
  strike
}

///|
fn AnalyticHolderExtensibleOptionEngine::premium(
  self : Self,
) -> Double raise @base.QlError {
  guard self.engine.get_arguments().premium is Some(premium) else {
    @base.ql_fail("no premium given")
  }
  premium
}

///|
fn AnalyticHolderExtensibleOptionEngine::volatility(
  self : Self,
) -> Double raise @base.QlError {
  let time = self.first_expiry_time()
  let strike = @instruments.StrikedTypePayoff::strike(self.plain_payoff())
  @equityfx.BlackVolTermStructure::black_vol_time(
    self.process.black_volatility().get(),
    time,
    strike,
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::risk_free_rate(
  self : Self,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::zero_rate(
    self.process.risk_free_rate().get(),
    self.first_expiry_time(),
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
}

///|
fn AnalyticHolderExtensibleOptionEngine::dividend_yield(
  self : Self,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::zero_rate(
    self.process.dividend_yield().get(),
    self.first_expiry_time(),
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
}

///|
fn AnalyticHolderExtensibleOptionEngine::risk_free_discount(
  self : Self,
  time : Double,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    time,
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::dividend_discount(
  self : Self,
  time : Double,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::discount_time(
    self.process.dividend_yield().get(),
    time,
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::bs_calculator(
  self : Self,
  spot : Double,
  option_type : @valuation.OptionType,
) -> @formulas.BlackScholesCalculator raise {
  let strike = self.second_strike()
  let time = self.second_expiry_time() - self.first_expiry_time()
  let std_dev = self.volatility() * time.sqrt()
  let growth = self.dividend_discount(time)
  let discount = self.risk_free_discount(time)
  @formulas.BlackScholesCalculator::new(
    option_type, strike, spot, growth, std_dev, discount,
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::extension_boundary(
  self : Self,
  initial_spot : Double,
  option_type : @valuation.OptionType,
  residual : (Double, Double, Double) -> (Double, Double),
) -> Double raise {
  for spot = initial_spot {
    let calculator = self.bs_calculator(spot, option_type)
    let (value, derivative) = residual(
      spot,
      calculator.value(),
      calculator.delta(),
    )
    if value.abs() > 0.001 {
      continue spot - value / derivative
    }
    break spot
  }
}

///|
fn AnalyticHolderExtensibleOptionEngine::i1_call(self : Self) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let premium = self.premium()
  if premium == 0.0 {
    return 0.0
  }
  self.extension_boundary(spot, @valuation.Call, fn(_, value, delta) {
    (value - premium, delta)
  })
}

///|
fn AnalyticHolderExtensibleOptionEngine::i2_call(self : Self) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let strike1 = @instruments.StrikedTypePayoff::strike(self.plain_payoff())
  let strike2 = self.second_strike()
  let premium = self.premium()
  let time2 = self.second_expiry_time()
  let time1 = self.first_expiry_time()
  let rate = self.risk_free_rate()
  if premium < strike1 - strike2 * @math.exp(-rate * (time2 - time1)) {
    return @double.infinity
  }
  self.extension_boundary(spot, @valuation.Call, fn(spot, value, delta) {
    (value - premium - spot + strike1, delta - 1.0)
  })
}

///|
fn AnalyticHolderExtensibleOptionEngine::i1_put(self : Self) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let strike1 = @instruments.StrikedTypePayoff::strike(self.plain_payoff())
  let premium = self.premium()
  self.extension_boundary(spot, @valuation.Put, fn(spot, value, delta) {
    // QuantLib v1.44 I1Put uses dc - 1 with the residual pi - A + Sv - X1.
    (value - premium + spot - strike1, delta - 1.0)
  })
}

///|
fn AnalyticHolderExtensibleOptionEngine::i2_put(self : Self) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let premium = self.premium()
  if premium == 0.0 {
    return @double.infinity
  }
  self.extension_boundary(spot, @valuation.Put, fn(_, value, delta) {
    (value - premium, delta)
  })
}

///|
fn AnalyticHolderExtensibleOptionEngine::y1(
  self : Self,
  option_type : @valuation.OptionType,
) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let boundary = match option_type {
    @valuation.Call => self.i2_call()
    @valuation.Put => self.i2_put()
  }
  let carry = self.risk_free_rate() - self.dividend_yield()
  let vol = self.volatility()
  holder_standardized_boundary(
    spot,
    boundary,
    carry,
    vol,
    self.first_expiry_time(),
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::y2(
  self : Self,
  option_type : @valuation.OptionType,
) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let boundary = match option_type {
    @valuation.Call => self.i1_call()
    @valuation.Put => self.i1_put()
  }
  let carry = self.risk_free_rate() - self.dividend_yield()
  let vol = self.volatility()
  holder_standardized_boundary(
    spot,
    boundary,
    carry,
    vol,
    self.first_expiry_time(),
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::z1(self : Self) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let strike = self.second_strike()
  let carry = self.risk_free_rate() - self.dividend_yield()
  let vol = self.volatility()
  holder_standardized_boundary(
    spot,
    strike,
    carry,
    vol,
    self.second_expiry_time(),
  )
}

///|
fn AnalyticHolderExtensibleOptionEngine::z2(self : Self) -> Double raise {
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let strike = @instruments.StrikedTypePayoff::strike(self.plain_payoff())
  let carry = self.risk_free_rate() - self.dividend_yield()
  let vol = self.volatility()
  holder_standardized_boundary(
    spot,
    strike,
    carry,
    vol,
    self.first_expiry_time(),
  )
}

///|
fn holder_standardized_boundary(
  spot : Double,
  boundary : Double,
  carry : Double,
  vol : Double,
  time : Double,
) -> Double {
  (@math.ln(spot / boundary) + (carry + vol * vol / 2.0) * time) /
  (vol * time.sqrt())
}

///|
fn holder_m2(
  distribution : @integrals.BivariateCumulativeNormalDistributionDr78,
  a : Double,
  b : Double,
  c : Double,
  d : Double,
) -> Double raise @base.QlError {
  distribution.call(b, d) -
  distribution.call(a, d) -
  distribution.call(b, c) +
  distribution.call(a, c)
}

///|
fn holder_n2(
  distribution : @distributions.CumulativeNormalDistribution,
  a : Double,
  b : Double,
) -> Double {
  distribution.evaluate(b) - distribution.evaluate(a)
}
