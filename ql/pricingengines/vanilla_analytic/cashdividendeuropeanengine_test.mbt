///|
fn cash_dividend_test_process(
  today : @time.Date,
  spot : @quotes.SimpleQuote,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  let dividend_yield = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  let volatility = @observe.Handle::new(fn(
    curve : &@equityfx.BlackVolTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  dividend_yield.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  volatility.link_to(
    Some(@equityfx.BlackConstantVol::new(today, calendar, 0.2, day_counter)),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    dividend_yield,
    risk_free,
    volatility,
  )
}

///|
fn cash_dividend_test_option(
  option_type : @valuation.OptionType,
  strike : Double,
  expiry : @time.Date,
  engine : &@instruments.OneAssetOptionEngine,
) -> @options.VanillaOption raise {
  let option = @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(option_type, strike),
    @valuation.EuropeanExercise::new(expiry),
  )
  option.set_pricing_engine(engine)
  option
}

///|
test "cash dividend engine delegates settlement and maturity dividends" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = cash_dividend_test_process(
      today,
      @quotes.SimpleQuote::new(Some(100.0)),
    )
    let settlement_dividends : @instruments.DividendSchedule = [
      @core.FixedDividend::new(3.0, today),
      @core.FixedDividend::new(-1.0, today.add_days(30)),
      @core.FixedDividend::new(5.0, expiry.add_days(1)),
    ]
    let analytic_dividend = @vanilla_analytic.AnalyticDividendEuropeanEngine::new(
      process, settlement_dividends,
    )
    let expected = @valuation.Instrument::npv(
      cash_dividend_test_option(Call, 100.0, expiry, analytic_dividend),
    )
    let spot_engine = @vanilla_analytic.CashDividendEuropeanEngine::new(
      process, settlement_dividends,
    )
    settlement_dividends[0] = @core.FixedDividend::new(3.0, today.add_days(90))
    let spot_option = cash_dividend_test_option(
      Call,
      100.0,
      expiry,
      spot_engine,
    )
    assert_eq(@valuation.Instrument::npv(spot_option), expected)

    let escrowed_engine = @vanilla_analytic.CashDividendEuropeanEngine::new(
      process,
      settlement_dividends,
      cash_dividend_model=Escrowed,
    )
    let escrowed_option = cash_dividend_test_option(
      Call,
      100.0,
      expiry,
      escrowed_engine,
    )
    let analytic_option = cash_dividend_test_option(
      Call,
      100.0,
      expiry,
      analytic_dividend,
    )
    assert_eq(
      @valuation.Instrument::npv(escrowed_option),
      @valuation.Instrument::npv(analytic_option),
    )

    let analytic = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let maturity_engine = @vanilla_analytic.CashDividendEuropeanEngine::new(
      process,
      [
        @core.FixedDividend::new(4.0, expiry),
        @core.FixedDividend::new(5.0, today.add_days(-1)),
        @core.FixedDividend::new(0.0, today.add_days(50)),
      ],
    )
    let option = cash_dividend_test_option(Put, 100.0, expiry, maturity_engine)
    let adjusted = cash_dividend_test_option(Put, 104.0, expiry, analytic)
    assert_eq(
      @valuation.Instrument::npv(option),
      @valuation.Instrument::npv(adjusted),
    )
  })
}

///|
test "cash dividend spot model matches conditional pricing and put-call parity" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let process = cash_dividend_test_process(today, spot)
    let engine = @vanilla_analytic.CashDividendEuropeanEngine::new(process, [
      @core.FixedDividend::new(4.0, expiry),
      @core.FixedDividend::new(3.0, today.add_days(182)),
    ])
    let call = cash_dividend_test_option(Call, 100.0, expiry, engine)
    let put = cash_dividend_test_option(Put, 100.0, expiry, engine)
    let t = 182.0 / 365.0
    let std_dev = 0.2 * t.sqrt()
    let remaining_std_dev = 0.2 * (1.0 - t).sqrt()
    let growth = @math.exp(0.03 * (1.0 - t))
    let discount = @math.exp(-0.05)
    let normal = @distributions.NormalDistribution::new()
    let integrator = @integrals.SimpsonIntegral::new(1.0e-10, 100000)
    // Condition on the stock price at the first ex-dividend date.
    let expected = @integrals.Integrator::call(
      integrator,
      z => {
        let before_dividend = 100.0 * @math.exp(0.01 * t + std_dev * z)
        let forward = (before_dividend - 3.0) * growth
        normal.evaluate(z) *
        @formulas.black_formula(
          Call,
          104.0,
          forward,
          remaining_std_dev,
          discount~,
        )
      },
      -10.0,
      10.0,
    )
    let call_value = @valuation.Instrument::npv(call)
    @testkit.assert_golden(call_value, expected, atol=1.0e-7, rtol=0.0)
    let prepaid_forward = (100.0 - 3.0 * @math.exp(-0.03 * t)) *
      @math.exp(-0.02)
    @testkit.assert_golden(
      call_value - @valuation.Instrument::npv(put),
      prepaid_forward - 104.0 * discount,
      atol=1.0e-12,
      rtol=0.0,
    )
    spot.set_value(101.0)
    assert_true(@valuation.Instrument::npv(call) > call_value)
  })
}
