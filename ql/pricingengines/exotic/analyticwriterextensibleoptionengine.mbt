// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticwriterextensibleoptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticwriterextensibleoptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticWriterExtensibleOptionEngine {
  priv engine : @valuation.GenericEngine[
    @options.WriterExtensibleOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticWriterExtensibleOptionEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.WriterExtensibleOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for AnalyticWriterExtensibleOptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticWriterExtensibleOptionEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticWriterExtensibleOptionEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let payoff1 = match args.payoff {
    Some(p) => p
    None => @base.ql_fail("not a plain vanilla payoff")
  }
  let payoff2 = match args.second_payoff {
    Some(p) => p
    None => @base.ql_fail("not a plain vanilla payoff")
  }
  let exercise1 = match args.exercise {
    Some(e) => e
    None => @base.ql_fail("no exercise given")
  }
  let exercise2 = match args.second_exercise {
    Some(e) => e
    None => @base.ql_fail("no second exercise given")
  }
  let strike_payoff1 = match @instruments.as_plain_vanilla_payoff(payoff1) {
    Some(p) => p
    None => @base.ql_fail("not a plain vanilla payoff")
  }
  let strike_payoff2 = match @instruments.as_plain_vanilla_payoff(payoff2) {
    Some(p) => p
    None => @base.ql_fail("not a plain vanilla payoff")
  }
  let strike1 = @instruments.StrikedTypePayoff::strike(strike_payoff1)
  let strike2 = @instruments.StrikedTypePayoff::strike(strike_payoff2)
  let option_type = @instruments.TypePayoff::option_type(strike_payoff1)
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  let dividends = self.process.dividend_yield().get()
  let risk_free = self.process.risk_free_rate().get()
  let dividend_dc = @curvebase.TermStructure::day_counter(dividends)
  let dc = @curvebase.TermStructure::day_counter(risk_free)
  let maturity1 = @valuation.Exercise::last_date(exercise1)
  let maturity2 = @valuation.Exercise::last_date(exercise2)
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let time1 = dc.year_fraction(reference_date, maturity1)
  let time2 = dc.year_fraction(reference_date, maturity2)
  let dividend_rate = @yield.YieldTermStructure::zero_rate_date(
    dividends,
    maturity1,
    dividend_dc,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let risk_free_rate = @yield.YieldTermStructure::zero_rate_date(
    risk_free,
    maturity1,
    dc,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let b = risk_free_rate - dividend_rate
  let forward = spot * @math.exp(b * time1)
  let vol = @equityfx.BlackVolTermStructure::black_vol(
    self.process.black_volatility().get(),
    maturity1,
    strike1,
  )
  let std_dev = vol * time1.sqrt()
  let discount = @math.exp(-risk_free_rate * time1)
  let black = @formulas.black_formula(
    option_type,
    strike1,
    forward,
    std_dev,
    discount~,
  )
  let correlation = (time1 / time2).sqrt()
  let z1 = (@math.ln(spot / strike2) + (b + vol * vol / 2.0) * time2) /
    (vol * time2.sqrt())
  let z2 = (@math.ln(spot / strike1) + (b + vol * vol / 2.0) * time1) /
    (vol * time1.sqrt())
  let biv = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
    -correlation,
  )
  let first = match option_type {
    @valuation.Call => biv.call(z1, -z2)
    @valuation.Put => biv.call(-z1, z2)
  }
  let second = match option_type {
    @valuation.Call =>
      biv.call(z1 - vol * time2.sqrt(), -z2 + vol * time1.sqrt())
    @valuation.Put =>
      biv.call(-z1 + vol * time2.sqrt(), z2 - vol * time1.sqrt())
  }
  let result = match option_type {
    @valuation.Call =>
      black +
      spot * @math.exp((b - risk_free_rate) * time2) * first -
      strike2 * @math.exp(-risk_free_rate * time2) * second
    @valuation.Put =>
      black -
      spot * @math.exp((b - risk_free_rate) * time2) * first +
      strike2 * @math.exp(-risk_free_rate * time2) * second
  }
  self.engine.get_results().instrument_results.set_values(value=result)
}

///|
pub impl @options.WriterExtensibleOptionEngine for AnalyticWriterExtensibleOptionEngine with fn core(
  self,
) {
  self.engine
}
