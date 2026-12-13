// Ported from QuantLib v1.44 test-suite/barrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2003, 2004, 2005, 2007, 2008 StatPro Italia srl
// Copyright (C) 2004 Ferdinando Ametrano
// Copyright (C) 2013 Yue Tian
// Copyright (C) 2014 Thema Consulting SA

///|
test "barrieroption.cpp::testImpliedVolatility" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 11)
    let maturity = today.add_period(@time.Period::new(1, Years))
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.make_quote_handle(100.0)
    let dividend_yield = double_barrier_flat_yield(today, 0.0, dc)
    let risk_free = double_barrier_flat_yield(today, 0.05, dc)
    let dummy_process = double_barrier_flat_process(
      today, spot, dividend_yield, risk_free, 0.0, dc,
    )
    let dividend_date = today.add_period(@time.Period::new(6, Months))
    let dividends = @cashflows.dividend_vector([dividend_date], [10.0])
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 105.0)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let rows : Array[(@instruments.Barrier, Double, Double, Double)] = [
      (DownOut, 90.0, 1.0, 8.0),
      (UpOut, 110.0, 1.0, 12.0),
      (DownIn, 90.0, 5.0, 9.0),
      (UpIn, 110.0, 5.0, 8.0),
    ]
    for row in rows {
      let (kind, barrier, target_without_dividends, target_with_dividends) = row
      let option = @options.BarrierOption::new(
        kind, barrier, 5.0, payoff, exercise,
      )
      let implied_vol = @barrier.barrier_option_implied_volatility(
        option,
        target_without_dividends,
        dummy_process,
        accuracy=1.0e-6,
      )

      let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
          @observe.Observable::node(structure)
        },
      )
      let curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
        today, calendar, implied_vol, dc,
      )
      volatility.link_to(Some(curve))
      let process = @equity.GeneralizedBlackScholesProcess::new(
        spot, dividend_yield, risk_free, volatility,
      )
      option.set_pricing_engine(@barrier.AnalyticBarrierEngine::new(process))
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        target_without_dividends,
        atol=1.0e-5,
        rtol=0.0,
      )

      let implied_vol = @barrier.barrier_option_implied_volatility_with_dividends(
        option,
        target_with_dividends,
        dummy_process,
        dividends,
        accuracy=1.0e-6,
      )
      let curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
        today, calendar, implied_vol, dc,
      )
      volatility.link_to(Some(curve))
      option.set_pricing_engine(
        @barrier.FdBlackScholesBarrierEngine::with_dividends(process, dividends),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        target_with_dividends,
        atol=1.0e-5,
        rtol=0.0,
      )
    }
  })
}

///|
fn barrier_vol_handle(
  curve : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn barrier_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn check_barrier_call_values(
  rows : Array[(@instruments.Barrier, Double, Double, Double, Double, Double)],
  spot : Double,
  q : Double,
  r : Double,
  seed : UInt64,
  analytic_tolerance : Double,
  mc_relative_tolerance : Double,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::todays_date()
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let dividend = double_barrier_flat_yield(today, q, dc)
    let risk_free = double_barrier_flat_yield(today, r, dc)
    let sigma = @quotes.SimpleQuote::new(Some(0.10))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let vol = barrier_vol_handle(
      @equityfx.BlackConstantVol::with_reference_date_quote(
        today,
        calendar,
        @quotes.quote_handle(sigma),
        dc,
      ),
    )
    let underlying = @quotes.make_quote_handle(spot)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    for (kind, volatility, strike, barrier, call_value, _) in rows {
      sigma.set_value(volatility)
      let process = @equity.GeneralizedBlackScholesProcess::new(
        underlying, dividend, risk_free, vol,
      )
      let option = @options.BarrierOption::new(
        kind,
        barrier,
        0.0,
        @instruments.PlainVanillaPayoff::new(Call, strike),
        exercise,
      )
      option.set_pricing_engine(@barrier.AnalyticBarrierEngine::new(process))
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        call_value,
        atol=analytic_tolerance,
        rtol=0.0,
      )
      option.set_pricing_engine(
        @barrier.MakeMCBarrierEngine::new(process)
        .withLowDiscrepancy()
        .withStepsPerYear(1)
        .withBrownianBridge()
        .withSamples(131071)
        .withMaxSamples(1048575)
        .withSeed(seed)
        .build(),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        call_value,
        atol=0.0,
        rtol=mc_relative_tolerance,
      )
    }
  })
}

///|
test "barrieroption.cpp::testBabsiriValues" {
  check_barrier_call_values(
    [
      (@instruments.DownIn, 0.10, 100.0, 90.0, 0.07187, 0.0),
      (@instruments.DownIn, 0.15, 100.0, 90.0, 0.60638, 0.0),
      (@instruments.DownIn, 0.20, 100.0, 90.0, 1.64005, 0.0),
      (@instruments.DownIn, 0.25, 100.0, 90.0, 2.98495, 0.0),
      (@instruments.DownIn, 0.30, 100.0, 90.0, 4.50952, 0.0),
      (@instruments.UpIn, 0.10, 100.0, 110.0, 4.79148, 0.0),
      (@instruments.UpIn, 0.15, 100.0, 110.0, 7.08268, 0.0),
      (@instruments.UpIn, 0.20, 100.0, 110.0, 9.11008, 0.0),
      (@instruments.UpIn, 0.25, 100.0, 110.0, 11.06148, 0.0),
      (@instruments.UpIn, 0.30, 100.0, 110.0, 12.98351, 0.0),
    ],
    100.0,
    0.02,
    0.05,
    5UL,
    1.0e-5,
    2.0e-2,
  )
}

///|
test "barrieroption.cpp::testBeagleholeValues" {
  check_barrier_call_values(
    [(@instruments.DownOut, 0.50, 50.0, 45.0, 5.477, 0.0)],
    50.0,
    0.0,
    @math.ln(1.1),
    10UL,
    1.0e-3,
    0.01,
  )
}

///|
test "barrieroption.cpp::testParity" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let process = double_barrier_flat_process(
      today,
      @quotes.make_quote_handle(100.0),
      double_barrier_flat_yield(today, 0.0, dc),
      double_barrier_flat_yield(today, 0.01, dc),
      0.20,
      dc,
    )
    let exercise = @valuation.EuropeanExercise::new(
      today.add_period(@time.Period::new(6, Months)),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 100.0)
    let knock_in = @options.BarrierOption::new(
      DownIn,
      90.0,
      0.0,
      payoff,
      exercise,
    )
    let knock_out = @options.BarrierOption::new(
      DownOut,
      90.0,
      0.0,
      payoff,
      exercise,
    )
    let european = @options.VanillaOption::new(payoff, exercise)
    let engine = @barrier.AnalyticBarrierEngine::new(process)
    knock_in.set_pricing_engine(engine)
    knock_out.set_pricing_engine(engine)
    european.set_pricing_engine(
      @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    )
    let check = () => {
      @testkit.assert_golden(
        @valuation.Instrument::npv(knock_in) +
        @valuation.Instrument::npv(knock_out),
        @valuation.Instrument::npv(european),
        atol=1.0e-7,
        rtol=0.0,
      )
    }
    check()
    let target = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let business_dc = @daycounters.Business252::new(calendar=target).to_day_counter()
    let null_calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    process
    .black_volatility()
    .link_to(
      Some(
        @equityfx.BlackConstantVol::new(today, null_calendar, 0.20, business_dc),
      ),
    )
    check()
  })
}

///|
test "barrieroption.cpp::testPutCallSymmetry" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2015, 9, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(None)
    let underlying = @quotes.quote_handle(spot)
    let zero = double_barrier_flat_yield(today, 0.0, dc)
    let rate = double_barrier_flat_yield(today, 0.01, dc)
    let call_process = double_barrier_flat_process(
      today, underlying, zero, rate, 0.25, dc,
    )
    let put_process = @equity.GeneralizedBlackScholesProcess::new(
      underlying,
      rate,
      zero,
      call_process.black_volatility(),
    )
    let call_engine = @barrier.AnalyticBarrierEngine::new(call_process)
    let put_engine = @barrier.AnalyticBarrierEngine::new(put_process)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(360))
    let rows = [
      (
        90.0,
        95.0,
        @instruments.DownOut,
        111.11111,
        105.26315,
        @instruments.UpOut,
      ),
      (
        95.0,
        95.0,
        @instruments.DownOut,
        105.26315,
        105.26315,
        @instruments.UpOut,
      ),
      (100.0, 95.0, @instruments.DownOut, 100.0, 105.26315, @instruments.UpOut),
      (
        105.0,
        95.0,
        @instruments.DownOut,
        95.23809,
        105.26315,
        @instruments.UpOut,
      ),
      (
        110.0,
        95.0,
        @instruments.DownOut,
        90.90909,
        105.26315,
        @instruments.UpOut,
      ),
      (
        90.0,
        120.0,
        @instruments.UpOut,
        111.11111,
        83.33333,
        @instruments.DownOut,
      ),
      (
        95.0,
        120.0,
        @instruments.UpOut,
        105.26315,
        83.33333,
        @instruments.DownOut,
      ),
      (100.0, 120.0, @instruments.UpOut, 100.0, 83.33333, @instruments.DownOut),
      (
        105.0,
        120.0,
        @instruments.UpOut,
        95.23809,
        83.33333,
        @instruments.DownOut,
      ),
      (
        110.0,
        120.0,
        @instruments.UpOut,
        90.90909,
        83.33333,
        @instruments.DownOut,
      ),
    ]
    for (ck, ch, ct, pk, ph, pt) in rows {
      let put = @options.BarrierOption::new(
        pt,
        ph,
        0.0,
        @instruments.PlainVanillaPayoff::new(Put, pk),
        exercise,
      )
      let call = @options.BarrierOption::new(
        ct,
        ch,
        0.0,
        @instruments.PlainVanillaPayoff::new(Call, ck),
        exercise,
      )
      put.set_pricing_engine(put_engine)
      call.set_pricing_engine(call_engine)
      spot.set_value(100.0)
      @testkit.assert_golden(
        @valuation.Instrument::npv(put),
        pk / 100.0 * @valuation.Instrument::npv(call),
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
fn check_haug_price(
  option : @options.BarrierOption,
  engine : &@options.BarrierOptionEngine,
  valid : Bool,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  option.set_pricing_engine(engine)
  if valid {
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      expected,
      atol=tolerance,
      rtol=0.0,
    )
  } else {
    let result = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(_),
      msg="expected barrier option pricing to raise",
    )
  }
}

///|
test "barrieroption.cpp::testHaugValues" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::todays_date()
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = 100.0
    let dividend = double_barrier_flat_yield(today, 0.04, dc)
    let risk_free = double_barrier_flat_yield(today, 0.08, dc)
    let expiry = today.add_days(180) // 0.50 years on Actual/360
    let tolerance = 1.0e-4
    // Barrier type, level, rebate, payoff, exercise, strike, volatility, expected NPV.
    let rows : Array[
      (
        @instruments.Barrier,
        Double,
        Double,
        @valuation.OptionType,
        @valuation.ExerciseType,
        Double,
        Double,
        Double,
      ),
    ] = [
      (DownOut, 95.0, 3.0, Call, European, 90.0, 0.25, 9.0246),
      (DownOut, 95.0, 3.0, Call, European, 100.0, 0.25, 6.7924),
      (DownOut, 95.0, 3.0, Call, European, 110.0, 0.25, 4.8759),
      (DownOut, 100.0, 3.0, Call, European, 90.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Call, European, 100.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Call, European, 110.0, 0.25, 3.0000),
      (UpOut, 105.0, 3.0, Call, European, 90.0, 0.25, 2.6789),
      (UpOut, 105.0, 3.0, Call, European, 100.0, 0.25, 2.3580),
      (UpOut, 105.0, 3.0, Call, European, 110.0, 0.25, 2.3453),
      (DownIn, 95.0, 3.0, Call, European, 90.0, 0.25, 7.7627),
      (DownIn, 95.0, 3.0, Call, European, 100.0, 0.25, 4.0109),
      (DownIn, 95.0, 3.0, Call, European, 110.0, 0.25, 2.0576),
      (DownIn, 100.0, 3.0, Call, European, 90.0, 0.25, 13.8333),
      (DownIn, 100.0, 3.0, Call, European, 100.0, 0.25, 7.8494),
      (DownIn, 100.0, 3.0, Call, European, 110.0, 0.25, 3.9795),
      (UpIn, 105.0, 3.0, Call, European, 90.0, 0.25, 14.1112),
      (UpIn, 105.0, 3.0, Call, European, 100.0, 0.25, 8.4482),
      (UpIn, 105.0, 3.0, Call, European, 110.0, 0.25, 4.5910),
      (DownOut, 95.0, 3.0, Call, European, 90.0, 0.30, 8.8334),
      (DownOut, 95.0, 3.0, Call, European, 100.0, 0.30, 7.0285),
      (DownOut, 95.0, 3.0, Call, European, 110.0, 0.30, 5.4137),
      (DownOut, 100.0, 3.0, Call, European, 90.0, 0.30, 3.0000),
      (DownOut, 100.0, 3.0, Call, European, 100.0, 0.30, 3.0000),
      (DownOut, 100.0, 3.0, Call, European, 110.0, 0.30, 3.0000),
      (UpOut, 105.0, 3.0, Call, European, 90.0, 0.30, 2.6341),
      (UpOut, 105.0, 3.0, Call, European, 100.0, 0.30, 2.4389),
      (UpOut, 105.0, 3.0, Call, European, 110.0, 0.30, 2.4315),
      (DownIn, 95.0, 3.0, Call, European, 90.0, 0.30, 9.0093),
      (DownIn, 95.0, 3.0, Call, European, 100.0, 0.30, 5.1370),
      (DownIn, 95.0, 3.0, Call, European, 110.0, 0.30, 2.8517),
      (DownIn, 100.0, 3.0, Call, European, 90.0, 0.30, 14.8816),
      (DownIn, 100.0, 3.0, Call, European, 100.0, 0.30, 9.2045),
      (DownIn, 100.0, 3.0, Call, European, 110.0, 0.30, 5.3043),
      (UpIn, 105.0, 3.0, Call, European, 90.0, 0.30, 15.2098),
      (UpIn, 105.0, 3.0, Call, European, 100.0, 0.30, 9.7278),
      (UpIn, 105.0, 3.0, Call, European, 110.0, 0.30, 5.8350),
      (DownOut, 95.0, 3.0, Put, European, 90.0, 0.25, 2.2798),
      (DownOut, 95.0, 3.0, Put, European, 100.0, 0.25, 2.2947),
      (DownOut, 95.0, 3.0, Put, European, 110.0, 0.25, 2.6252),
      (DownOut, 100.0, 3.0, Put, European, 90.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Put, European, 100.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Put, European, 110.0, 0.25, 3.0000),
      (UpOut, 105.0, 3.0, Put, European, 90.0, 0.25, 3.7760),
      (UpOut, 105.0, 3.0, Put, European, 100.0, 0.25, 5.4932),
      (UpOut, 105.0, 3.0, Put, European, 110.0, 0.25, 7.5187),
      (DownIn, 95.0, 3.0, Put, European, 90.0, 0.25, 2.9586),
      (DownIn, 95.0, 3.0, Put, European, 100.0, 0.25, 6.5677),
      (DownIn, 95.0, 3.0, Put, European, 110.0, 0.25, 11.9752),
      (DownIn, 100.0, 3.0, Put, European, 90.0, 0.25, 2.2845),
      (DownIn, 100.0, 3.0, Put, European, 100.0, 0.25, 5.9085),
      (DownIn, 100.0, 3.0, Put, European, 110.0, 0.25, 11.6465),
      (UpIn, 105.0, 3.0, Put, European, 90.0, 0.25, 1.4653),
      (UpIn, 105.0, 3.0, Put, European, 100.0, 0.25, 3.3721),
      (UpIn, 105.0, 3.0, Put, European, 110.0, 0.25, 7.0846),
      (DownOut, 95.0, 3.0, Put, European, 90.0, 0.30, 2.4170),
      (DownOut, 95.0, 3.0, Put, European, 100.0, 0.30, 2.4258),
      (DownOut, 95.0, 3.0, Put, European, 110.0, 0.30, 2.6246),
      (DownOut, 100.0, 3.0, Put, European, 90.0, 0.30, 3.0000),
      (DownOut, 100.0, 3.0, Put, European, 100.0, 0.30, 3.0000),
      (DownOut, 100.0, 3.0, Put, European, 110.0, 0.30, 3.0000),
      (UpOut, 105.0, 3.0, Put, European, 90.0, 0.30, 4.2293),
      (UpOut, 105.0, 3.0, Put, European, 100.0, 0.30, 5.8032),
      (UpOut, 105.0, 3.0, Put, European, 110.0, 0.30, 7.5649),
      (DownIn, 95.0, 3.0, Put, European, 90.0, 0.30, 3.8769),
      (DownIn, 95.0, 3.0, Put, European, 100.0, 0.30, 7.7989),
      (DownIn, 95.0, 3.0, Put, European, 110.0, 0.30, 13.3078),
      (DownIn, 100.0, 3.0, Put, European, 90.0, 0.30, 3.3328),
      (DownIn, 100.0, 3.0, Put, European, 100.0, 0.30, 7.2636),
      (DownIn, 100.0, 3.0, Put, European, 110.0, 0.30, 12.9713),
      (UpIn, 105.0, 3.0, Put, European, 90.0, 0.30, 2.0658),
      (UpIn, 105.0, 3.0, Put, European, 100.0, 0.30, 4.4226),
      (UpIn, 105.0, 3.0, Put, European, 110.0, 0.30, 8.3686),
      (DownOut, 95.0, 0.0, Call, American, 90.0, 0.25, 10.4655),
      (DownOut, 95.0, 0.0, Call, American, 100.0, 0.25, 4.5159),
      (DownOut, 95.0, 0.0, Call, American, 110.0, 0.25, 2.5971),
      (DownOut, 100.0, 3.0, Call, American, 90.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Call, American, 100.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Call, American, 110.0, 0.25, 3.0000),
      (UpOut, 105.0, 0.0, Call, American, 90.0, 0.25, 11.8076),
      (UpOut, 105.0, 0.0, Call, American, 100.0, 0.25, 3.3993),
      (UpOut, 105.0, 3.0, Call, American, 110.0, 0.25, 2.3457),
      (DownOut, 95.0, 3.0, Put, American, 90.0, 0.25, 2.2795),
      (DownOut, 95.0, 0.0, Put, American, 100.0, 0.25, 3.3512),
      (DownOut, 95.0, 0.0, Put, American, 110.0, 0.25, 11.5773),
      (DownOut, 100.0, 3.0, Put, American, 90.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Put, American, 100.0, 0.25, 3.0000),
      (DownOut, 100.0, 3.0, Put, American, 110.0, 0.25, 3.0000),
      (UpOut, 105.0, 0.0, Put, American, 90.0, 0.25, 1.4763),
      (UpOut, 105.0, 0.0, Put, American, 100.0, 0.25, 3.3001),
      (UpOut, 105.0, 0.0, Put, American, 110.0, 0.25, 10.0000),
      (DownIn, 95.0, 3.0, Call, American, 90.0, 0.25, 7.7615),
      (DownIn, 95.0, 3.0, Call, American, 100.0, 0.25, 4.0118),
      (DownIn, 95.0, 3.0, Call, American, 110.0, 0.25, 2.0544),
      (DownIn, 100.0, 3.0, Call, American, 90.0, 0.25, 13.8308),
      (UpIn, 105.0, 3.0, Call, American, 90.0, 0.25, 14.1150),
      (UpIn, 105.0, 3.0, Call, American, 110.0, 0.25, 4.5900),
    ]
    for (kind, level, rebate, side, style, strike, vol, expected) in rows {
      let payoff = @instruments.PlainVanillaPayoff::new(side, strike)
      let exercise : &@valuation.Exercise = if style == @valuation.European {
        @valuation.EuropeanExercise::new(expiry) as &@valuation.Exercise
      } else {
        @valuation.AmericanExercise::from_latest(expiry) as &@valuation.Exercise
      }
      let underlying = @quotes.SimpleQuote::new(Some(spot))
      let process = double_barrier_flat_process(
        today,
        @quotes.quote_handle(underlying),
        dividend,
        risk_free,
        vol,
        dc,
      )
      for
        (zero_spot, triggered) in [(false, false), (true, false), (false, true)] {
        underlying.set_value(if zero_spot { 0.0 } else { spot })
        let barrier = if triggered {
          match kind {
            DownIn | DownOut => spot * 1.01
            UpIn | UpOut => spot * 0.99
          }
        } else {
          level
        }
        let option = @options.BarrierOption::new(
          kind, barrier, rebate, payoff, exercise,
        )
        let valid = !zero_spot && !triggered
        let european = valid && style == @valuation.European
        check_haug_price(
          option,
          @barrier.AnalyticBarrierEngine::new(process),
          european,
          expected,
          tolerance,
        )
        check_haug_price(
          option,
          @barrier.FdBlackScholesBarrierEngine::new(
            process,
            t_grid=200,
            x_grid=400,
          ),
          european,
          expected,
          5.0e-3,
        )
        check_haug_price(
          option,
          @barrier.BinomialBarrierEngine::crr(process, 400),
          valid,
          expected,
          1.1e-2,
        )
        check_haug_price(
          option,
          @barrier.BinomialBarrierEngine::crr(process, 400, option_factory=(
            args,
            p,
            grid,
          ) => @barrier.DiscretizedDermanKaniBarrierOption::new(args, p, grid~)),
          valid,
          expected,
          4.0e-2,
        )
      }
    }
  })
}

///|
test "barrieroption.cpp::testLocalVolAndHestonComparison" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2002, 7, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let expiries = [13, 41, 75, 165, 256, 345, 524, 703].map(days => {
      today.add_days(days)
    })
    let dates = [today] + expiries
    let rates = [
      0.0357, 0.0357, 0.0349, 0.0341, 0.0355, 0.0359, 0.0368, 0.0386, 0.0401,
    ]
    let risk_free = barrier_yield_handle(
      @yield.InterpolatedZeroCurve::new(dates, rates, dc),
    )
    let dividend = double_barrier_flat_yield(today, 0.0, dc)
    let spot = @quotes.make_quote_handle(4500.0)
    let strikes : Array[Double] = [
      100, 500, 2000, 3400, 3600, 3800, 4000, 4200, 4400, 4500, 4600, 4800, 5000,
      5200, 5400, 5600, 7500, 10000, 20000, 30000,
    ]
    let vols = @linear_algebra.Matrix::from_rows([
      [
        1.015873, 1.015873, 1.015873, 0.89729, 0.796493, 0.730914, 0.631335, 0.568895,
      ],
      [
        0.711309, 0.711309, 0.711309, 0.641309, 0.635593, 0.583653, 0.508045, 0.463182,
      ],
      [
        0.516034, 0.500534, 0.500534, 0.500534, 0.448706, 0.416661, 0.375470, 0.353442,
      ],
      [
        0.516034, 0.482263, 0.447713, 0.387703, 0.355064, 0.337438, 0.316966, 0.306859,
      ],
      [
        0.497587, 0.464373, 0.430764, 0.374052, 0.344336, 0.328607, 0.310619, 0.301865,
      ],
      [
        0.479511, 0.446815, 0.414194, 0.361010, 0.334204, 0.320301, 0.304664, 0.297180,
      ],
      [
        0.461866, 0.429645, 0.398092, 0.348638, 0.324680, 0.312512, 0.299082, 0.292785,
      ],
      [
        0.444801, 0.413014, 0.382634, 0.337026, 0.315788, 0.305239, 0.293855, 0.288660,
      ],
      [
        0.428604, 0.397219, 0.368109, 0.326282, 0.307555, 0.298483, 0.288972, 0.284791,
      ],
      [
        0.420971, 0.389782, 0.361317, 0.321274, 0.303697, 0.295302, 0.286655, 0.282948,
      ],
      [
        0.413749, 0.382754, 0.354917, 0.316532, 0.300016, 0.292251, 0.284420, 0.281164,
      ],
      [
        0.400889, 0.370272, 0.343525, 0.307904, 0.293204, 0.286549, 0.280189, 0.277767,
      ],
      [
        0.390685, 0.360399, 0.334344, 0.300507, 0.287149, 0.281380, 0.276271, 0.274588,
      ],
      [
        0.383477, 0.353434, 0.327580, 0.294408, 0.281867, 0.276746, 0.272655, 0.271617,
      ],
      [
        0.379106, 0.349214, 0.323160, 0.289618, 0.277362, 0.272641, 0.269332, 0.268846,
      ],
      [
        0.377073, 0.347258, 0.320776, 0.286077, 0.273617, 0.269057, 0.266293, 0.266265,
      ],
      [
        0.399925, 0.369232, 0.338895, 0.289042, 0.265509, 0.255589, 0.249308, 0.249665,
      ],
      [
        0.423432, 0.406891, 0.373720, 0.314667, 0.281009, 0.263281, 0.246451, 0.242166,
      ],
      [
        0.453704, 0.453704, 0.453704, 0.381255, 0.334578, 0.305527, 0.268909, 0.251367,
      ],
      [
        0.517748, 0.517748, 0.517748, 0.416577, 0.364770, 0.331595, 0.287423, 0.264285,
      ],
    ])
    let surface = @equityfx.BlackVarianceSurface::new(
      today, calendar, expiries, strikes, vols, dc,
    )
    surface.set_interpolation(@interpolations.Bicubic::interpolate)
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot,
      dividend,
      risk_free,
      barrier_vol_handle(surface),
    )
    let model = @equity_models.HestonModel::new(
      @heston_hybrid.HestonProcess::new(
        risk_free, dividend, spot, 0.195662, 5.6628, 0.0745911, 1.1619, -0.511493,
      ),
    )
    let option = @options.BarrierOption::new(
      DownOut,
      3000.0,
      100.0,
      @instruments.PlainVanillaPayoff::new(Put, spot.get().value()),
      @valuation.EuropeanExercise::new(
        today.add_period(@time.Period::new(20, Months)),
      ),
    )
    option.set_pricing_engine(
      @barrier.FdHestonBarrierEngine::new(
        model,
        t_grid=100,
        x_grid=400,
        v_grid=50,
      ),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      111.5,
      atol=0.0,
      rtol=0.01,
    )
    option.set_pricing_engine(
      @barrier.FdBlackScholesBarrierEngine::new(
        process,
        t_grid=100,
        x_grid=400,
        damping_steps=0,
        scheme_desc=@solvers.FdmSchemeDesc::douglas(),
        local_vol=true,
        illegal_local_vol_overwrite=0.35,
      ),
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      132.8,
      atol=0.0,
      rtol=0.01,
    )
  })
}

///|
fn dividend_barrier_process(
  today : @time.Date,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  double_barrier_flat_process(
    today,
    @quotes.make_quote_handle(100.0),
    double_barrier_flat_yield(today, 0.0, dc),
    double_barrier_flat_yield(today, 0.05, dc),
    0.02,
    dc,
  )
}

///|
test "barrieroption.cpp::testDividendBarrierOption" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = today.add_period(@time.Period::new(1, Years))
    let process = dividend_barrier_process(today)
    let div_date = today.add_period(@time.Period::new(6, Months))
    let dividends = @cashflows.dividend_vector([div_date], [30.0])
    let schemes = [
      @solvers.FdmSchemeDesc::douglas(),
      @solvers.FdmSchemeDesc::crank_nicolson(),
      @solvers.FdmSchemeDesc::tr_bdf2(),
      @solvers.FdmSchemeDesc::craig_sneyd(),
      @solvers.FdmSchemeDesc::hundsdorfer(),
      @solvers.FdmSchemeDesc::method_of_lines(),
    ]
    let engines : Array[&@options.BarrierOptionEngine] = []
    for scheme in schemes {
      engines.push(
        @barrier.FdBlackScholesBarrierEngine::with_dividends(
          process,
          dividends,
          t_grid=100,
          x_grid=100,
          damping_steps=0,
          scheme_desc=scheme,
        ),
      )
    }
    let model = double_barrier_heston_model(process, 0.02, 0.005)
    engines.push(
      @barrier.FdHestonBarrierEngine::with_dividends(
        model,
        dividends,
        t_grid=50,
        x_grid=101,
        v_grid=3,
      ),
    )
    let risk_free = process.risk_free_rate().get()
    let df = risk_free.discount(maturity)
    let div_df = risk_free.discount(div_date)
    let payoff = @instruments.PlainVanillaPayoff::new(Put, 105.0)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let rows = [
      (@instruments.DownOut, 80.0, div_df * 5.0),
      (
        @instruments.UpOut,
        120.0,
        @valuation.Payoff::evaluate(payoff, (100.0 - 30.0 * div_df) / df) * df,
      ),
      (@instruments.DownIn, 80.0, 29.154),
      (@instruments.UpIn, 120.0, 4.765),
    ]
    for (kind, level, expected) in rows {
      for engine in engines {
        let option = @options.BarrierOption::new(
          kind, level, 5.0, payoff, exercise,
        )
        option.set_pricing_engine(engine)
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=0.0,
          rtol=2.0e-4,
        )
      }
    }
  })
}

///|
test "barrieroption.cpp::testDividendBarrierOptionWithDividendsPastMaturity" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = dividend_barrier_process(today)
    let maturity = today.add_period(@time.Period::new(1, Years))
    let dividends = @cashflows.dividend_vector(
      [today.add_period(@time.Period::new(18, Months))],
      [30.0],
    )
    let model = double_barrier_heston_model(process, 0.02, 0.005)
    let engines : Array[
      (&@options.BarrierOptionEngine, &@options.BarrierOptionEngine),
    ] = [
      (
        @barrier.FdBlackScholesBarrierEngine::new(
          process,
          t_grid=100,
          x_grid=100,
          scheme_desc=@solvers.FdmSchemeDesc::douglas(),
        ),
        @barrier.FdBlackScholesBarrierEngine::with_dividends(
          process,
          dividends,
          t_grid=100,
          x_grid=100,
          scheme_desc=@solvers.FdmSchemeDesc::douglas(),
        ),
      ),
      (
        @barrier.FdHestonBarrierEngine::new(
          model,
          t_grid=50,
          x_grid=101,
          v_grid=3,
        ),
        @barrier.FdHestonBarrierEngine::with_dividends(
          model,
          dividends,
          t_grid=50,
          x_grid=101,
          v_grid=3,
        ),
      ),
    ]
    let payoff = @instruments.PlainVanillaPayoff::new(Put, 105.0)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    for
      (kind, level) in [
        (@instruments.DownOut, 90.0),
        (@instruments.UpOut, 110.0),
      ] {
      for (plain, with_dividends) in engines {
        let option = @options.BarrierOption::new(
          kind, level, 5.0, payoff, exercise,
        )
        option.set_pricing_engine(plain)
        let expected = @valuation.Instrument::npv(option)
        option.set_pricing_engine(with_dividends)
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=1.0e-12,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "barrieroption.cpp::testLowVolatility" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = today.add_period(@time.Period::new(1, Years))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let q = @quotes.SimpleQuote::new(None)
    let r = @quotes.SimpleQuote::new(None)
    let process = double_barrier_flat_process(
      today,
      @quotes.make_quote_handle(100.0),
      barrier_yield_handle(
        @yield.FlatForward::new(today, @quotes.quote_handle(q), day_counter=dc),
      ),
      barrier_yield_handle(
        @yield.FlatForward::new(today, @quotes.quote_handle(r), day_counter=dc),
      ),
      1.0e-7,
      dc,
    )
    let engine = @barrier.AnalyticBarrierEngine::new(process)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let rows = [
      (105.0, @valuation.Put, 107.0, @instruments.UpOut, 4.0, 0.03, 0.01, 3.0),
      (109.0, @valuation.Put, 107.0, @instruments.UpOut, 4.0, 0.03, 0.01, 7.0),
      (100.0, @valuation.Put, 107.0, @instruments.UpOut, 4.0, 0.03, 0.01, 0.0),
      (99.0, @valuation.Put, 101.0, @instruments.UpOut, 4.0, 0.03, 0.01, 4.0),
      (105.0, @valuation.Put, 101.0, @instruments.UpOut, 4.0, 0.03, 0.01, 4.0),
      (105.0, @valuation.Call, 107.0, @instruments.UpOut, 4.0, 0.03, 0.01, 0.0),
      (109.0, @valuation.Call, 107.0, @instruments.UpOut, 4.0, 0.03, 0.01, 0.0),
      (100.0, @valuation.Call, 107.0, @instruments.UpOut, 4.0, 0.03, 0.01, 2.0),
      (105.0, @valuation.Call, 101.0, @instruments.UpOut, 4.0, 0.03, 0.01, 4.0),
      (99.0, @valuation.Call, 101.0, @instruments.UpOut, 4.0, 0.03, 0.01, 4.0),
      (105.0, @valuation.Put, 107.0, @instruments.UpIn, 4.0, 0.03, 0.0, 4.0),
      (109.0, @valuation.Put, 107.0, @instruments.UpIn, 4.0, 0.03, 0.0, 4.0),
      (105.0, @valuation.Put, 101.0, @instruments.UpIn, 4.0, 0.03, 0.0, 2.0),
      (100.0, @valuation.Put, 101.0, @instruments.UpIn, 4.0, 0.03, 0.0, 0.0),
      (102.0, @valuation.Put, 101.0, @instruments.UpIn, 4.0, 0.03, 0.0, 0.0),
      (105.0, @valuation.Call, 107.0, @instruments.UpIn, 4.0, 0.03, 0.0, 4.0),
      (109.0, @valuation.Call, 107.0, @instruments.UpIn, 4.0, 0.03, 0.0, 4.0),
      (105.0, @valuation.Call, 101.0, @instruments.UpIn, 4.0, 0.03, 0.0, 0.0),
      (100.0, @valuation.Call, 101.0, @instruments.UpIn, 4.0, 0.03, 0.0, 3.0),
      (102.0, @valuation.Call, 101.0, @instruments.UpIn, 4.0, 0.03, 0.0, 1.0),
      (91.0, @valuation.Put, 93.0, @instruments.DownOut, 4.0, 0.01, 0.03, 0.0),
      (95.0, @valuation.Put, 93.0, @instruments.DownOut, 4.0, 0.01, 0.03, 0.0),
      (100.0, @valuation.Put, 93.0, @instruments.DownOut, 4.0, 0.01, 0.03, 2.0),
      (97.0, @valuation.Put, 99.0, @instruments.DownOut, 4.0, 0.01, 0.03, 4.0),
      (101.0, @valuation.Put, 99.0, @instruments.DownOut, 4.0, 0.01, 0.03, 4.0),
      (91.0, @valuation.Call, 93.0, @instruments.DownOut, 4.0, 0.01, 0.03, 7.0),
      (95.0, @valuation.Call, 93.0, @instruments.DownOut, 4.0, 0.01, 0.03, 3.0),
      (100.0, @valuation.Call, 93.0, @instruments.DownOut, 4.0, 0.01, 0.03, 0.0),
      (95.0, @valuation.Call, 99.0, @instruments.DownOut, 4.0, 0.01, 0.03, 4.0),
      (101.0, @valuation.Call, 99.0, @instruments.DownOut, 4.0, 0.01, 0.03, 4.0),
      (91.0, @valuation.Put, 93.0, @instruments.DownIn, 4.0, 0.01, 0.04, 4.0),
      (95.0, @valuation.Put, 93.0, @instruments.DownIn, 4.0, 0.01, 0.04, 4.0),
      (100.0, @valuation.Put, 99.0, @instruments.DownIn, 4.0, 0.01, 0.04, 3.0),
      (95.0, @valuation.Put, 99.0, @instruments.DownIn, 4.0, 0.01, 0.04, 0.0),
      (95.0, @valuation.Put, 99.0, @instruments.DownIn, 4.0, 0.01, 0.04, 0.0),
      (91.0, @valuation.Call, 93.0, @instruments.DownIn, 4.0, 0.01, 0.04, 4.0),
      (95.0, @valuation.Call, 93.0, @instruments.DownIn, 4.0, 0.01, 0.04, 4.0),
      (98.0, @valuation.Call, 99.0, @instruments.DownIn, 4.0, 0.01, 0.04, 0.0),
      (100.0, @valuation.Call, 99.0, @instruments.DownIn, 4.0, 0.01, 0.04, 0.0),
      (95.0, @valuation.Call, 99.0, @instruments.DownIn, 4.0, 0.01, 0.04, 2.0),
    ]
    for (strike, side, level, kind, rebate, rate, dividend, expected) in rows {
      r.set_value(rate)
      q.set_value(dividend)
      let option = @options.BarrierOption::new(
        kind,
        level,
        rebate,
        @instruments.PlainVanillaPayoff::new(side, strike),
        exercise,
      )
      option.set_pricing_engine(engine)
      // assert_golden also rejects NaN.
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=0.5,
        rtol=0.0,
      )
    }
  })
}

///|
fn perturbative_barrier_option_value(
  order : UInt32,
  npoint~ : Int32 = 1000,
  npoint2~ : Int32 = 100,
) -> Double raise {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::todays_date()
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(180)
    let dc = @daycounters.Actual360::new().to_day_counter()
    let curve = @equityfx.BlackVarianceCurve::new(
      today,
      [today.add_days(90), expiry],
      [0.105, 0.11],
      dc,
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      double_barrier_flat_yield(today, 0.02, dc),
      double_barrier_flat_yield(today, 0.03, dc),
      barrier_vol_handle(curve),
    )
    let option = @options.BarrierOption::new(
      UpOut,
      101.0,
      0.0,
      @instruments.PlainVanillaPayoff::new(Put, 101.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(
      @barrieroption.PerturbativeBarrierOptionEngine::new(
        process,
        order~,
        zero_gamma=false,
        npoint~,
        npoint2~,
      ),
    )
    @valuation.Instrument::npv(option)
  })
}

///|
test "barrieroption.cpp::testPerturbativeOrder0" {
  @testkit.assert_golden(
    perturbative_barrier_option_value(0),
    0.897365,
    atol=1.0e-6,
    rtol=0.0,
  )
}

///|
test "barrieroption.cpp::testPerturbativeOrder1" {
  @testkit.assert_golden(
    perturbative_barrier_option_value(1),
    0.894374,
    atol=1.0e-6,
    rtol=0.0,
  )
}

///|
test "barrieroption.cpp::testPerturbativeOrder2Fast" {
  @testkit.assert_golden(
    perturbative_barrier_option_value(2, npoint=100, npoint2=10),
    0.8943769,
    atol=1.0e-6,
    rtol=0.0,
  )
}

///|
test "barrieroption.cpp::testPerturbativeOrder2FullResolution" {
  @testkit.assert_golden(
    perturbative_barrier_option_value(2),
    0.8943769,
    atol=1.0e-6,
    rtol=0.0,
  )
}

///|
test "barrieroption.cpp::testVannaVolgaSimpleBarrierValues" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2013, 3, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(0.0))
    let q = @quotes.SimpleQuote::new(Some(0.0))
    let r = @quotes.SimpleQuote::new(Some(0.0))
    let qts = barrier_yield_handle(
      @yield.FlatForward::new(today, @quotes.quote_handle(q), day_counter=dc),
    )
    let rts = barrier_yield_handle(
      @yield.FlatForward::new(today, @quotes.quote_handle(r), day_counter=dc),
    )
    let put_vol = @quotes.SimpleQuote::new(Some(0.0))
    let atm_vol = @quotes.SimpleQuote::new(Some(0.0))
    let call_vol = @quotes.SimpleQuote::new(Some(0.0))
    let spot_value = 1.30265
    spot.set_value(spot_value)
    fn check_smile(
      t : Double,
      dividend : Double,
      rate : Double,
      put : Double,
      atm : Double,
      call : Double,
      strikes : Array[(Double, Double)],
      rows : Array[
        (@instruments.Barrier, Double, @valuation.OptionType, Array[Double]),
      ],
    ) -> Unit raise {
      q.set_value(dividend)
      r.set_value(rate)
      put_vol.set_value(put)
      atm_vol.set_value(atm)
      call_vol.set_value(call)
      let exercise = @valuation.EuropeanExercise::new(
        today.add_days((t * 365.0).to_int()),
      )
      let atm_quote = double_barrier_delta_vol_handle(
        @quotes.DeltaVolQuote::with_atm(
          @quotes.quote_handle(atm_vol),
          Fwd,
          t,
          AtmDeltaNeutral,
        ),
      )
      let put_quote = double_barrier_delta_vol_handle(
        @quotes.DeltaVolQuote::new(-0.25, @quotes.quote_handle(put_vol), t, Fwd),
      )
      let call_quote = double_barrier_delta_vol_handle(
        @quotes.DeltaVolQuote::new(0.25, @quotes.quote_handle(call_vol), t, Fwd),
      )
      let discount = rts.get().discount_time(t)
      let forward = spot_value * qts.get().discount_time(t) / discount
      for (kind, level, side, prices) in rows {
        for i, pair in strikes {
          let (strike, vol) = pair
          let option = @options.BarrierOption::new(
            kind,
            level,
            0.0,
            @instruments.PlainVanillaPayoff::new(side, strike),
            exercise,
          )
          let vanilla = @formulas.black_formula(
            side,
            strike,
            forward,
            vol * t.sqrt(),
            discount~,
          )
          option.set_pricing_engine(
            @barrieroption.VannaVolgaBarrierEngine::new(
              atm_quote,
              put_quote,
              call_quote,
              @quotes.quote_handle(spot),
              rts,
              qts,
              adapt_van_delta=true,
              bs_price_with_smile=vanilla,
            ),
          )
          @testkit.assert_golden(
            @valuation.Instrument::npv(option),
            prices[i],
            atol=1.0e-4,
            rtol=0.0,
          )
        }
      }
    }
    // Each row gives the expected prices in the order of the five (strike, volatility) pairs.
    check_smile(
      1.0,
      0.0003541,
      0.0033871,
      0.10087,
      0.08925,
      0.08463,
      [
        (1.13321, 0.11638),
        (1.22687, 0.10088),
        (1.31179, 0.08925),
        (1.38843, 0.08463),
        (1.46047, 0.08412),
      ],
      [
        (UpOut, 1.5, Call, [0.148127, 0.075943, 0.0274771, 0.00573, 0.00012]),
        (UpOut, 1.5, Put, [0.00697606, 0.020078, 0.0489395, 0.0969877, 0.157]),
        (UpIn, 1.5, Call, [0.0322202, 0.0241491, 0.0164275, 0.01, 0.00489]),
        (
          UpIn,
          1.5,
          Put,
          [0.000560713, 0.000546804, 0.000130649, 0.000300828, 0.00135],
        ),
        (DownOut, 1.1, Call, [0.17746, 0.0994142, 0.0439, 0.01574, 0.00501]),
        (DownOut, 1.3, Call, [0.00612, 0.00426, 0.00257, 0.00122, 0.00045]),
        (DownOut, 1.1, Put, [0.00022, 0.00284, 0.02032, 0.058235, 0.109432]),
        (DownOut, 1.3, Put, [0.0, 0.0, 0.0, 0.00017, 0.00083]),
        (DownIn, 1.1, Call, [0.00289, 0.00067784, 0.0, 0.0, 0.0]),
        (DownIn, 1.3, Call, [0.17423, 0.09584, 0.04133, 0.01452, 0.00456]),
        (DownIn, 1.1, Put, [0.00732, 0.01778, 0.02875, 0.0390535, 0.0489236]),
        (DownIn, 1.3, Put, [0.00753, 0.02062, 0.04907, 0.09711, 0.15752]),
      ],
    )
    check_smile(
      2.0,
      0.0009418,
      0.0039788,
      0.10891,
      0.09525,
      0.09197,
      [
        (1.06145, 0.12511),
        (1.19545, 0.1089),
        (1.32238, 0.09444),
        (1.44298, 0.09197),
        (1.56345, 0.09261),
      ],
      [
        (UpOut, 1.6, Call, [0.20493, 0.105577, 0.0358872, 0.00634958, 0.0]),
        (UpOut, 1.6, Put, [0.0108218, 0.0313339, 0.0751237, 0.153407, 0.253767]),
        (UpIn, 1.6, Call, [0.05402, 0.0410069, 0.0279562, 0.0173055, 0.00764]),
        (
          UpIn,
          1.6,
          Put,
          [0.000962737, 0.00102637, 0.000419834, 0.00159277, 0.00473629],
        ),
        (DownOut, 1.0, Call, [0.255098, 0.145701, 0.06384, 0.02366, 0.00764]),
        (DownOut, 1.3, Call, [0.00592, 0.00421, 0.00256, 0.0012, 0.0004]),
        (DownOut, 1.0, Put, [0.0, 0.00280549, 0.0279945, 0.0896352, 0.175182]),
        (DownOut, 1.3, Put, [0.00000, 0.00000, 0.00000, 0.0002, 0.00096]),
        (DownIn, 1.0, Call, [0.00384783, 0.000883232, 0.0, 0.00000, 0.00000]),
        (DownIn, 1.3, Call, [0.25302, 0.14238, 0.06128, 0.02245, 0.00725]),
        (DownIn, 1.0, Put, [0.01178, 0.0295548, 0.047549, 0.0653642, 0.0833221]),
        (DownIn, 1.3, Put, [0.01178, 0.03236, 0.07554, 0.15479, 0.25754]),
      ],
    )
  })
}

///|
test "MC barrier engine construction with low discrepancy and absolute tolerance" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 2, 11)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let flat = double_barrier_flat_yield(today, 0.0, dc)
    let process = double_barrier_flat_process(
      today,
      @quotes.make_quote_handle(100.0),
      flat,
      flat,
      0.2,
      dc,
    )
    ignore(
      @barrier.MCBarrierEngine::new(
        process,
        1,
        @base.null(),
        false,
        false,
        @base.null(),
        0.01,
        1048575,
        false,
        0UL,
        low_discrepancy=true,
      ),
    )
    let expected = "chosen random generator policy does not allow an error estimate"
    let builder = @barrier.MakeMCBarrierEngine::new(process).withSteps(1)
    let policy_first = try {
      ignore(builder.withLowDiscrepancy().withAbsoluteTolerance(0.01))
      None
    } catch {
      error => Some(error.message())
    }
    assert_eq(policy_first, Some(expected))
    let builder = @barrier.MakeMCBarrierEngine::new(process)
      .withSteps(1)
      .withAbsoluteTolerance(0.01)
    ignore(builder.build())
    let tolerance_first = try {
      ignore(builder.withLowDiscrepancy().build())
      None
    } catch {
      error => Some(error.message())
    }
    assert_eq(tolerance_first, Some(expected))
  })
}
