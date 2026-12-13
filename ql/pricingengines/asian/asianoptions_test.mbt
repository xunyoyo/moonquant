// Ported from QuantLib v1.44 test-suite/asianoptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007, 2008, 2017 StatPro Italia srl
// Copyright (C) 2009, 2011 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis
// Copyright (C) 2014 Bernd Lewerenz
// Copyright (C) 2020, 2021 Jack Gillett
// Copyright (C) 2021 Skandinaviska Enskilda Banken AB (publ)

///|
fn asian_reference_date() -> @time.Date raise {
  let today = @time.Date::new(2025, 1, 5)
  @observe.Settings::set(evaluation_date=Some(today))
  today
}

///|
fn asian_flat_rate(
  today : @time.Date,
  rate : Double,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(@yield.FlatForward::with_rate(today, rate, dc)))
  handle
}

///|
fn asian_flat_vol(
  today : @time.Date,
  vol : Double,
  dc : @time.DayCounter,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let handle = @observe.Handle::new(fn(
    curve : &@equityfx.BlackVolTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  handle.link_to(
    Some(@equityfx.BlackConstantVol::new(today, @time.Calendar::new(), vol, dc)),
  )
  handle
}

///|
fn asian_market(
  today : @time.Date,
  spot : Double,
  q : Double,
  r : Double,
  vol : Double,
  dc : @time.DayCounter,
) -> @equity.GeneralizedBlackScholesProcess raise {
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(spot),
    asian_flat_rate(today, q, dc),
    asian_flat_rate(today, r, dc),
    asian_flat_vol(today, vol, dc),
  )
}

///|
fn asian_monthly_fixings(
  today : @time.Date,
  first : Int32,
  count : Int32,
) -> Array[@time.Date] raise {
  let dates = []
  for i in 0..<count {
    dates.push(today.add_period(@time.Period::new(first + i, @time.Months)))
  }
  dates
}

///|
fn asian_discrete_option(
  average : @instruments.Average,
  option_type : @valuation.OptionType,
  strike : Double,
  dates : Array[@time.Date],
  expiry : @time.Date,
  running? : Double,
  past~ : Int32 = 0,
) -> @options.DiscreteAveragingAsianOption raise {
  let accumulator = match running {
    Some(value) => value
    None => if average == @instruments.Geometric { 1.0 } else { 0.0 }
  }
  @options.DiscreteAveragingAsianOption::new(
    average,
    accumulator,
    past,
    dates,
    @instruments.PlainVanillaPayoff::new(option_type, strike),
    @valuation.EuropeanExercise::new(expiry),
  )
}

///|
fn asian_assert_absolute(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
}

///|
test "asianoptions.cpp::testAnalyticContinuousGeometricAveragePrice" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      80.0,
      -0.03,
      0.05,
      0.20,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let expiry = today.add_days(90)
    let payoff = @instruments.PlainVanillaPayoff::new(Put, 85.0)
    let option = @options.ContinuousAveragingAsianOption::new(
      Geometric,
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(
      @asian.AnalyticContinuousGeometricAveragePriceAsianEngine::new(process),
    )
    asian_assert_absolute(@valuation.Instrument::npv(option), 4.6922, 1.0e-4)
    let dates = Array::makei(91, i => today.add_days(i))
    let discrete = asian_discrete_option(Geometric, Put, 85.0, dates, expiry)
    discrete.set_pricing_engine(
      @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(process),
    )
    asian_assert_absolute(@valuation.Instrument::npv(discrete), 4.6922, 3.0e-3)
  })
}

///|
test "asianoptions.cpp::testAnalyticDiscreteGeometricAveragePrice" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      100.0,
      0.03,
      0.06,
      0.20,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let dates = Array::makei(10, i => today.add_days(36 * (i + 1)))
    let option = asian_discrete_option(
      Geometric,
      Call,
      100.0,
      dates,
      today.add_days(360),
    )
    option.set_pricing_engine(
      @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(process),
    )
    asian_assert_absolute(
      @valuation.Instrument::npv(option),
      5.3425606635,
      1.0e-10,
    )
  })
}

///|
test "asianoptions.cpp::testAnalyticDiscreteGeometricAverageStrike" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      100.0,
      0.03,
      0.06,
      0.20,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let dates = Array::makei(10, i => today.add_days(36 * (i + 1)))
    let option = asian_discrete_option(
      Geometric,
      Call,
      100.0,
      dates,
      today.add_days(360),
    )
    option.set_pricing_engine(
      @asian.AnalyticDiscreteGeometricAverageStrikeAsianEngine::new(process),
    )
    asian_assert_absolute(@valuation.Instrument::npv(option), 4.97109, 1.0e-5)
  })
}

///|
test "asianoptions.cpp::testMCDiscreteArithmeticAverageStrikeExerciseDate" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      90.0,
      0.0,
      0.0,
      0.20,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let dates = asian_monthly_fixings(today, 0, 7)
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let engine = @asian.MakeMCDiscreteArithmeticASEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_seed(42UL)
      .with_samples(8191)
      .build()
    let option1 = asian_discrete_option(Arithmetic, Call, 90.0, dates, dates[6])
    option1.set_pricing_engine(engine)
    let price1 = @valuation.Instrument::npv(option1)
    let expiry2 = dates[6].add_period(@time.Period::new(3, @time.Months))
    let option2 = asian_discrete_option(Arithmetic, Call, 90.0, dates, expiry2)
    option2.set_pricing_engine(engine)
    let price2 = @valuation.Instrument::npv(option2)
    assert_true(price2 > price1)
  })
}

///|
fn asian_continuous_option(
  average : @instruments.Average,
  option_type : @valuation.OptionType,
  strike : Double,
  expiry : @time.Date,
  start? : @time.Date,
) -> @options.ContinuousAveragingAsianOption raise {
  let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
  let exercise = @valuation.EuropeanExercise::new(expiry)
  match start {
    Some(date) =>
      @options.ContinuousAveragingAsianOption::new_with_start_date(
        average, date, payoff, exercise,
      )
    None =>
      @options.ContinuousAveragingAsianOption::new(average, payoff, exercise)
  }
}

///|
test "asianoptions.cpp::testLevyEngine" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual360::new().to_day_counter()
    for
      (kind, expected) in [(@valuation.Call, 0.0944), (@valuation.Put, 0.2237)] {
      let process = asian_market(today, 6.80, 0.09, 0.07, 0.14, dc)
      let option = asian_continuous_option(
        Arithmetic,
        kind,
        6.90,
        today.add_days(180),
        start=today,
      )
      option.set_pricing_engine(
        @asian.ContinuousArithmeticAsianLevyEngine::new(
          process,
          @quotes.make_quote_handle(6.80),
        ),
      )
      asian_assert_absolute(
        @valuation.Instrument::npv(option),
        expected,
        1.0e-4,
      )
    }
    let rows = [
      (95.0, 0.15, [7.0544, 5.6731, 5.0806]),
      (95.0, 0.35, [10.1213, 6.9705, 5.1411]),
      (100.0, 0.15, [3.7845, 1.9964, 0.6722]),
      (100.0, 0.35, [7.5038, 4.0687, 1.4222]),
      (105.0, 0.15, [1.6729, 0.3565, 0.0004]),
      (105.0, 0.35, [5.4071, 2.1359, 0.1552]),
    ]
    for (strike, vol, prices) in rows {
      let process = asian_market(today, 100.0, 0.05, 0.1, vol, dc)
      let engine = @asian.ContinuousArithmeticAsianLevyEngine::new(
        process,
        @quotes.make_quote_handle(100.0),
      )
      for i, expected in prices {
        let start = today.add_days(-90 * i)
        let option = asian_continuous_option(
          Arithmetic,
          Call,
          strike,
          start.add_days(270),
          start~,
        )
        option.set_pricing_engine(engine)
        asian_assert_absolute(
          @valuation.Instrument::npv(option),
          expected,
          1.0e-4,
        )
      }
    }
  })
}

///|
test "asianoptions.cpp::testContinuousSeasonedAsianOptions" {
  @testkit.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 11, 15)))
    let settlement = @time.Date::new(2025, 11, 17)
    let expiry = @time.Date::new(2026, 11, 17)
    let start = @time.Date::new(2025, 8, 17)
    let process = asian_market(
      settlement,
      100.0,
      0.03,
      0.06,
      0.20,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let fresh = asian_continuous_option(
      Arithmetic,
      Put,
      100.0,
      expiry,
      start=settlement,
    )
    fresh.set_pricing_engine(
      @asian.ContinuousArithmeticAsianLevyEngine::new(
        process,
        @quotes.make_quote_handle(0.0),
      ),
    )
    let fresh_value = @valuation.Instrument::npv(fresh)
    let seasoned = asian_continuous_option(
      Arithmetic,
      Put,
      100.0,
      expiry,
      start~,
    )
    seasoned.set_pricing_engine(
      @asian.ContinuousArithmeticAsianLevyEngine::new(
        process,
        @quotes.make_quote_handle(98.5),
      ),
    )
    let seasoned_value = @valuation.Instrument::npv(seasoned)
    assert_true(seasoned_value < fresh_value)
    let high = asian_continuous_option(Arithmetic, Put, 100.0, expiry, start~)
    high.set_pricing_engine(
      @asian.ContinuousArithmeticAsianLevyEngine::new(
        process,
        @quotes.make_quote_handle(102.0),
      ),
    )
    assert_true(@valuation.Instrument::npv(high) < seasoned_value)
    let geometric = asian_continuous_option(
      Geometric,
      Put,
      100.0,
      expiry,
      start~,
    )
    geometric.set_pricing_engine(
      @asian.AnalyticContinuousGeometricAveragePriceAsianEngine::new(process),
    )
    let result = Ok(@valuation.Instrument::npv(geometric)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "asianoptions.cpp::testChoiAsianEngineSpecialCases" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let expiry = today.add_period(@time.Period::new(1, Years))
    let future = today.add_days(21)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let process = asian_market(today, 100.0, 0.075, 0.2, 0.5, dc)
    let risk_free = process.risk_free_rate().get()
    let dividend = process.dividend_yield().get()
    let volatility = process.black_volatility().get()
    let discount = risk_free.discount(expiry)
    let expected = @formulas.black_formula(
      Put,
      103.0 - (194.0 + 100.0) / 4.0,
      100.0 / 4.0 * dividend.discount(future) / risk_free.discount(future),
      volatility.black_variance(future, 103.0).sqrt(),
      discount~,
    )
    let engine = @asian.ChoiAsianEngine::new(process)
    let rows = [
      ([today, future], expected),
      ([today], discount * (103.0 - (194.0 + 100.0) / 3.0)),
      ([], discount * (103.0 - 194.0 / 2.0)),
    ]
    for (dates, value) in rows {
      let option = asian_discrete_option(
        Arithmetic,
        Put,
        103.0,
        dates,
        expiry,
        running=194.0,
        past=2,
      )
      option.set_pricing_engine(engine)
      asian_assert_absolute(
        @valuation.Instrument::npv(option),
        value,
        1000.0 * @base.QL_EPSILON,
      )
    }
  })
}

///|
test "asianoptions.cpp::testMCDiscreteGeometricAveragePrice" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      100.0,
      0.03,
      0.06,
      0.20,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let dates = Array::makei(10, i => today.add_days(36 * (i + 1)))
    let option = asian_discrete_option(
      Geometric,
      Call,
      100.0,
      dates,
      today.add_days(360),
    )
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    option.set_pricing_engine(
      @asian.MakeMCDiscreteGeometricAPEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(8191)
      .build(),
    )
    let calculated = @valuation.Instrument::npv(option)
    option.set_pricing_engine(
      @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(process),
    )
    asian_assert_absolute(
      calculated,
      @valuation.Instrument::npv(option),
      4.0e-3,
    )
  })
}

///|
test "asianoptions.cpp::testPastFixings" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let expiry = today.add_period(@time.Period::new(1, Years))
    let process = asian_market(
      today,
      100.0,
      0.03,
      0.06,
      0.20,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(Put, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let fresh_dates = asian_monthly_fixings(today, 0, 13)
    let seasoned_dates = asian_monthly_fixings(today, -2, 15)
    let fresh = asian_discrete_option(
      Arithmetic,
      Put,
      100.0,
      fresh_dates,
      expiry,
    )
    let seasoned = asian_discrete_option(
      Arithmetic,
      Put,
      100.0,
      seasoned_dates,
      expiry,
      running=160.0,
      past=2,
    )
    let fresh_vector = @options.DiscreteAveragingAsianOption::new_with_past_fixings(
      Arithmetic,
      fresh_dates,
      payoff,
      exercise,
    )
    let seasoned_vector = @options.DiscreteAveragingAsianOption::new_with_past_fixings(
      Arithmetic,
      seasoned_dates,
      payoff,
      exercise,
      all_past_fixings=[80.0, 80.0],
    )
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let arithmetic = @asian.MakeMCDiscreteArithmeticAPEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .build()
    fresh.set_pricing_engine(arithmetic)
    seasoned.set_pricing_engine(arithmetic)
    fresh_vector.set_pricing_engine(arithmetic)
    seasoned_vector.set_pricing_engine(arithmetic)
    let fresh_value = @valuation.Instrument::npv(fresh)
    let seasoned_value = @valuation.Instrument::npv(seasoned)
    assert_false(@ql_math.close(fresh_value, seasoned_value))
    asian_assert_absolute(
      @valuation.Instrument::npv(fresh_vector),
      fresh_value,
      1.0e-8,
    )
    asian_assert_absolute(
      @valuation.Instrument::npv(seasoned_vector),
      seasoned_value,
      1.0e-8,
    )
    let strike_engine = @asian.MakeMCDiscreteArithmeticASEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .build()
    fresh.set_pricing_engine(strike_engine)
    seasoned.set_pricing_engine(strike_engine)
    assert_false(
      @ql_math.close(
        @valuation.Instrument::npv(fresh),
        @valuation.Instrument::npv(seasoned),
      ),
    )

    let fresh = asian_discrete_option(
      Geometric,
      Put,
      100.0,
      fresh_dates,
      expiry,
    )
    let seasoned = asian_discrete_option(
      Geometric,
      Put,
      100.0,
      seasoned_dates,
      expiry,
      running=10000.0,
      past=2,
    )
    let engines : Array[&@options.DiscreteAveragingAsianOptionEngine] = [
      @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(process),
      @asian.MakeMCDiscreteGeometricAPEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .build(),
    ]
    for engine in engines {
      fresh.set_pricing_engine(engine)
      seasoned.set_pricing_engine(engine)
      assert_false(
        @ql_math.close(
          @valuation.Instrument::npv(fresh),
          @valuation.Instrument::npv(seasoned),
        ),
      )
    }
  })
}

///|
test "asianoptions.cpp::testPastFixingsModelDependency" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual360::new().to_day_counter()
    let expiry = today.add_days(42)
    let dates = [
      today.add_days(-42),
      today.add_days(-14),
      today.add_days(14),
      expiry,
    ]
    let process = asian_market(today, 100.0, 0.03, 0.06, 0.20, dc)
    let risk_free = process.risk_free_rate().get()
    let dividend = process.dividend_yield().get()
    let expected_call = risk_free.discount(expiry) *
      (
        (
          100.0 +
          100.0 +
          100.0 * dividend.discount(dates[2]) / risk_free.discount(dates[2]) +
          100.0 * dividend.discount(dates[3]) / risk_free.discount(dates[3])
        ) /
        4.0 -
        20.0
      )
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let engine = @asian.TurnbullWakemanAsianEngine::new(process)
    let d_spot = 0.001
    let up = @asian.TurnbullWakemanAsianEngine::new(
      asian_market(today, 100.0 + d_spot, 0.03, 0.06, 0.20, dc),
    )
    let down = @asian.TurnbullWakemanAsianEngine::new(
      asian_market(today, 100.0 - d_spot, 0.03, 0.06, 0.20, dc),
    )
    for
      (kind, expected) in [
        (@valuation.Call, expected_call),
        (@valuation.Put, 0.0),
      ] {
      let option = @options.DiscreteAveragingAsianOption::new_with_past_fixings(
        Arithmetic,
        dates,
        @instruments.PlainVanillaPayoff::new(kind, 20.0),
        exercise,
        all_past_fixings=[100.0, 100.0],
      )
      option.set_pricing_engine(engine)
      let price = @valuation.Instrument::npv(option)
      assert_eq(price, expected)
      let delta = option.option.delta()
      let gamma = option.option.gamma()
      option.set_pricing_engine(up)
      let higher = @valuation.Instrument::npv(option)
      option.set_pricing_engine(down)
      let lower = @valuation.Instrument::npv(option)
      asian_assert_absolute(delta, (higher - lower) / (2.0 * d_spot), 1.0e-8)
      asian_assert_absolute(
        gamma,
        (higher + lower - 2.0 * price) / (d_spot * d_spot),
        1.0e-8,
      )
    }
  })
}

///|
fn asian_moving_market(
  spot : @observe.Handle[&@quotes.Quote],
  dividend : @observe.Handle[&@quotes.Quote],
  rate : @observe.Handle[&@quotes.Quote],
  vol : @observe.Handle[&@quotes.Quote],
  dc : @time.DayCounter,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let q = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  q.link_to(
    Some(@yield.FlatForward::with_settlement_days(0, calendar, dividend, dc)),
  )
  let r = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  r.link_to(
    Some(@yield.FlatForward::with_settlement_days(0, calendar, rate, dc)),
  )
  let v = @observe.Handle::new(fn(curve : &@equityfx.BlackVolTermStructure) {
    @observe.Observable::node(curve)
  })
  v.link_to(
    Some(
      @equityfx.BlackConstantVol::with_settlement_days_quote(
        0, calendar, vol, dc,
      ),
    ),
  )
  @equity.GeneralizedBlackScholesProcess::new(spot, q, r, v)
}

///|
fn asian_quote(
  quote : @quotes.SimpleQuote,
) -> @observe.Handle[&@quotes.Quote] raise {
  let handle = @observe.Handle::new(fn(quote : &@quotes.Quote) {
    @observe.Observable::node(quote)
  })
  handle.link_to(Some(quote))
  handle
}

///|
test "asianoptions.cpp::testAllFixingsInThePast" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_moving_market(
      @quotes.make_quote_handle(100.0),
      @quotes.make_quote_handle(0.005),
      @quotes.make_quote_handle(0.01),
      @quotes.make_quote_handle(0.20),
      @daycounters.Actual360::new().to_day_counter(),
    )
    let expiry = today.add_days(14)
    let start = expiry.add_period(@time.Period::new(-1, Years))
    let dates = asian_monthly_fixings(start, 0, 12)
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let arithmetic = asian_discrete_option(
      Arithmetic,
      Put,
      100.0,
      dates,
      expiry,
      running=1200.0,
      past=12,
    )
    arithmetic.set_pricing_engine(
      @asian.MakeMCDiscreteArithmeticAPEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .build(),
    )
    let strike = asian_discrete_option(
      Arithmetic,
      Put,
      100.0,
      dates,
      expiry,
      running=1200.0,
      past=12,
    )
    strike.set_pricing_engine(
      @asian.MakeMCDiscreteArithmeticASEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .build(),
    )
    let geometric = asian_discrete_option(
      Geometric,
      Put,
      100.0,
      dates,
      expiry,
      running=@math.pow(100.0, 12.0),
      past=12,
    )
    geometric.set_pricing_engine(
      @asian.MakeMCDiscreteGeometricAPEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .build(),
    )
    let choi = asian_discrete_option(
      Arithmetic,
      Put,
      100.0,
      dates,
      expiry,
      running=1200.0,
      past=12,
    )
    choi.set_pricing_engine(@asian.ChoiAsianEngine::new(process))
    for date in [today, dates[11]] {
      @observe.Settings::set(evaluation_date=Some(date))
      for option in [arithmetic, strike, geometric] {
        let result = Ok(@valuation.Instrument::npv(option)) catch {
          error => Err(error)
        }
        assert_true(result is Err(@asian.PastFixingsOnly::PastFixingsOnly))
      }
      let result = Ok(@valuation.Instrument::npv(choi)) catch {
        error => Err(error)
      }
      assert_true(result is Err(@base.QlError::Requirement(_)))
    }
  })
}

///|
fn asian_quote_bump(
  quote : @quotes.SimpleQuote,
  initial : Double,
  bump : Double,
  evaluate : () -> Double raise,
) -> Double raise {
  quote.set_value(initial + bump)
  let up = evaluate()
  quote.set_value(initial - bump)
  let down = evaluate()
  quote.set_value(initial)
  (up - down) / (2.0 * bump)
}

///|
fn asian_check_geometric_greeks(discrete : Bool) -> Unit raise {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend = @quotes.SimpleQuote::new(Some(0.04))
    let rate = @quotes.SimpleQuote::new(Some(0.01))
    let vol = @quotes.SimpleQuote::new(Some(0.11))
    let process = asian_moving_market(
      asian_quote(spot),
      asian_quote(dividend),
      asian_quote(rate),
      asian_quote(vol),
      dc,
    )
    for kind in [@valuation.Call, @valuation.Put] {
      for strike in [90.0, 100.0, 110.0] {
        for years in [1, 2] {
          let expiry = today.add_period(@time.Period::new(years, Years))
          let (instrument, option) : (
            &@valuation.Instrument,
            @instruments.OneAssetOption,
          ) = if discrete {
            let dates = Array::makei(years * 4, i => {
              today.add_period(@time.Period::new(3 * (i + 1), Months))
            })
            let option = asian_discrete_option(
              Geometric,
              kind,
              strike,
              dates,
              expiry,
              running=120.0,
              past=1,
            )
            option.set_pricing_engine(
              @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(
                process,
              ),
            )
            (option, option.option)
          } else {
            let option = asian_continuous_option(
              Geometric,
              kind,
              strike,
              expiry,
            )
            option.set_pricing_engine(
              @asian.AnalyticContinuousGeometricAveragePriceAsianEngine::new(
                process,
              ),
            )
            (option, option.option)
          }
          let price = fn() raise { instrument.npv() }
          for q in [0.04, 0.05, 0.06] {
            for r in [0.01, 0.05, 0.15] {
              for v in [0.11, 0.50, 1.20] {
                dividend.set_value(q)
                rate.set_value(r)
                vol.set_value(v)
                let value = price()
                let delta = option.delta()
                let gamma = option.gamma()
                let theta = option.theta()
                let rho = option.rho()
                let dividend_rho = option.dividend_rho()
                let vega = option.vega()
                if value > 100.0 * 1.0e-5 {
                  let delta_bump = asian_quote_bump(
                    spot,
                    100.0,
                    100.0 * 1.0e-4,
                    price,
                  )
                  let gamma_bump = asian_quote_bump(
                    spot,
                    100.0,
                    100.0 * 1.0e-4,
                    fn() raise { option.delta() },
                  )
                  let rho_bump = asian_quote_bump(rate, r, r * 1.0e-4, price)
                  let dividend_rho_bump = asian_quote_bump(
                    dividend,
                    q,
                    q * 1.0e-4,
                    price,
                  )
                  let vega_bump = asian_quote_bump(vol, v, v * 1.0e-4, price)
                  let before = today.add_days(-1)
                  let after = today.add_days(1)
                  @observe.Settings::set(evaluation_date=Some(before))
                  let down = price()
                  @observe.Settings::set(evaluation_date=Some(after))
                  let up = price()
                  @observe.Settings::set(evaluation_date=Some(today))
                  let theta_bump = (up - down) / dc.year_fraction(before, after)
                  for
                    (actual, expected) in [
                      (delta, delta_bump),
                      (gamma, gamma_bump),
                      (theta, theta_bump),
                      (rho, rho_bump),
                      (dividend_rho, dividend_rho_bump),
                      (vega, vega_bump),
                    ] {
                    // QuantLib relativeError scales by the spot.
                    asian_assert_absolute(
                      (actual - expected) / 100.0,
                      0.0,
                      1.0e-5,
                    )
                  }
                }
              }
            }
          }
        }
      }
    }
  })
}

///|
test "asianoptions.cpp::testAnalyticContinuousGeometricAveragePriceGreeks" {
  asian_check_geometric_greeks(false)
}

///|
test "asianoptions.cpp::testAnalyticDiscreteGeometricAveragePriceGreeks" {
  asian_check_geometric_greeks(true)
}

///|
fn asian_vol_curve(
  curve : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let handle = @observe.Handle::new(fn(
    curve : &@equityfx.BlackVolTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(curve))
  handle
}

///|
fn asian_yield_curve(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(curve))
  handle
}

///|
test "asianoptions.cpp::testChoiAsianEngineVsMC" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@time.Period::new(13, Months))
    let dates = asian_monthly_fixings(today, 1, 12)
    let option = asian_discrete_option(
      Arithmetic,
      Call,
      110.0,
      dates,
      expiry,
      running=194.0,
      past=2,
    )
    let nodes = [today, today.add_period(@time.Period::new(3, Months)), expiry]
    let term_process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      asian_yield_curve(
        @yield.InterpolatedZeroCurve::new(nodes, [0.1, 0.0, 0.15], dc),
      ),
      asian_yield_curve(
        @yield.InterpolatedZeroCurve::new(nodes, [0.1, 0.2, 0.05], dc),
      ),
      asian_vol_curve(
        @equityfx.BlackVarianceCurve::new(
          today,
          [today.add_days(1), today.add_days(100), expiry],
          [0.25, 0.5, 0.4],
          dc,
        ),
      ),
    )
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    for
      process in [asian_market(today, 100.0, 0.035, 0.1, 0.5, dc), term_process] {
      option.set_pricing_engine(
        @asian.MakeMCDiscreteArithmeticAPEngine::with_policy(
          process,
          policy,
          @statistics.GenericRiskStatistics::new,
        )
        .with_samples(32000)
        .with_seed(43UL)
        .build(),
      )
      let expected = @valuation.Instrument::npv(option)
      option.set_pricing_engine(
        @asian.ChoiAsianEngine::new(
          process,
          lambda=20.0,
          max_nr_integration_steps=16384,
        ),
      )
      asian_assert_absolute(@valuation.Instrument::npv(option), expected, 0.01)
    }
  })
}

///|
fn asian_levy_fixing_dates(
  today : @time.Date,
  first : Double,
  count : Int32,
) -> Array[@time.Date] raise {
  let dt = 11.0 / 12.0 / (count - 1).to_double()
  Array::makei(count, i => {
    today.add_days(((first + i.to_double() * dt) * 360.0).round().to_int())
  })
}

///|
test "asianoptions.cpp::testMCDiscreteArithmeticAveragePrice" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      90.0,
      0.06,
      0.025,
      0.13,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let mc = @asian.MakeMCDiscreteArithmeticAPEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_samples(2047)
      .with_control_variate(enabled=true)
      .build()
    let fd = @asian.FdBlackScholesAsianEngine::new(
      process,
      t_grid=100,
      x_grid=100,
      a_grid=100,
    )
    let tw = @asian.TurnbullWakemanAsianEngine::new(process)
    let choi = @asian.ChoiAsianEngine::new(
      process,
      lambda=10.0,
      max_nr_integration_steps=16384,
    )
    let counts = [2, 4, 8, 12, 26, 52, 100, 250, 500, 1000]
    let rows = [
      (
        0.0,
        [
          1.3942835683, 1.5852442983, 1.66970673, 1.6980019214, 1.7255070456, 1.7401553533,
          1.7478303712, 1.7490291943, 1.7515113291, 1.7537344885,
        ],
      ),
      (
        1.0 / 12.0,
        [
          1.8496053697, 2.0111495205, 2.0852138818, 2.1105094397, 2.1346526695, 2.147489651,
          2.154728109, 2.1564276565, 2.1594238588, 2.1595367326,
        ],
      ),
      (
        3.0 / 12.0,
        [
          2.63315092584, 2.76723962361, 2.83124836881, 2.84290301412, 2.88179560417,
          2.88447044543, 2.89985329603, 2.90047296063, 2.89813412160, 2.89703362437,
        ],
      ),
    ]
    for (first, prices) in rows {
      for i, count in counts {
        let dates = asian_levy_fixing_dates(today, first, count)
        let option = asian_discrete_option(
          Arithmetic,
          Put,
          87.0,
          dates,
          dates[count - 1],
        )
        option.set_pricing_engine(mc)
        asian_assert_absolute(
          @valuation.Instrument::npv(option),
          prices[i],
          2.0e-2,
        )
        if count < 100 {
          option.set_pricing_engine(fd)
          asian_assert_absolute(
            @valuation.Instrument::npv(option),
            prices[i],
            2.0e-2,
          )
        }
        option.set_pricing_engine(tw)
        asian_assert_absolute(
          @valuation.Instrument::npv(option),
          prices[i],
          3.0e-2,
        )
        if count < 100 {
          option.set_pricing_engine(choi)
          asian_assert_absolute(
            @valuation.Instrument::npv(option),
            prices[i],
            3.0e-2,
          )
        }
      }
    }
  })
}

///|
test "asianoptions.cpp::testMCDiscreteArithmeticAverageStrike" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let process = asian_market(
      today,
      90.0,
      0.06,
      0.025,
      0.13,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let policy = @montecarlo.SingleVariate::from_low_discrepancy(
      @randomnumbers.low_discrepancy(),
    )
    let mc = @asian.MakeMCDiscreteArithmeticASEngine::with_policy(
        process,
        policy,
        @statistics.GenericRiskStatistics::new,
      )
      .with_seed(3456789UL)
      .with_samples(1023)
      .build()
    let counts = [2, 4, 8, 12, 26, 52, 100, 250, 500, 1000]
    let rows = [
      (
        0.0,
        [
          1.51917595129, 1.67940165674, 1.75371215251, 1.77595318693, 1.81430536630,
          1.82269246898, 1.83822402464, 1.83875059026, 1.83750703638, 1.83887181884,
        ],
      ),
      (
        1.0 / 12.0,
        [
          1.51154400089, 1.67103508506, 1.74529684070, 1.76667074564, 1.80528400613,
          1.81400883891, 1.82922901451, 1.82937111773, 1.82826193186, 1.82967846654,
        ],
      ),
      (
        3.0 / 12.0,
        [
          1.49648170891, 1.65443100462, 1.72817806731, 1.74877367895, 1.78733801988,
          1.79624826757, 1.81114186876, 1.81101152587, 1.81002311939, 1.81145760308,
        ],
      ),
    ]
    for (first, prices) in rows {
      for i, count in counts {
        let dates = asian_levy_fixing_dates(today, first, count)
        let option = asian_discrete_option(
          Arithmetic,
          Call,
          87.0,
          dates,
          dates[count - 1],
        )
        option.set_pricing_engine(mc)
        asian_assert_absolute(
          @valuation.Instrument::npv(option),
          prices[i],
          2.0e-2,
        )
      }
    }
  })
}

///|
test "asianoptions.cpp::testTurnbullWakemanAsianEngine" {
  @testkit.with_saved_settings(fn() raise {
    let today = asian_reference_date()
    let dc = @daycounters.Actual360::new().to_day_counter()
    let dates = Array::makei(26, i => {
      today.add_days(
        ((1.0 / 52.0 + i.to_double() * ((0.5 - 1.0 / 52.0) / 25.0)) * 360.0)
        .round()
        .to_int(),
      )
    })
    let expiry = today.add_days(180)
    let dividend = asian_flat_rate(today, 0.05, dc)
    let rate = asian_flat_rate(today, 0.05, dc)
    let d_spot = 0.001
    let rows = [
      (80.0, [19.5152, 19.5063, 19.5885], [0.0090, 0.0001, 0.0823]),
      (90.0, [10.1437, 9.8313, 10.7062], [0.3906, 0.0782, 0.9531]),
      (100.0, [3.2700, 2.2819, 4.3370], [3.2700, 2.2819, 4.3370]),
      (110.0, [0.5515, 0.1314, 1.2429], [10.3046, 9.8845, 10.9960]),
      (120.0, [0.0479, 0.0016, 0.2547], [19.5541, 19.5078, 19.7609]),
    ]
    for slope_index, slope in [0.0, 0.005, -0.005] {
      let vol = if slope == 0.0 {
        asian_flat_vol(today, 0.2, dc)
      } else {
        let vols = Array::makei(26, i => {
          0.2 - 25.0 * slope + i.to_double() * slope
        })
        asian_vol_curve(
          @equityfx.BlackVarianceCurve::new(
            today,
            dates,
            vols,
            dc,
            force_monotone_variance=slope > 0.0,
          ),
        )
      }
      let engine = fn(spot) raise {
        @asian.TurnbullWakemanAsianEngine::new(
          @equity.GeneralizedBlackScholesProcess::new(
            @quotes.make_quote_handle(spot),
            dividend,
            rate,
            vol,
          ),
        )
      }
      let center = engine(100.0)
      let up = engine(100.0 + d_spot)
      let down = engine(100.0 - d_spot)
      for (strike, calls, puts) in rows {
        for
          (kind, expected) in [
            (@valuation.Call, calls[slope_index]),
            (@valuation.Put, puts[slope_index]),
          ] {
          let option = asian_discrete_option(
            Arithmetic,
            kind,
            strike,
            dates,
            expiry,
          )
          option.set_pricing_engine(center)
          let price = @valuation.Instrument::npv(option)
          let delta = option.option.delta()
          let gamma = option.option.gamma()
          asian_assert_absolute(price, expected, 2.5e-3)
          option.set_pricing_engine(up)
          let higher = @valuation.Instrument::npv(option)
          option.set_pricing_engine(down)
          let lower = @valuation.Instrument::npv(option)
          asian_assert_absolute(
            delta,
            (higher - lower) / (2.0 * d_spot),
            1.0e-6,
          )
          asian_assert_absolute(
            gamma,
            (higher + lower - 2.0 * price) / (d_spot * d_spot),
            1.0e-6,
          )
        }
      }
    }
  })
}
