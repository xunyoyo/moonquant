// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticsimplechooserengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticsimplechooserengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticSimpleChooserEngine {
  priv engine : @valuation.GenericEngine[
    @options.SimpleChooserOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticSimpleChooserEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.SimpleChooserOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for AnalyticSimpleChooserEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticSimpleChooserEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticSimpleChooserEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let exercise = match args.exercise {
    Some(e) => e
    None => @base.ql_fail("no exercise given")
  }
  let payoff = match args.payoff {
    Some(p) => p
    None => @base.ql_fail("no payoff given")
  }
  let choosing_date = args.choosing_date.unwrap_or(@base.null())
  @base.ql_require(!@base.is_null(choosing_date), "no choosing date given")
  let risk_free = self.process.risk_free_rate().get()
  let dividends = self.process.dividend_yield().get()
  let volatility = self.process.black_volatility().get()
  let dividend_dc = @curvebase.TermStructure::day_counter(dividends)
  let dc = @curvebase.TermStructure::day_counter(risk_free)
  @base.ql_require(
    dc.equal(@curvebase.TermStructure::day_counter(dividends)),
    "Risk-free rate and dividend yield must have the same day counter",
  )
  @base.ql_require(
    dc.equal(@curvebase.TermStructure::day_counter(volatility)),
    "Risk-free rate and volatility must have the same day counter",
  )
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  let strike_payoff = match @instruments.as_striked_type_payoff(payoff) {
    Some(p) => p
    None => @base.ql_fail("non-plain payoff given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(strike_payoff)
  let maturity = @valuation.Exercise::last_date(exercise)
  let vol = @equityfx.BlackVolTermStructure::black_vol(
    volatility, maturity, strike,
  )
  let today = match @observe.Settings::current().evaluation_date() {
    Some(d) => d
    None => @base.ql_fail("null evaluation date")
  }
  let time_maturity = dc.year_fraction(today, maturity)
  let time_choose = dc.year_fraction(today, choosing_date)
  let dividend_rate = @yield.YieldTermStructure::zero_rate_date(
    dividends,
    maturity,
    dividend_dc,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let risk_free_rate = @yield.YieldTermStructure::zero_rate_date(
    risk_free,
    maturity,
    dc,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  @base.ql_require(spot > 0.0, "negative or null spot value")
  @base.ql_require(strike > 0.0, "negative or null strike value")
  @base.ql_require(vol > 0.0, "negative or null volatility")
  @base.ql_require(
    time_choose > 0.0,
    "choosing date earlier than or equal to evaluation date",
  )
  let d = (
      @math.ln(spot / strike) +
      (risk_free_rate - dividend_rate + vol * vol * 0.5) * time_maturity
    ) /
    (vol * time_maturity.sqrt())
  let y = (
      @math.ln(spot / strike) +
      (risk_free_rate - dividend_rate) * time_maturity +
      vol * vol * time_choose / 2.0
    ) /
    (vol * time_choose.sqrt())
  let normal = @distributions.CumulativeNormalDistribution::new()
  let value = spot *
    @math.exp(-dividend_rate * time_maturity) *
    normal.evaluate(d) -
    strike *
    @math.exp(-risk_free_rate * time_maturity) *
    normal.evaluate(d - vol * time_maturity.sqrt()) -
    spot * @math.exp(-dividend_rate * time_maturity) * normal.evaluate(-y) +
    strike *
    @math.exp(-risk_free_rate * time_maturity) *
    normal.evaluate(-y + vol * time_choose.sqrt())
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
pub impl @options.SimpleChooserOptionEngine for AnalyticSimpleChooserEngine with fn core(
  self,
) {
  self.engine
}
