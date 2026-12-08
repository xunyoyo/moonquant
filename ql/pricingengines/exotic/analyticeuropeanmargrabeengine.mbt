// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticeuropeanmargrabeengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticeuropeanmargrabeengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticEuropeanMargrabeEngine {
  priv engine : @valuation.GenericEngine[
    @options.MargrabeOptionArguments,
    @options.MargrabeOptionResults,
  ]
  priv process1 : @equity.GeneralizedBlackScholesProcess
  priv process2 : @equity.GeneralizedBlackScholesProcess
  priv correlation : Double
}

///|
pub fn AnalyticEuropeanMargrabeEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.MargrabeOptionArguments::new(),
    @options.MargrabeOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process1),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process2),
  )
  { engine, process1, process2, correlation, }
}

///|
pub impl @observe.Observable for AnalyticEuropeanMargrabeEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticEuropeanMargrabeEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticEuropeanMargrabeEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let exercise = match args.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "not an European Option",
  )
  let payoff = match args.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("no payoff given")
  }
  match @instruments.as_null_payoff(payoff) {
    Some(_) => ()
    None => @base.ql_fail("non a Null Payoff type")
  }
  let q1 = args.quantity1.unwrap_or(0).to_double()
  let q2 = args.quantity2.unwrap_or(0).to_double()
  let expiry = @valuation.Exercise::last_date(exercise)
  let s1 = @quotes.Quote::value(self.process1.state_variable().get())
  let s2 = @quotes.Quote::value(self.process2.state_variable().get())
  let vol1 = self.process1.black_volatility().get()
  let vol2 = self.process2.black_volatility().get()
  let variance1 = @equityfx.BlackVolTermStructure::black_variance(
    vol1, expiry, s1,
  )
  let variance2 = @equityfx.BlackVolTermStructure::black_variance(
    vol2, expiry, s2,
  )
  let risk_free = self.process1.risk_free_rate().get()
  let discount = @yield.YieldTermStructure::discount(risk_free, expiry)
  let div1 = @yield.YieldTermStructure::discount(
    self.process1.dividend_yield().get(),
    expiry,
  )
  let div2 = @yield.YieldTermStructure::discount(
    self.process2.dividend_yield().get(),
    expiry,
  )
  let forward1 = s1 * div1 / discount
  let forward2 = s2 * div2 / discount
  let sd1 = variance1.sqrt()
  let sd2 = variance2.sqrt()
  let variance = variance1 + variance2 - 2.0 * self.correlation * sd1 * sd2
  let std_dev = variance.sqrt()
  let d1 = (@math.ln(q1 * forward1 / (q2 * forward2)) + 0.5 * variance) /
    std_dev
  let d2 = d1 - std_dev
  let cdf = @distributions.CumulativeNormalDistribution::new()
  let pdf = @distributions.NormalDistribution::new()
  let nd1 = cdf.evaluate(d1)
  let nd2 = cdf.evaluate(d2)
  let n_d1 = pdf.evaluate(d1)
  let n_d2 = pdf.evaluate(d2)
  let dc = @curvebase.TermStructure::day_counter(risk_free)
  let t = dc.year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    expiry,
  )
  let qrate1 = -@math.ln(div1) / t
  let qrate2 = -@math.ln(div2) / t
  let results = self.engine.get_results()
  let results_base = results.base_results
  results_base.instrument_results.set_values(
    value=discount * (q1 * forward1 * nd1 - q2 * forward2 * nd2),
  )
  results_base.greeks.set_theta(
    Some(
      -(std_dev * (discount * q1 * forward1 * n_d1) / (2.0 * t) -
      qrate1 * q1 * s1 * (discount * q1 * forward1 * nd1 / s1) -
      qrate2 * q2 * s2 * (-discount * q2 * forward2 * nd2 / s2)),
    ),
  )
  results_base.greeks.set_rho(Some(0.0))
  results.delta1 = Some(discount * (q1 * forward1 * nd1) / s1)
  results.delta2 = Some(-discount * (q2 * forward2 * nd2) / s2)
  results.gamma1 = Some(
    discount * (q1 * forward1 * n_d1) / s1 / (q1 * s1 * std_dev),
  )
  results.gamma2 = Some(
    -discount * (q2 * forward2 * n_d2) / s2 / (-q2 * s2 * std_dev),
  )
}

///|
pub impl @options.MargrabeOptionEngine for AnalyticEuropeanMargrabeEngine with fn core(
  self,
) {
  self.engine
}
