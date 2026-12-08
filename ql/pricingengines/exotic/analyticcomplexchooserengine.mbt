// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticcomplexchooserengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/exotic/analyticcomplexchooserengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticComplexChooserEngine {
  priv engine : @valuation.GenericEngine[
    @options.ComplexChooserOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticComplexChooserEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.ComplexChooserOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
pub impl @observe.Observable for AnalyticComplexChooserEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticComplexChooserEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticComplexChooserEngine with fn calculate(
  self,
) raise {
  let args = self.engine.get_arguments()
  let choose_date = match args.choosing_date {
    Some(d) => d
    None => @base.ql_fail("no choosing date given")
  }
  let call_strike = args.strike_call.unwrap_or(0.0)
  let put_strike = args.strike_put.unwrap_or(0.0)
  let call_exercise = match args.exercise_call {
    Some(e) => e
    None => @base.ql_fail("no call exercise given")
  }
  let put_exercise = match args.exercise_put {
    Some(e) => e
    None => @base.ql_fail("no put exercise given")
  }
  let choosing_time = @processes.StochasticProcess1D::time(
    self.process,
    choose_date,
  )
  let call_time = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(call_exercise),
  )
  let put_time = @processes.StochasticProcess1D::time(
    self.process,
    @valuation.Exercise::last_date(put_exercise),
  )
  let call_residual = call_time - choosing_time
  let put_residual = put_time - choosing_time
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  let risk_free = self.process.risk_free_rate().get()
  let dividends = self.process.dividend_yield().get()
  let volatility_curve = self.process.black_volatility().get()
  let rate = @yield.YieldTermStructure::zero_rate(
    risk_free,
    choosing_time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let dividend = @yield.YieldTermStructure::zero_rate(
    dividends,
    choosing_time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let vol = @equityfx.BlackVolTermStructure::black_vol_time(
    volatility_curve, choosing_time, call_strike,
  )
  let vol_call = @equityfx.BlackVolTermStructure::black_vol_time(
    volatility_curve, call_residual, call_strike,
  )
  let vol_put = @equityfx.BlackVolTermStructure::black_vol_time(
    volatility_curve, put_residual, call_strike,
  )
  let mut critical_spot = spot
  let mut call_calc = complex_chooser_bs(
    self.process,
    critical_spot,
    @valuation.Call,
    call_strike,
    call_strike,
    call_time - 2.0 * choosing_time,
  )
  let mut put_calc = complex_chooser_bs(
    self.process,
    critical_spot,
    @valuation.Put,
    put_strike,
    call_strike,
    put_time - 2.0 * choosing_time,
  )
  let mut difference = call_calc.value() - put_calc.value()
  let mut derivative = call_calc.delta() - put_calc.delta()
  while difference.abs() > 0.001 {
    critical_spot = critical_spot - difference / derivative
    call_calc = complex_chooser_bs(
      self.process,
      critical_spot,
      @valuation.Call,
      call_strike,
      call_strike,
      call_time - 2.0 * choosing_time,
    )
    put_calc = complex_chooser_bs(
      self.process,
      critical_spot,
      @valuation.Put,
      put_strike,
      call_strike,
      put_time - 2.0 * choosing_time,
    )
    difference = call_calc.value() - put_calc.value()
    derivative = call_calc.delta() - put_calc.delta()
  }
  let d1 = (
      @math.ln(spot / critical_spot) +
      (rate - dividend + vol * vol / 2.0) * choosing_time
    ) /
    (vol * choosing_time.sqrt())
  let d2 = d1 - vol * choosing_time.sqrt()
  let y1 = (
      @math.ln(spot / call_strike) +
      (rate - dividend + vol_call * vol_call / 2.0) * call_residual
    ) /
    (vol_call * call_residual.sqrt())
  let y2 = (
      @math.ln(spot / put_strike) +
      (rate - dividend + vol_put * vol_put / 2.0) * put_residual
    ) /
    (vol_put * put_residual.sqrt())
  let rho1 = (choosing_time / call_residual).sqrt()
  let rho2 = (choosing_time / put_residual).sqrt()
  let rate_call = @yield.YieldTermStructure::zero_rate(
    risk_free,
    choosing_time + call_residual,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let div_call = @yield.YieldTermStructure::zero_rate(
    dividends,
    choosing_time + call_residual,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let rate_put = @yield.YieldTermStructure::zero_rate(
    risk_free,
    choosing_time + put_residual,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let div_put = @yield.YieldTermStructure::zero_rate(
    dividends,
    choosing_time + put_residual,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let b_call = rate_call - div_call
  let b_put = rate_put - div_put
  let biv_call = @integrals.BivariateCumulativeNormalDistributionDr78::new(rho1)
  let biv_put = @integrals.BivariateCumulativeNormalDistributionDr78::new(rho2)
  let value = spot *
    @math.exp((b_call - rate_call) * call_residual) *
    biv_call.call(d1, y1) -
    call_strike *
    @math.exp(-rate_call * call_residual) *
    biv_call.call(d2, y1 - vol_put * call_residual.sqrt()) -
    spot * @math.exp((b_put - rate_put) * put_residual) * biv_put.call(-d1, -y2) +
    put_strike *
    @math.exp(-rate_put * put_residual) *
    biv_put.call(-d2, -y2 + vol_put * put_residual.sqrt())
  self.engine.get_results().instrument_results.set_values(value~)
}

///|
fn complex_chooser_bs(
  process : @equity.GeneralizedBlackScholesProcess,
  spot : Double,
  option_type : @valuation.OptionType,
  strike : Double,
  volatility_strike : Double,
  maturity : Double,
) -> @formulas.BlackScholesCalculator raise {
  let dividend = process.dividend_yield().get()
  let risk_free = process.risk_free_rate().get()
  let growth = @yield.YieldTermStructure::discount_time(dividend, maturity)
  let discount = @yield.YieldTermStructure::discount_time(risk_free, maturity)
  let std_dev = @equityfx.BlackVolTermStructure::black_vol_time(
      process.black_volatility().get(),
      maturity,
      volatility_strike,
    ) *
    maturity.sqrt()
  @formulas.BlackScholesCalculator::new(
    option_type, strike, spot, growth, std_dev, discount,
  )
}

///|
pub impl @options.ComplexChooserOptionEngine for AnalyticComplexChooserEngine with fn core(
  self,
) {
  self.engine
}
