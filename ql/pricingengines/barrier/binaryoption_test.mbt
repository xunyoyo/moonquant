// Ported from QuantLib v1.44 test-suite/binaryoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Thema Consulting SA

///|
fn binary_test_process(
  today : @test_time.Date,
  spot : Double,
  dividend_rate : Double,
  risk_free_rate : Double,
  volatility : Double,
) -> @test_equity.GeneralizedBlackScholesProcess raise {
  binary_test_process_with_quotes(
    today,
    @test_quotes.SimpleQuote::new(Some(spot)),
    @test_quotes.SimpleQuote::new(Some(dividend_rate)),
    @test_quotes.SimpleQuote::new(Some(risk_free_rate)),
    @test_quotes.SimpleQuote::new(Some(volatility)),
  )
}

///|
fn binary_test_process_with_quotes(
  today : @test_time.Date,
  spot : @test_quotes.SimpleQuote,
  dividend_rate : @test_quotes.SimpleQuote,
  risk_free_rate : @test_quotes.SimpleQuote,
  volatility : @test_quotes.SimpleQuote,
) -> @test_equity.GeneralizedBlackScholesProcess raise {
  let dc = @test_daycounters.Actual360::new().to_day_counter()
  let q_curve = @test_yield.FlatForward::new(
    today,
    @test_quotes.quote_handle(dividend_rate),
    day_counter=dc,
  )
  let r_curve = @test_yield.FlatForward::new(
    today,
    @test_quotes.quote_handle(risk_free_rate),
    day_counter=dc,
  )
  let vol_curve = @test_equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @test_time.Calendar::new(
      implementation=Some(@test_time.NullCalendar::new()),
    ),
    @test_quotes.quote_handle(volatility),
    dc,
  )
  let q_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  q_handle.link_to(Some(q_curve))
  let r_handle : @test_observe.Handle[&@test_yield.YieldTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  r_handle.link_to(Some(r_curve))
  let vol_handle : @test_observe.Handle[&@test_equityfx.BlackVolTermStructure] = @test_observe.Handle::new(curve => {
      @test_observe.Observable::node(curve)
    },
  )
  vol_handle.link_to(Some(vol_curve))
  @test_equity.GeneralizedBlackScholesProcess::new(
    @test_quotes.quote_handle(spot),
    q_handle,
    r_handle,
    vol_handle,
  )
}

///|
fn binary_option_value(
  engine : &@test_options.BarrierOptionEngine,
  barrier_type : @test_instruments.Barrier,
  barrier : Double,
  payoff : &@test_instruments.StrikedTypePayoff,
  exercise : &@test_valuation.Exercise,
) -> Double raise {
  let option = @test_options.BarrierOption::new(
    barrier_type, barrier, 0.0, payoff, exercise,
  )
  option.set_pricing_engine(engine)
  @test_valuation.Instrument::npv(option)
}

///|
test "binaryoption.cpp::testCashOrNothingHaugValues" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (
        @test_instruments.DownIn,
        100.0,
        @test_valuation.Call,
        102.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        4.9289,
      ),
      (
        @test_instruments.DownIn,
        100.0,
        @test_valuation.Call,
        98.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        6.2150,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Call,
        102.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        5.8926,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Call,
        98.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        7.4519,
      ),
      (
        @test_instruments.DownIn,
        100.0,
        @test_valuation.Put,
        102.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        4.4314,
      ),
      (
        @test_instruments.DownIn,
        100.0,
        @test_valuation.Put,
        98.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        3.1454,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Put,
        102.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        5.3297,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Put,
        98.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        3.7704,
      ),
      (
        @test_instruments.DownOut,
        100.0,
        @test_valuation.Call,
        102.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        4.8758,
      ),
      (
        @test_instruments.DownOut,
        100.0,
        @test_valuation.Call,
        98.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        4.9081,
      ),
      (
        @test_instruments.UpOut,
        100.0,
        @test_valuation.Call,
        102.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0000,
      ),
      (
        @test_instruments.UpOut,
        100.0,
        @test_valuation.Call,
        98.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0407,
      ),
      (
        @test_instruments.DownOut,
        100.0,
        @test_valuation.Put,
        102.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0323,
      ),
      (
        @test_instruments.DownOut,
        100.0,
        @test_valuation.Put,
        98.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0000,
      ),
      (
        @test_instruments.UpOut,
        100.0,
        @test_valuation.Put,
        102.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        3.0461,
      ),
      (
        @test_instruments.UpOut,
        100.0,
        @test_valuation.Put,
        98.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        3.0054,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Call,
        102.0,
        95.0,
        -0.14,
        0.1,
        0.5,
        0.2,
        8.6806,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Call,
        102.0,
        95.0,
        0.03,
        0.1,
        0.5,
        0.2,
        5.3112,
      ),
      (
        @test_instruments.DownIn,
        100.0,
        @test_valuation.Call,
        98.0,
        95.0,
        0.0,
        0.1,
        0.5,
        0.2,
        7.4926,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Call,
        98.0,
        105.0,
        0.0,
        0.1,
        0.5,
        0.2,
        11.1231,
      ),
      (
        @test_instruments.DownIn,
        100.0,
        @test_valuation.Put,
        102.0,
        98.0,
        0.0,
        0.1,
        0.5,
        0.2,
        7.1344,
      ),
      (
        @test_instruments.UpIn,
        100.0,
        @test_valuation.Put,
        102.0,
        101.0,
        0.0,
        0.1,
        0.5,
        0.2,
        5.9299,
      ),
      (
        @test_instruments.DownOut,
        100.0,
        @test_valuation.Call,
        98.0,
        99.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0000,
      ),
      (
        @test_instruments.UpOut,
        100.0,
        @test_valuation.Call,
        98.0,
        101.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0000,
      ),
      (
        @test_instruments.DownOut,
        100.0,
        @test_valuation.Put,
        98.0,
        99.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0000,
      ),
      (
        @test_instruments.UpOut,
        100.0,
        @test_valuation.Put,
        98.0,
        101.0,
        0.0,
        0.1,
        0.5,
        0.2,
        0.0000,
      ),
    ]
    for
      (
        barrier_type,
        barrier,
        option_type,
        strike,
        spot,
        q,
        r,
        time,
        vol,
        expected,
      ) in rows {
      let process = binary_test_process(today, spot, q, r, vol)
      let engine = AnalyticBinaryBarrierEngine::new(process)
      let days = (time * 360.0 + 0.5).to_int()
      let exercise = @test_valuation.AmericanExercise::new(
        today,
        today.add_days(days),
        payoff_at_expiry=true,
      )
      let payoff = @test_instruments.CashOrNothingPayoff::new(
        option_type, strike, 15.0,
      )
      let actual = binary_option_value(
        engine, barrier_type, barrier, payoff, exercise,
      )
      @testkit.assert_golden(actual, expected, atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "binaryoption.cpp::testAssetOrNothingHaugValues" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (@test_instruments.DownIn, @test_valuation.Call, 102.0, 105.0, 37.2782),
      (@test_instruments.DownIn, @test_valuation.Call, 98.0, 105.0, 45.8530),
      (@test_instruments.UpIn, @test_valuation.Call, 102.0, 95.0, 44.5294),
      (@test_instruments.UpIn, @test_valuation.Call, 98.0, 95.0, 54.9262),
      (@test_instruments.DownIn, @test_valuation.Put, 102.0, 105.0, 27.5644),
      (@test_instruments.DownIn, @test_valuation.Put, 98.0, 105.0, 18.9896),
      (@test_instruments.UpIn, @test_valuation.Put, 102.0, 95.0, 33.1723),
      (@test_instruments.UpIn, @test_valuation.Put, 98.0, 95.0, 22.7755),
      (@test_instruments.DownOut, @test_valuation.Call, 102.0, 105.0, 39.9391),
      (@test_instruments.DownOut, @test_valuation.Call, 98.0, 105.0, 40.1574),
      (@test_instruments.UpOut, @test_valuation.Call, 102.0, 95.0, 0.0000),
      (@test_instruments.UpOut, @test_valuation.Call, 98.0, 95.0, 0.2676),
      (@test_instruments.DownOut, @test_valuation.Put, 102.0, 105.0, 0.2183),
      (@test_instruments.DownOut, @test_valuation.Put, 98.0, 105.0, 0.0000),
      (@test_instruments.UpOut, @test_valuation.Put, 102.0, 95.0, 17.2983),
      (@test_instruments.UpOut, @test_valuation.Put, 98.0, 95.0, 17.0306),
    ]
    for (barrier_type, option_type, strike, spot, expected) in rows {
      let process = binary_test_process(today, spot, 0.0, 0.1, 0.2)
      let engine = AnalyticBinaryBarrierEngine::new(process)
      let exercise = @test_valuation.AmericanExercise::new(
        today,
        today.add_days(180),
        payoff_at_expiry=true,
      )
      let payoff = @test_instruments.AssetOrNothingPayoff::new(
        option_type, strike,
      )
      let actual = binary_option_value(
        engine, barrier_type, 100.0, payoff, exercise,
      )
      @testkit.assert_golden(actual, expected, atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "binaryoption.cpp::testCashOrNothingLowVolatility" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let rows = [
      (
        @test_instruments.DownOut,
        90.0,
        @test_valuation.Call,
        95.0,
        100.0,
        0.03,
        -0.02,
        0.003,
        6.797152649161316,
      ),
      (
        @test_instruments.UpOut,
        110.0,
        @test_valuation.Put,
        105.0,
        100.0,
        0.0,
        0.03,
        0.001,
        9.704455335485082,
      ),
      (
        @test_instruments.DownOut,
        90.0,
        @test_valuation.Call,
        100.0,
        100.0,
        0.0,
        -0.02,
        0.001,
        0.0,
      ),
    ]
    let spot_quote = @test_quotes.SimpleQuote::new(Some(100.0))
    let dividend_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let risk_free_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let vol_quote = @test_quotes.SimpleQuote::new(Some(0.0))
    let process = binary_test_process_with_quotes(
      today, spot_quote, dividend_quote, risk_free_quote, vol_quote,
    )
    let engine = AnalyticBinaryBarrierEngine::new(process)
    for
      (barrier_type, barrier, option_type, strike, spot, q, r, vol, expected) in rows {
      spot_quote.set_value(spot)
      dividend_quote.set_value(q)
      risk_free_quote.set_value(r)
      vol_quote.set_value(vol)
      let exercise = @test_valuation.AmericanExercise::new(
        today,
        today.add_days(360),
        payoff_at_expiry=true,
      )
      let payoff = @test_instruments.CashOrNothingPayoff::new(
        option_type, strike, 10.0,
      )
      let actual = binary_option_value(
        engine, barrier_type, barrier, payoff, exercise,
      )
      @testkit.assert_golden(actual, expected, atol=1.0e-8, rtol=0.0)
    }
  })
}

///|
fn double_barrier_option_value(
  engine : &@test_options.DoubleBarrierOptionEngine,
  barrier_type : @test_instruments.DoubleBarrier,
  low : Double,
  high : Double,
  payoff : &@test_instruments.StrikedTypePayoff,
  exercise : &@test_valuation.Exercise,
) -> Double raise {
  let option = @test_options.DoubleBarrierOption::new(
    barrier_type, low, high, 0.0, payoff, exercise,
  )
  option.set_pricing_engine(engine)
  @test_valuation.Instrument::npv(option)
}

///|
test "analyticdoublebarrierengine rejects a spot on either barrier" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(360))
    let payoff = @test_instruments.PlainVanillaPayoff::new(
      @test_valuation.Call,
      100.0,
    )
    for spot in [80.0, 120.0] {
      let process = binary_test_process(today, spot, 0.0, 0.05, 0.2)
      let engine = AnalyticDoubleBarrierEngine::new(process)
      for
        barrier_type in [
          @test_instruments.KnockIn,
          @test_instruments.KnockOut,
          @test_instruments.KIKO,
          @test_instruments.KOKI,
        ] {
        let result = Ok(
          double_barrier_option_value(
            engine, barrier_type, 80.0, 120.0, payoff, exercise,
          ),
        ) catch {
          error => Err(error)
        }
        assert_true(
          result is Err(@test_base.QlError::Requirement(message)) &&
          message == "barrier(s) already touched",
        )
      }
    }
  })
}

///|
struct RestrictedCashPayoff {
  cash : @test_instruments.CashOrNothingPayoff
}

///|
impl @test_valuation.Payoff for RestrictedCashPayoff with fn name(self) {
  @test_valuation.Payoff::name(self.cash)
}

///|
impl @test_valuation.Payoff for RestrictedCashPayoff with fn description(self) {
  @test_valuation.Payoff::description(self.cash)
}

///|
impl @test_valuation.Payoff for RestrictedCashPayoff with fn evaluate(
  self,
  price,
) raise {
  @test_base.ql_require(price <= 150.0, "price outside payoff domain")
  @test_valuation.Payoff::evaluate(self.cash, price)
}

///|
impl @test_valuation.Payoff for RestrictedCashPayoff with fn publish_self(self) {
  @test_instruments.publish_striked_type_payoff(self)
  @test_instruments.publish_cash_or_nothing_payoff(self.cash)
}

///|
impl @test_instruments.TypePayoff for RestrictedCashPayoff with fn type_payoff_base(
  self,
) {
  @test_instruments.TypePayoff::type_payoff_base(self.cash)
}

///|
impl @test_instruments.StrikedTypePayoff for RestrictedCashPayoff with fn striked_type_payoff_base(
  self,
) {
  @test_instruments.StrikedTypePayoff::striked_type_payoff_base(self.cash)
}

///|
impl @test_instruments.StrikedTypePayoff for RestrictedCashPayoff with fn payoff_kind(
  _,
) {
  @test_instruments.CashOrNothing
}

///|
fn restricted_cash_call() -> RestrictedCashPayoff {
  {
    cash: @test_instruments.CashOrNothingPayoff::new(
      @test_valuation.Call,
      100.0,
      10.0,
    ),
  }
}

///|
test "binary barrier degenerate branches publish Greeks" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let exercise = @test_valuation.AmericanExercise::new(
      today,
      today.add_days(360),
      payoff_at_expiry=true,
    )
    let payoff = restricted_cash_call()
    for
      (barrier_type, spot, barrier, expected) in [
        (@test_instruments.DownOut, 90.0, 90.0, 0.0),
        (@test_instruments.UpOut, 110.0, 110.0, 0.0),
      ] {
      let process = binary_test_process(today, spot, 0.0, 0.03, 0.2)
      let engine = AnalyticBinaryBarrierEngine::new(process)
      let option = @test_options.BarrierOption::new(
        barrier_type, barrier, 0.0, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      assert_eq(@test_valuation.Instrument::npv(option), expected)
      let results = @test_options.BarrierOptionEngine::core(engine).get_results()
      assert_eq(results.greeks.delta, Some(0.0))
      assert_eq(results.greeks.gamma, Some(0.0))
      assert_eq(results.greeks.vega, Some(0.0))
      assert_eq(results.greeks.theta, Some(0.0))
      assert_eq(results.greeks.rho, Some(0.0))
      assert_eq(results.greeks.dividend_rho, Some(0.0))
    }
    // At touch, the European digital value is cash * discount * N(d2).
    for
      (barrier_type, spot, barrier, expected) in [
        (@test_instruments.DownIn, 90.0, 90.0, 3.0738993751),
        (@test_instruments.UpIn, 110.0, 110.0, 6.8003704033),
      ] {
      let process = binary_test_process(today, spot, 0.0, 0.03, 0.2)
      let engine = AnalyticBinaryBarrierEngine::new(process)
      let option = @test_options.BarrierOption::new(
        barrier_type, barrier, 0.0, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=1.0e-8,
        rtol=0.0,
      )
      let results = @test_options.BarrierOptionEngine::core(engine).get_results()
      assert_true(results.greeks.delta is Some(_))
      assert_true(results.greeks.gamma is Some(_))
      assert_true(results.greeks.vega is Some(_))
      assert_true(results.greeks.theta is Some(_))
      assert_true(results.greeks.rho is Some(_))
      assert_true(results.greeks.dividend_rho is Some(_))
    }
  })
}

///|
test "double binary barrier degenerate branches publish Greeks and cash payoff" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let european : &@test_valuation.Exercise = @test_valuation.EuropeanExercise::new(
      today.add_days(360),
    )
    let american : &@test_valuation.Exercise = @test_valuation.AmericanExercise::new(
      today,
      today.add_days(360),
      payoff_at_expiry=true,
    )
    let payoff = restricted_cash_call()
    for
      (barrier_type, spot, expected) in [
        (@test_instruments.KnockIn, 80.0, 10.0),
        (@test_instruments.KnockIn, 120.0, 10.0),
        (@test_instruments.KnockOut, 80.0, 0.0),
        (@test_instruments.KnockOut, 120.0, 0.0),
        (@test_instruments.KIKO, 80.0, 10.0),
        (@test_instruments.KIKO, 120.0, 0.0),
        (@test_instruments.KOKI, 80.0, 0.0),
        (@test_instruments.KOKI, 120.0, 10.0),
      ] {
      let process = binary_test_process(today, spot, 0.0, 0.0, 0.2)
      let engine = AnalyticDoubleBarrierBinaryEngine::new(process)
      let exercise = if barrier_type == @test_instruments.KIKO ||
        barrier_type == @test_instruments.KOKI {
        american
      } else {
        european
      }
      let option = @test_options.DoubleBarrierOption::new(
        barrier_type, 80.0, 120.0, 0.0, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      assert_eq(@test_valuation.Instrument::npv(option), expected)
      let results = @test_options.DoubleBarrierOptionEngine::core(engine).get_results()
      assert_eq(results.greeks.delta, Some(0.0))
      assert_eq(results.greeks.gamma, Some(0.0))
      assert_eq(results.greeks.vega, Some(0.0))
      assert_eq(results.greeks.rho, Some(0.0))
    }
  })
}

///|
test "double binary barrier cash amount is used on interior series paths" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let european : &@test_valuation.Exercise = @test_valuation.EuropeanExercise::new(
      today.add_days(360),
    )
    let american : &@test_valuation.Exercise = @test_valuation.AmericanExercise::new(
      today,
      today.add_days(360),
      payoff_at_expiry=true,
    )
    let payoff = restricted_cash_call()
    for
      barrier_type in [
        @test_instruments.KnockIn,
        @test_instruments.KnockOut,
        @test_instruments.KIKO,
        @test_instruments.KOKI,
      ] {
      let process = binary_test_process(today, 100.0, 0.0, 0.05, 0.2)
      let engine = AnalyticDoubleBarrierBinaryEngine::new(process)
      let exercise = if barrier_type == @test_instruments.KIKO ||
        barrier_type == @test_instruments.KOKI {
        american
      } else {
        european
      }
      // Values from the QuantLib payoffAtExpiry and payoffKIKO series.
      let expected = match barrier_type {
        @test_instruments.KnockIn => 5.0557769725
        @test_instruments.KnockOut => 4.4565172726
        @test_instruments.KIKO => 2.1558415103
        @test_instruments.KOKI => 3.0128801036
      }
      let value = double_barrier_option_value(
        engine, barrier_type, 80.0, 125.0, payoff, exercise,
      )
      @testkit.assert_golden(value, expected, atol=1.0e-8, rtol=0.0)
    }
  })
}

///|
test "analytic barrier rebate-only knock-outs use the F branch" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2026, 1, 1)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let exercise = @test_valuation.EuropeanExercise::new(today.add_days(360))
    for
      (barrier_type, spot, strike, barrier, option_type, expected) in [
        (
          @test_instruments.UpOut,
          100.0,
          120.0,
          110.0,
          @test_valuation.Call,
          6.0326,
        ),
        (
          @test_instruments.DownOut,
          120.0,
          100.0,
          110.0,
          @test_valuation.Put,
          6.9203,
        ),
      ] {
      let process = binary_test_process(today, spot, 0.0, 0.0, 0.2)
      let engine = AnalyticBarrierEngine::new(process)
      let payoff = @test_instruments.PlainVanillaPayoff::new(
        option_type, strike,
      )
      let option = @test_options.BarrierOption::new(
        barrier_type, barrier, 10.0, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(option),
        expected,
        atol=0.0001,
        rtol=0.0,
      )
    }
  })
}
