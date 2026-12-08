// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticamericanmargrabeengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticamericanmargrabeengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticAmericanMargrabeEngine {
  priv engine : @valuation.GenericEngine[
    @options.MargrabeOptionArguments,
    @options.MargrabeOptionResults,
  ]
  priv process1 : @equity.GeneralizedBlackScholesProcess
  priv process2 : @equity.GeneralizedBlackScholesProcess
  priv correlation : Double
}

///|
pub fn AnalyticAmericanMargrabeEngine::new(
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
pub impl @observe.Observable for AnalyticAmericanMargrabeEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticAmericanMargrabeEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticAmericanMargrabeEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let exercise = match args.exercise {
    Some(e) => e
    None => @base.ql_fail("no exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.American,
    "not an American option",
  )
  let american_exercise = match exercise.as_american_exercise() {
    Some(e) => e
    None => @base.ql_fail("not an American option")
  }
  let payoff = match args.payoff {
    Some(p) => p
    None => @base.ql_fail("no payoff given")
  }
  match @instruments.as_null_payoff(payoff) {
    Some(_) => ()
    None => @base.ql_fail("not a null payoff")
  }
  let quantity1 = args.quantity1.unwrap_or(0).to_double()
  let quantity2 = args.quantity2.unwrap_or(0).to_double()
  let expiry = @valuation.Exercise::last_date(exercise)
  let today = match @observe.Settings::current().evaluation_date() {
    Some(d) => d
    None => @base.ql_fail("null evaluation date")
  }
  let risk_free = self.process1.risk_free_rate().get()
  let dc = @curvebase.TermStructure::day_counter(risk_free)
  let t = dc.year_fraction(
    @curvebase.TermStructure::reference_date(risk_free),
    expiry,
  )
  let spot1 = @quotes.Quote::value(self.process1.state_variable().get())
  let spot2 = @quotes.Quote::value(self.process2.state_variable().get())
  let adjusted_spot : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(fn(
    quote : &@quotes.Quote,
  ) {
    @observe.Observable::node(quote)
  })
  adjusted_spot.link_to(Some(@quotes.SimpleQuote::new(Some(quantity1 * spot1))))
  let adjusted_payoff = @instruments.PlainVanillaPayoff::new(
    @valuation.Call,
    quantity2 * spot2,
  )
  let dividend_discount1 = @yield.YieldTermStructure::discount(
    self.process1.dividend_yield().get(),
    expiry,
  )
  let dividend_discount2 = @yield.YieldTermStructure::discount(
    self.process2.dividend_yield().get(),
    expiry,
  )
  let dividend_rate1 = -@math.ln(dividend_discount1) / t
  let dividend_rate2 = -@math.ln(dividend_discount2) / t
  let dividend_curve = @yield.FlatForward::with_rate(today, dividend_rate1, dc)
  let risk_free_curve = @yield.FlatForward::with_rate(today, dividend_rate2, dc)
  let variance1 = @equityfx.BlackVolTermStructure::black_variance(
    self.process1.black_volatility().get(),
    expiry,
    spot1,
  )
  let variance2 = @equityfx.BlackVolTermStructure::black_variance(
    self.process2.black_volatility().get(),
    expiry,
    spot2,
  )
  let variance = variance1 +
    variance2 -
    2.0 * self.correlation * variance1.sqrt() * variance2.sqrt()
  let volatility = (variance / t).sqrt()
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividend_curve))
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free_curve))
  let vol_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(fn(
      curve : &@equityfx.BlackVolTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
  let vol_curve = @equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @time.Calendar::new(implementation=Some(null_calendar)),
    @quotes.handle_from_variant(@quotes.Value(volatility)),
    dc,
  )
  vol_handle.link_to(Some(vol_curve))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    adjusted_spot, dividend_handle, risk_free_handle, vol_handle,
  )
  let approximation = @american.BjerksundStenslandApproximationEngine::new(
    process,
  )
  let option = @options.VanillaOption::new(adjusted_payoff, american_exercise)
  option.set_pricing_engine(approximation)
  self.engine.get_results().base_results.instrument_results.set_values(
    value=@valuation.Instrument::npv(option),
  )
}

///|
pub impl @options.MargrabeOptionEngine for AnalyticAmericanMargrabeEngine with fn core(
  self,
) {
  self.engine
}
