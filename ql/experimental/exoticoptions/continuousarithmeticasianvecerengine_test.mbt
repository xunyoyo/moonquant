// Ported from QuantLib v1.44 test-suite/asianoptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007, 2008, 2017 StatPro Italia srl
// Copyright (C) 2009, 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis
// Copyright (C) 2014 Bernd Lewerenz
// Copyright (C) 2020, 2021 Jack Gillett
// Copyright (C) 2021 Skandinaviska Enskilda Banken AB (publ)

///|
fn vecer_test_flat_rate(
  today : @time.Date,
  rate : Double,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(@yield.FlatForward::with_rate(today, rate, dc)))
  handle
}

///|
test "asianoptions.cpp::testVecerEngine" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    // QuantLib's VecerData lists the strike followed by the term in years.
    let rows = [
      (1.9, 0.05, 0.5, 2.0, 1, 0.193174, 1.0e-5),
      (2.0, 0.05, 0.5, 2.0, 1, 0.246416, 1.0e-5),
      (2.1, 0.05, 0.5, 2.0, 1, 0.306220, 1.0e-4),
      (2.0, 0.02, 0.1, 2.0, 1, 0.055986, 2.0e-4),
      (2.0, 0.18, 0.3, 2.0, 1, 0.218388, 1.0e-4),
      (2.0, 0.0125, 0.25, 2.0, 2, 0.172269, 1.0e-4),
      (2.0, 0.05, 0.5, 2.0, 2, 0.350095, 2.0e-4),
    ]
    for (spot, rate, vol, strike, years, expected, tolerance) in rows {
      let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      volatility.link_to(
        Some(
          @equityfx.BlackConstantVol::new(today, @time.Calendar::new(), vol, dc),
        ),
      )
      let process = @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(spot),
        vecer_test_flat_rate(today, 0.0, dc),
        vecer_test_flat_rate(today, rate, dc),
        volatility,
      )
      let option = @options.ContinuousAveragingAsianOption::new(
        Arithmetic,
        @instruments.PlainVanillaPayoff::new(Call, strike),
        @valuation.EuropeanExercise::new(today.add_days(years * 360)),
      )
      option.set_pricing_engine(
        ContinuousArithmeticAsianVecerEngine::new(
          process,
          @quotes.make_quote_handle(0.0),
          today,
          time_steps=200,
          asset_steps=200,
          z_min=-1.0,
          z_max=1.0,
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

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
