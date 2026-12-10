// Ported from QuantLib v1.44 test-suite/doublebarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Yue Tian
// Copyright (C) 2015 Thema Consulting SA

///|
fn double_barrier_flat_yield(
  today : @time.Date,
  rate : Double,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, rate, dc,
  )
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn double_barrier_flat_process(
  today : @time.Date,
  spot : @observe.Handle[&@quotes.Quote],
  dividends : @observe.Handle[&@yield.YieldTermStructure],
  risk_free : @observe.Handle[&@yield.YieldTermStructure],
  sigma : Double,
  dc : @time.DayCounter,
  calendar~ : @time.Calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  ),
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today, calendar, sigma, dc,
  )
  let volatility = @observe.Handle::new(value => {
    @observe.Observable::node(value)
  })
  volatility.link_to(Some(curve))
  @equity.GeneralizedBlackScholesProcess::new(
    spot, dividends, risk_free, volatility,
  )
}

///|
fn double_barrier_heston_model(
  process : @equity.GeneralizedBlackScholesProcess,
  sigma : Double,
  vol_of_vol : Double,
) -> @equity_models.HestonModel raise @base.QlError {
  let variance = sigma * sigma
  @equity_models.HestonModel::new(
    @heston_hybrid.HestonProcess::new(
      process.risk_free_rate(),
      process.dividend_yield(),
      process.state_variable(),
      variance,
      1.0,
      variance,
      vol_of_vol,
      0.0,
    ),
  )
}

///|
test "doublebarrieroption.cpp::testEuropeanHaugValues" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2013, 3, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot = @quotes.make_quote_handle(100.0)
    let dividends = double_barrier_flat_yield(today, 0.0, dc)
    let risk_free = double_barrier_flat_yield(today, 0.1, dc)
    let rows = [
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Call, 0.25, 0.15, 4.3515),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Call, 0.25, 0.25, 6.1644),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Call, 0.25, 0.35, 7.0373),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Call, 0.50, 0.15, 6.9853),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Call, 0.50, 0.25, 7.9336),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Call, 0.50, 0.35, 6.5088),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Call, 0.25, 0.15, 4.3505),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Call, 0.25, 0.25, 5.8500),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Call, 0.25, 0.35, 5.7726),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Call, 0.50, 0.15, 6.8082),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Call, 0.50, 0.25, 6.3383),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Call, 0.50, 0.35, 4.3841),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Call, 0.25, 0.15, 4.3139),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Call, 0.25, 0.25, 4.8293),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Call, 0.25, 0.35, 3.7765),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Call, 0.50, 0.15, 5.9697),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Call, 0.50, 0.25, 4.0004),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Call, 0.50, 0.35, 2.2563),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Call, 0.25, 0.15, 3.7516),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Call, 0.25, 0.25, 2.6387),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Call, 0.25, 0.35, 1.4903),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Call, 0.50, 0.15, 3.5805),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Call, 0.50, 0.25, 1.5098),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Call, 0.50, 0.35, 0.5635),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Call, 0.25, 0.15, 1.2055),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Call, 0.25, 0.25, 0.3098),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Call, 0.25, 0.35, 0.0477),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Call, 0.50, 0.15, 0.5537),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Call, 0.50, 0.25, 0.0441),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Call, 0.50, 0.35, 0.0011),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Put, 0.25, 0.15, 1.8825),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Put, 0.25, 0.25, 3.7855),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Put, 0.25, 0.35, 5.7191),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Put, 0.50, 0.15, 2.1374),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Put, 0.50, 0.25, 4.7033),
      (@instruments.KnockOut, 50.0, 150.0, @valuation.Put, 0.50, 0.35, 7.1683),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Put, 0.25, 0.15, 1.8825),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Put, 0.25, 0.25, 3.7845),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Put, 0.25, 0.35, 5.6060),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Put, 0.50, 0.15, 2.1374),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Put, 0.50, 0.25, 4.6236),
      (@instruments.KnockOut, 60.0, 140.0, @valuation.Put, 0.50, 0.35, 6.1062),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Put, 0.25, 0.15, 1.8825),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Put, 0.25, 0.25, 3.7014),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Put, 0.25, 0.35, 4.6472),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Put, 0.50, 0.15, 2.1325),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Put, 0.50, 0.25, 3.8944),
      (@instruments.KnockOut, 70.0, 130.0, @valuation.Put, 0.50, 0.35, 3.5868),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Put, 0.25, 0.15, 1.8600),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Put, 0.25, 0.25, 2.6866),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Put, 0.25, 0.35, 2.0719),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Put, 0.50, 0.15, 1.8883),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Put, 0.50, 0.25, 1.7851),
      (@instruments.KnockOut, 80.0, 120.0, @valuation.Put, 0.50, 0.35, 0.8244),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Put, 0.25, 0.15, 0.9473),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Put, 0.25, 0.25, 0.3449),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Put, 0.25, 0.35, 0.0578),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Put, 0.50, 0.15, 0.4555),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Put, 0.50, 0.25, 0.0491),
      (@instruments.KnockOut, 90.0, 110.0, @valuation.Put, 0.50, 0.35, 0.0013),
      (@instruments.KnockIn, 50.0, 150.0, @valuation.Call, 0.25, 0.15, 0.0000),
      (@instruments.KnockIn, 50.0, 150.0, @valuation.Call, 0.25, 0.25, 0.0900),
      (@instruments.KnockIn, 50.0, 150.0, @valuation.Call, 0.25, 0.35, 1.1537),
      (@instruments.KnockIn, 50.0, 150.0, @valuation.Call, 0.50, 0.15, 0.0292),
      (@instruments.KnockIn, 50.0, 150.0, @valuation.Call, 0.50, 0.25, 1.6487),
      (@instruments.KnockIn, 50.0, 150.0, @valuation.Call, 0.50, 0.35, 5.7321),
      (@instruments.KnockIn, 60.0, 140.0, @valuation.Call, 0.25, 0.15, 0.0010),
      (@instruments.KnockIn, 60.0, 140.0, @valuation.Call, 0.25, 0.25, 0.4045),
      (@instruments.KnockIn, 60.0, 140.0, @valuation.Call, 0.25, 0.35, 2.4184),
      (@instruments.KnockIn, 60.0, 140.0, @valuation.Call, 0.50, 0.15, 0.2062),
      (@instruments.KnockIn, 60.0, 140.0, @valuation.Call, 0.50, 0.25, 3.2439),
      (@instruments.KnockIn, 60.0, 140.0, @valuation.Call, 0.50, 0.35, 7.8569),
      (@instruments.KnockIn, 70.0, 130.0, @valuation.Call, 0.25, 0.15, 0.0376),
      (@instruments.KnockIn, 70.0, 130.0, @valuation.Call, 0.25, 0.25, 1.4252),
      (@instruments.KnockIn, 70.0, 130.0, @valuation.Call, 0.25, 0.35, 4.4145),
      (@instruments.KnockIn, 70.0, 130.0, @valuation.Call, 0.50, 0.15, 1.0447),
      (@instruments.KnockIn, 70.0, 130.0, @valuation.Call, 0.50, 0.25, 5.5818),
      (@instruments.KnockIn, 70.0, 130.0, @valuation.Call, 0.50, 0.35, 9.9846),
      (@instruments.KnockIn, 80.0, 120.0, @valuation.Call, 0.25, 0.15, 0.5999),
      (@instruments.KnockIn, 80.0, 120.0, @valuation.Call, 0.25, 0.25, 3.6158),
      (@instruments.KnockIn, 80.0, 120.0, @valuation.Call, 0.25, 0.35, 6.7007),
      (@instruments.KnockIn, 80.0, 120.0, @valuation.Call, 0.50, 0.15, 3.4340),
      (@instruments.KnockIn, 80.0, 120.0, @valuation.Call, 0.50, 0.25, 8.0724),
      (@instruments.KnockIn, 80.0, 120.0, @valuation.Call, 0.50, 0.35, 11.6774),
      (@instruments.KnockIn, 90.0, 110.0, @valuation.Call, 0.25, 0.15, 3.1460),
      (@instruments.KnockIn, 90.0, 110.0, @valuation.Call, 0.25, 0.25, 5.9447),
      (@instruments.KnockIn, 90.0, 110.0, @valuation.Call, 0.25, 0.35, 8.1432),
      (@instruments.KnockIn, 90.0, 110.0, @valuation.Call, 0.50, 0.15, 6.4608),
      (@instruments.KnockIn, 90.0, 110.0, @valuation.Call, 0.50, 0.25, 9.5382),
      (@instruments.KnockIn, 90.0, 110.0, @valuation.Call, 0.50, 0.35, 12.2398),
    ]
    for row in rows {
      let (barrier_type, low, high, option_type, maturity, sigma, expected) = row
      let process = double_barrier_flat_process(
        today, spot, dividends, risk_free, sigma, dc,
      )
      let exercise = @valuation.EuropeanExercise::new(
        today.add_days((maturity * 360.0).to_int()),
      )
      let option = @options.DoubleBarrierOption::new(
        barrier_type,
        low,
        high,
        0.0,
        @instruments.PlainVanillaPayoff::new(option_type, 100.0),
        exercise,
      )
      option.set_pricing_engine(
        @barrier.AnalyticDoubleBarrierEngine::new(process),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
      option.set_pricing_engine(
        @barrieroption.SuoWangDoubleBarrierEngine::new(process),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
      option.set_pricing_engine(
        @barrieroption.BinomialDoubleBarrierEngine::crr(process, 300),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=0.28,
        rtol=0.0,
      )
      option.set_pricing_engine(
        @barrieroption.BinomialDoubleBarrierEngine::new(
          process,
          300,
          (process, maturity, steps, strike) => {
            @lattices.CoxRossRubinstein::new(process, maturity, steps, strike)
          },
          option_factory=(arguments, process, grid) => {
            @barrieroption.DiscretizedDermanKaniDoubleBarrierOption::new(
              arguments,
              process,
              grid~,
            )
          },
        ),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=0.033,
        rtol=0.0,
      )
      if barrier_type == @instruments.KnockOut {
        option.set_pricing_engine(
          @barrier.FdHestonDoubleBarrierEngine::new(
            double_barrier_heston_model(process, sigma, 0.001),
            t_grid=251,
            x_grid=76,
            v_grid=3,
          ),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=0.025,
          rtol=0.0,
        )
      }
    }
  })
}

///|
fn double_barrier_delta_vol_handle(
  quote : @quotes.DeltaVolQuote,
) -> @observe.Handle[@quotes.DeltaVolQuote] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(quote))
  handle
}

///|
test "doublebarrieroption.cpp::testVannaVolgaDoubleBarrierValues" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2013, 3, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let spot_value = 1.30265
    let spot = @quotes.make_quote_handle(spot_value)
    let rows = [
      (
        @valuation.Call,
        1.1,
        1.5,
        1.13321,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.11638,
        0.14413,
      ),
      (
        @valuation.Call,
        1.1,
        1.5,
        1.22687,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.10088,
        0.07456,
      ),
      (
        @valuation.Call,
        1.1,
        1.5,
        1.31179,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.08925,
        0.02710,
      ),
      (
        @valuation.Call,
        1.1,
        1.5,
        1.38843,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.08463,
        0.00569,
      ),
      (
        @valuation.Call,
        1.1,
        1.5,
        1.46047,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.08412,
        0.00013,
      ),
      (
        @valuation.Put,
        1.1,
        1.5,
        1.13321,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.11638,
        0.00017,
      ),
      (
        @valuation.Put,
        1.1,
        1.5,
        1.22687,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.10088,
        0.00353,
      ),
      (
        @valuation.Put,
        1.1,
        1.5,
        1.31179,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.08925,
        0.02221,
      ),
      (
        @valuation.Put,
        1.1,
        1.5,
        1.38843,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.08463,
        0.06049,
      ),
      (
        @valuation.Put,
        1.1,
        1.5,
        1.46047,
        0.0003541,
        0.0033871,
        1.0,
        0.10087,
        0.08925,
        0.08463,
        0.08412,
        0.11103,
      ),
      (
        @valuation.Call,
        1.0,
        1.6,
        1.06145,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.12511,
        0.19981,
      ),
      (
        @valuation.Call,
        1.0,
        1.6,
        1.19545,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.10890,
        0.10389,
      ),
      (
        @valuation.Call,
        1.0,
        1.6,
        1.32238,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.09444,
        0.03555,
      ),
      (
        @valuation.Call,
        1.0,
        1.6,
        1.44298,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.09197,
        0.00634,
      ),
      (
        @valuation.Call,
        1.0,
        1.6,
        1.56345,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.09261,
        0.00000,
      ),
      (
        @valuation.Put,
        1.0,
        1.6,
        1.06145,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.12511,
        0.00000,
      ),
      (
        @valuation.Put,
        1.0,
        1.6,
        1.19545,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.10890,
        0.00436,
      ),
      (
        @valuation.Put,
        1.0,
        1.6,
        1.32238,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.09444,
        0.03173,
      ),
      (
        @valuation.Put,
        1.0,
        1.6,
        1.44298,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.09197,
        0.09346,
      ),
      (
        @valuation.Put,
        1.0,
        1.6,
        1.56345,
        0.0009418,
        0.0039788,
        2.0,
        0.10891,
        0.09525,
        0.09197,
        0.09261,
        0.17704,
      ),
    ]
    for row in rows {
      let (
        option_type,
        low,
        high,
        strike,
        q,
        r,
        maturity,
        put_sigma,
        atm_sigma,
        call_sigma,
        vanilla_sigma,
        expected_out,
      ) = row
      let domestic = double_barrier_flat_yield(today, r, dc)
      let foreign = double_barrier_flat_yield(today, q, dc)
      let atm = double_barrier_delta_vol_handle(
        @quotes.DeltaVolQuote::with_atm(
          @quotes.make_quote_handle(atm_sigma),
          @quotes.Fwd,
          maturity,
          @quotes.AtmDeltaNeutral,
        ),
      )
      let put = double_barrier_delta_vol_handle(
        @quotes.DeltaVolQuote::new(
          -0.25,
          @quotes.make_quote_handle(put_sigma),
          maturity,
          @quotes.Fwd,
        ),
      )
      let call = double_barrier_delta_vol_handle(
        @quotes.DeltaVolQuote::new(
          0.25,
          @quotes.make_quote_handle(call_sigma),
          maturity,
          @quotes.Fwd,
        ),
      )
      let exercise = @valuation.EuropeanExercise::new(
        today.add_days((maturity * 365.0).to_int()),
      )
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let rd = @yield.YieldTermStructure::discount_time(
        domestic.get(),
        maturity,
      )
      let qd = @yield.YieldTermStructure::discount_time(foreign.get(), maturity)
      let vanilla = @formulas.black_formula(
        option_type,
        strike,
        spot_value * qd / rd,
        vanilla_sigma * maturity.sqrt(),
        discount=rd,
      )
      for barrier_type in [@instruments.KnockIn, @instruments.KnockOut] {
        let option = @options.DoubleBarrierOption::new(
          barrier_type, low, high, 0.0, payoff, exercise,
        )
        let expected = if barrier_type == @instruments.KnockOut {
          expected_out
        } else {
          vanilla - expected_out
        }
        option.set_pricing_engine(
          @barrieroption.VannaVolgaDoubleBarrierEngine::new(
            atm,
            put,
            call,
            spot,
            domestic,
            foreign,
            (process, series) => {
              @barrieroption.SuoWangDoubleBarrierEngine::new(process, series~)
            },
            adapt_van_delta=true,
            bs_price_with_smile=vanilla,
          ),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=1.0e-4,
          rtol=0.0,
        )
        option.set_pricing_engine(
          @barrieroption.VannaVolgaDoubleBarrierEngine::new(
            atm,
            put,
            call,
            spot,
            domestic,
            foreign,
            (process, series) => {
              @barrier.AnalyticDoubleBarrierEngine::new(process, series~)
            },
            adapt_van_delta=true,
            bs_price_with_smile=vanilla,
          ),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=5.0e-3,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "doublebarrieroption.cpp::testMonteCarloDoubleBarrierWithAnalytical" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(1998, 5, 15)
    let settlement = @time.Date::new(1998, 5, 17)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let spot = 36.0
    let process = double_barrier_flat_process(
      settlement,
      @quotes.make_quote_handle(spot),
      double_barrier_flat_yield(settlement, 0.0, dc),
      double_barrier_flat_yield(settlement, 0.06, dc),
      0.20,
      dc,
      calendar=@time.Calendar::new(
        implementation=Some(@calendars.TARGET::new()),
      ),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 40.0)
    let exercise = @valuation.EuropeanExercise::new(
      @time.Date::new(1999, 5, 17),
    )
    let analytic = @barrier.AnalyticDoubleBarrierEngine::new(process)
    for barrier_type in [@instruments.KnockIn, @instruments.KnockOut] {
      let option = @options.DoubleBarrierOption::new(
        barrier_type,
        spot * 0.9,
        spot * 1.1,
        0.0,
        payoff,
        exercise,
      )
      option.set_pricing_engine(analytic)
      let expected = @valuation.Instrument::npv(option)
      let knock_in = barrier_type == @instruments.KnockIn
      let engine = @barrieroption.MakeMCDoubleBarrierEngine::new(process)
        .with_steps(5000)
        .with_antithetic_variate()
        .with_absolute_tolerance(if knock_in { 0.5 } else { 0.01 })
        .with_seed(if knock_in { 1UL } else { 10UL })
        .operator()
      option.set_pricing_engine(engine)
      let calculated = @valuation.Instrument::npv(option)
      @testkit.assert_golden(
        calculated,
        expected,
        atol=if knock_in { 0.0 } else { 0.01 },
        rtol=if knock_in { 0.01 } else { 0.0 },
      )
    }
  })
}
