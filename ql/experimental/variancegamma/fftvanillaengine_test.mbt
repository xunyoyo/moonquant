// Ported from QuantLib v1.44 ql/experimental/variancegamma/fftvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Adrian O' Neill

///|
test "FFTVanillaEngine prices with constant volatility and clones its spacing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2017, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(360)
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let dividend : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.02, day_counter,
    )
    let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility.link_to(
      Some(@equityfx.BlackConstantVol::new(today, calendar, 0.2, day_counter)),
    )
    let process = @equity.BlackScholesMertonProcess::new(
      @quotes.make_quote_handle(100.0),
      variance_gamma_test_curve_handle(dividend),
      variance_gamma_test_curve_handle(risk_free),
      volatility,
    )
    let spacing = 0.0011
    let engine = @variancegamma.FFTVanillaEngine::new(
      process,
      log_strike_spacing=spacing,
    )
    let clone = engine.clone()
    assert_eq(@variancegamma.FFTEngine::fft_base(clone).lambda, spacing)
    assert_false(
      physical_equal(
        @observe.Observable::node(clone),
        @observe.Observable::node(engine),
      ),
    )
    let option = @options.VanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(engine)
    let discount = risk_free.discount(expiry)
    let expected = @formulas.black_formula(
      @valuation.Call,
      100.0,
      100.0 * dividend.discount(expiry) / discount,
      0.2,
      discount~,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=0.01,
      rtol=0.0,
    )
    volatility.link_to(
      Some(
        @equityfx.BlackVarianceCurve::new(today, [expiry], [0.2], day_counter),
      ),
    )
    let result = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Requirement("Constant volatility required")),
    )
  })
}
