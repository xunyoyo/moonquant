///|
test "Vecer prices the center and upper endpoint of a three-node grid" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let zero_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    zero_curve.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(),
          0.5,
          day_counter,
        ),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      zero_curve,
      zero_curve,
      volatility,
    )
    let current_average = @observe.Handle::new(quote => {
      @observe.Observable::node(quote)
    })
    let maturity = today.add_days(365)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let engine = ContinuousArithmeticAsianVecerEngine::new(
      process,
      current_average,
      today,
      time_steps=1,
      asset_steps=2,
    )

    // The implicit center equation is 18*u(0) - u(1) = 0.
    // The upper Neumann condition gives u(1) = u(0) + 1.
    let center = 100.0 / 17.0
    let cases : Array[(@valuation.OptionType, Double, Double)] = [
      (Call, 100.0, center),
      (Put, 100.0, center),
    ]
    for (option_type, strike, expected) in cases {
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let option = @options.ContinuousAveragingAsianOption::new(
        Arithmetic,
        payoff,
        exercise,
      )
      option.set_pricing_engine(engine)
      let result = Ok(@valuation.Instrument::npv(option)) catch {
        _ => fail("Vecer case failed for strike \{strike}")
      }
      let value = match result {
        Ok(value) => value
        Err(_) => fail("unreachable Vecer test result")
      }
      assert_true((value - expected).abs() < 1.0e-12)
    }

    let payoff = @instruments.PlainVanillaPayoff::new(Call, 100.0)
    let asian = @options.ContinuousAveragingAsianOption::new(
      Arithmetic,
      payoff,
      exercise,
    )
    asian.set_pricing_engine(
      ContinuousArithmeticAsianVecerEngine::new(
        process, current_average, maturity,
      ),
    )
    let european = @options.VanillaOption::new(payoff, exercise)
    european.set_pricing_engine(
      @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    )
    assert_eq(
      @valuation.Instrument::npv(asian),
      @valuation.Instrument::npv(european),
    )
  })
}
