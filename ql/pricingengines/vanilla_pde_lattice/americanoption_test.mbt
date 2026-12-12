// Ported from QuantLib v1.44 test-suite/americanoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2005 Joseph Wang

///|
using @vanilla_american_approx {
  type QdFpAmericanEngine,
  type QdPlusAmericanEngine,
}

///|
priv struct AmericanMarket {
  spot : @quotes.SimpleQuote
  r : @quotes.SimpleQuote
  q : @quotes.SimpleQuote
  vol : @quotes.SimpleQuote
  process : @equity.GeneralizedBlackScholesProcess
}

///|
fn american_market(
  today : @time.Date,
  s : Double,
  r : Double,
  q : Double,
  v : Double,
  dc? : @time.DayCounter,
) -> AmericanMarket raise {
  let dc = dc.unwrap_or(@daycounters.Actual365Fixed::new().to_day_counter())
  let spot = @quotes.SimpleQuote::new(Some(s))
  let r = @quotes.SimpleQuote::new(Some(r))
  let q = @quotes.SimpleQuote::new(Some(q))
  let vol = @quotes.SimpleQuote::new(Some(v))
  let rf = @yield.FlatForward::new(
    today,
    @quotes.quote_handle(r),
    day_counter=dc,
  )
  let div = @yield.FlatForward::new(
    today,
    @quotes.quote_handle(q),
    day_counter=dc,
  )
  let bv = @equityfx.BlackConstantVol::with_reference_date_quote(
    today,
    @curvebase.TermStructure::calendar(rf),
    @quotes.quote_handle(vol),
    dc,
  )
  let rf_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let div_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let vol_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  rf_handle.link_to(Some(rf))
  div_handle.link_to(Some(div))
  vol_handle.link_to(Some(bv))
  let process = @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    div_handle,
    rf_handle,
    vol_handle,
  )
  { spot, r, q, vol, process, }
}

///|
fn american_option(
  type_ : @valuation.OptionType,
  strike : Double,
  first : @time.Date,
  last : @time.Date,
) -> @options.VanillaOption raise {
  @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(type_, strike),
    @valuation.AmericanExercise::new(first, last),
  )
}

///|
fn american_npv(
  option : @options.VanillaOption,
  engine : &@instruments.OneAssetOptionEngine,
) -> Double raise {
  option.set_pricing_engine(engine)
  @valuation.Instrument::npv(option)
}

///|
fn american_european_npv(
  type_ : @valuation.OptionType,
  strike : Double,
  expiry : @time.Date,
  market : AmericanMarket,
) -> Double raise {
  let process = market.process
  let variance = process.black_volatility().get().black_variance(expiry, strike)
  let dividend_discount = process.dividend_yield().get().discount(expiry)
  let discount = process.risk_free_rate().get().discount(expiry)
  let spot = process.state_variable().get().value()
  // Preserve the analytic engine's evaluation order for tight NPV comparisons.
  let growth = dividend_discount * discount / discount
  @formulas.BlackScholesCalculator::from_payoff(
    @instruments.PlainVanillaPayoff::new(type_, strike),
    spot,
    growth,
    variance.sqrt(),
    discount,
  ).value()
}

///|
priv struct JuRow {
  type_ : @valuation.OptionType
  strike : Double
  spot : Double
  q : Double
  r : Double
  t : Double
  vol : Double
  expected : Double
}

///|
fn ju_rows() -> Array[JuRow] {
  let inputs : Array[
    (
      @valuation.OptionType,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
      Double,
    ),
  ] = [
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.0833, 0.2, 0.006),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.3333, 0.2, 0.201),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.5833, 0.2, 0.433),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.0833, 0.2, 0.851),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.3333, 0.2, 1.576),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.5833, 0.2, 1.984),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.0833, 0.2, 5.000),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.3333, 0.2, 5.084),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.5833, 0.2, 5.260),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.0833, 0.3, 0.078),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.3333, 0.3, 0.697),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.5833, 0.3, 1.218),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.0833, 0.3, 1.309),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.3333, 0.3, 2.477),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.5833, 0.3, 3.161),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.0833, 0.3, 5.059),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.3333, 0.3, 5.699),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.5833, 0.3, 6.231),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.0833, 0.4, 0.247),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.3333, 0.4, 1.344),
    (Put, 35.0, 40.0, 0.0, 0.0488, 0.5833, 0.4, 2.150),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.0833, 0.4, 1.767),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.3333, 0.4, 3.381),
    (Put, 40.0, 40.0, 0.0, 0.0488, 0.5833, 0.4, 4.342),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.0833, 0.4, 5.288),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.3333, 0.4, 6.501),
    (Put, 45.0, 40.0, 0.0, 0.0488, 0.5833, 0.4, 7.367),
    (Call, 100.0, 80.0, 0.07, 0.03, 3.0, 0.2, 2.605),
    (Call, 100.0, 90.0, 0.07, 0.03, 3.0, 0.2, 5.182),
    (Call, 100.0, 100.0, 0.07, 0.03, 3.0, 0.2, 9.065),
    (Call, 100.0, 110.0, 0.07, 0.03, 3.0, 0.2, 14.430),
    (Call, 100.0, 120.0, 0.07, 0.03, 3.0, 0.2, 21.398),
    (Call, 100.0, 80.0, 0.07, 0.03, 3.0, 0.4, 11.336),
    (Call, 100.0, 90.0, 0.07, 0.03, 3.0, 0.4, 15.711),
    (Call, 100.0, 100.0, 0.07, 0.03, 3.0, 0.4, 20.760),
    (Call, 100.0, 110.0, 0.07, 0.03, 3.0, 0.4, 26.440),
    (Call, 100.0, 120.0, 0.07, 0.03, 3.0, 0.4, 32.709),
    (Call, 100.0, 80.0, 0.07, 0.00001, 3.0, 0.3, 5.552),
    (Call, 100.0, 90.0, 0.07, 0.00001, 3.0, 0.3, 8.868),
    (Call, 100.0, 100.0, 0.07, 0.00001, 3.0, 0.3, 13.158),
    (Call, 100.0, 110.0, 0.07, 0.00001, 3.0, 0.3, 18.458),
    (Call, 100.0, 120.0, 0.07, 0.00001, 3.0, 0.3, 24.786),
    (Call, 100.0, 80.0, 0.03, 0.07, 3.0, 0.3, 12.177),
    (Call, 100.0, 90.0, 0.03, 0.07, 3.0, 0.3, 17.411),
    (Call, 100.0, 100.0, 0.03, 0.07, 3.0, 0.3, 23.402),
    (Call, 100.0, 110.0, 0.03, 0.07, 3.0, 0.3, 30.028),
    (Call, 100.0, 120.0, 0.03, 0.07, 3.0, 0.3, 37.177),
  ]
  inputs.map(row => {
    let (type_, strike, spot, q, r, t, vol, expected) = row
    { type_, strike, spot, q, r, t, vol, expected, }
  })
}

///|
fn american_actual360() -> @time.DayCounter {
  @daycounters.Actual360::new().to_day_counter()
}

///|
fn american_test_today() -> @time.Date raise {
  let today = @time.Date::todays_date()
  @observe.Settings::set(evaluation_date=Some(today))
  today
}

///|
fn american_apply_ju_row(market : AmericanMarket, row : JuRow) -> Unit {
  market.spot.set_value(row.spot)
  market.r.set_value(row.r)
  market.q.set_value(row.q)
  market.vol.set_value(row.vol)
}

///|
test "americanoption.cpp::testFdValues" {
  @observe.with_saved_settings(() => {
    let today = american_test_today()
    let market = american_market(
      today,
      0.0,
      0.0,
      0.0,
      0.0,
      dc=american_actual360(),
    )
    let fine = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
      market.process,
      t_grid=100,
      x_grid=400,
    )
    // Despite the variable name qrPlusEngine, v1.44 constructs a second FD engine.
    let default_grid = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
      market.process,
    )
    for row in ju_rows() {
      american_apply_ju_row(market, row)
      let expiry = today.add_days((row.t * 360.0).round().to_int())
      let option = american_option(row.type_, row.strike, today, expiry)
      let price = american_npv(option, fine)
      @testkit.assert_golden(price, row.expected, atol=8.0e-2, rtol=0.0)
      @testkit.assert_golden(
        american_npv(option, default_grid),
        price,
        atol=2.0e-2,
        rtol=0.0,
      )
    }
  })
}

///|
fn check_american_fd_greeks(
  make_engine : (@equity.GeneralizedBlackScholesProcess) -> &@instruments.OneAssetOptionEngine raise,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let today = american_test_today()
    let market = american_market(
      today,
      0.0,
      0.0,
      0.0,
      0.0,
      dc=american_actual360(),
    )
    let types : Array[@valuation.OptionType] = [Call, Put]
    let u = 100.0
    let du = u * 1.0e-4
    for type_ in types {
      for strike in [50.0, 99.5, 100.0, 100.5, 150.0] {
        for years in [1, 2] {
          let expiry = today.add_period(@time.Period::new(years, Years))
          let option = american_option(type_, strike, today, expiry)
          option.set_pricing_engine(make_engine(market.process))
          for q in [0.04, 0.05, 0.06] {
            for r in [0.01, 0.05, 0.15] {
              for v in [0.11, 0.50, 1.20] {
                market.spot.set_value(u)
                market.q.set_value(q)
                market.r.set_value(r)
                market.vol.set_value(v)
                let value = @valuation.Instrument::npv(option)
                let delta = option.option.delta()
                let gamma = option.option.gamma()
                if value > u * 1.0e-5 {
                  market.spot.set_value(u + du)
                  let value_p = @valuation.Instrument::npv(option)
                  let delta_p = option.option.delta()
                  market.spot.set_value(u - du)
                  let value_m = @valuation.Instrument::npv(option)
                  let delta_m = option.option.delta()
                  market.spot.set_value(u)
                  let expected_delta = (value_p - value_m) / (2.0 * du)
                  let expected_gamma = (delta_p - delta_m) / (2.0 * du)
                  @testkit.assert_golden(
                    delta / u,
                    expected_delta / u,
                    atol=7.0e-4,
                    rtol=0.0,
                  )
                  @testkit.assert_golden(
                    gamma / u,
                    expected_gamma / u,
                    atol=2.0e-4,
                    rtol=0.0,
                  )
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
test "americanoption.cpp::testFdAmericanGreeks" {
  check_american_fd_greeks(process => {
    @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(process, t_grid=50)
  })
}

///|
test "americanoption.cpp::testFdShoutGreeks" {
  check_american_fd_greeks(process => {
    @vanilla_pde_lattice.FdBlackScholesShoutEngine::new(process, t_grid=50)
  })
}

///|
test "americanoption.cpp::testFDShoutNPV" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 2, 4)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(today, 100.0, 0.06, 0.03, 0.25)
    let expiry = today.add_period(@time.Period::new(5, Years))
    let engine = @vanilla_pde_lattice.FdBlackScholesShoutEngine::new(
      market.process,
      t_grid=400,
      x_grid=200,
    )
    let rows : Array[(Double, @valuation.OptionType, Double)] = [
      (105.0, Put, 19.136),
      (105.0, Call, 28.211),
      (120.0, Put, 28.02),
      (80.0, Call, 40.785),
    ]
    for (strike, type_, expected) in rows {
      let option = @options.VanillaOption::new(
        @instruments.PlainVanillaPayoff::new(type_, strike),
        @valuation.AmericanExercise::from_latest(expiry),
      )
      @testkit.assert_golden(
        american_npv(option, engine),
        expected,
        atol=2.0e-2,
        rtol=0.0,
      )
    }
  })
}

///|
fn american_discount_ratio(
  market : AmericanMarket,
  to : @time.Date,
  from : @time.Date,
) -> Double raise {
  let curve = market.process.risk_free_rate().get()
  @yield.YieldTermStructure::discount(curve, to) /
  @yield.YieldTermStructure::discount(curve, from)
}

///|
test "americanoption.cpp::testZeroVolFDShoutNPV" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 2, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(today, 100.0, 0.07, 0.03, 1.0e-6)
    let expiry = today.add_period(@time.Period::new(1, Years))
    let div_date = today.add_period(@time.Period::new(3, Months))
    let dividends = @core.dividend_vector([div_date][:], [10.0][:])
    let vanilla = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::with_dividends(
      market.process,
      dividends,
      t_grid=50,
      x_grid=50,
    )
    let shout = @vanilla_pde_lattice.FdBlackScholesShoutEngine::with_dividends(
      market.process,
      dividends,
      t_grid=50,
      x_grid=50,
    )
    let option = american_option(Put, 100.0, today, expiry)
    let expected = american_npv(option, vanilla)
    let calculated = american_npv(option, shout) /
      american_discount_ratio(market, expiry, div_date)
    @testkit.assert_golden(calculated, expected, atol=1.0e-3, rtol=0.0)
  })
}

///|
test "americanoption.cpp::testLargeDividendShoutNPV" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 2, 21)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(today, 100.0, 0.0, 0.0, 0.25)
    let expiry = today.add_period(@time.Period::new(6, Months))
    let div_date = today.add_period(@time.Period::new(3, Months))
    let dividends = @core.dividend_vector([div_date][:], [30.0][:])
    let shout = @vanilla_pde_lattice.FdBlackScholesShoutEngine::with_dividends(
      market.process,
      dividends,
      t_grid=100,
      x_grid=400,
    )
    let reference = @vanilla_pde_lattice.FdBlackScholesShoutEngine::new(
      market.process,
      t_grid=100,
      x_grid=400,
    )
    let calculated = american_npv(
      american_option(Call, 80.0, today, expiry),
      shout,
    )
    let expected = american_npv(
        american_option(Call, 80.0, today, div_date),
        reference,
      ) *
      american_discount_ratio(market, expiry, div_date)
    @testkit.assert_golden(calculated, expected, atol=5.0e-2, rtol=0.0)
  })
}

///|
fn american_dividend_engine(
  market : AmericanMarket,
  dates : Array[@time.Date],
  amounts : Array[Double],
  model : @vanilla_pde_lattice.CashDividendModel,
) -> @vanilla_pde_lattice.FdBlackScholesVanillaEngine raise {
  @vanilla_pde_lattice.MakeFdBlackScholesVanillaEngine::new(market.process)
  .withTGrid(100)
  .withXGrid(400)
  .withCashDividends(dates, amounts)
  .withCashDividendModel(model)
  .build()
}

///|
test "americanoption.cpp::testEscrowedVsSpotAmericanOption" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 2, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(
      today,
      100.0,
      0.04,
      0.08,
      0.3,
      dc=american_actual360(),
    )
    let expiry = today.add_period(@time.Period::new(12, Months))
    let div_date = today.add_period(@time.Period::new(10, Months))
    let option = american_option(Call, 100.0, today, expiry)
    let dividends = @core.dividend_vector([div_date][:], [10.0][:])
    let spot = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::with_dividends(
      market.process,
      dividends,
      t_grid=100,
      x_grid=400,
    )
    let spot_npv = american_npv(option, spot)
    let spot_delta = option.option.delta()
    market.vol.set_value(100.0 / 90.0 * 0.3)
    let escrowed = american_dividend_engine(
      market,
      [div_date],
      [10.0],
      Escrowed,
    )
    let escrowed_npv = american_npv(option, escrowed)
    let escrowed_delta = option.option.delta()
    @testkit.assert_golden(escrowed_npv, spot_npv, atol=1.0e-2, rtol=0.0)
    @testkit.assert_golden(escrowed_delta, spot_delta, atol=1.0e-2, rtol=0.0)
  })
}

///|
fn assert_american_theta_error(option : @options.VanillaOption) -> Unit raise {
  let outcome = Ok(option.option.theta()) catch { err => Err(err) }
  guard outcome
    is Err(
      @base.QlError::Requirement(_)
      | @base.QlError::Failure(_)
      | @base.QlError::Postcondition(_)
      | @base.QlError::Assertion(_),
    ) else {
    fail("expected a QuantLib error for theta on a dividend date")
  }
}

///|
test "americanoption.cpp::testTodayIsDividendDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2021, 2, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(
      today,
      100.0,
      0.07,
      0.05,
      0.3,
      dc=american_actual360(),
    )
    let expiry = today.add_period(@time.Period::new(12, Months))
    let next_dividend = today.add_period(@time.Period::new(11, Months))
    let dates = [today, next_dividend]
    let amounts = [5.0, 5.0]
    let option = american_option(Put, 90.0, today, expiry)
    let spot = american_dividend_engine(market, dates, amounts, Spot)
    let escrowed = american_dividend_engine(market, dates, amounts, Escrowed)
    let spot_npv = american_npv(option, spot)
    let spot_delta = option.option.delta()
    assert_american_theta_error(option)
    market.vol.set_value(100.0 / 95.0 * 0.3)
    let escrowed_npv = american_npv(option, escrowed)
    let escrowed_delta = option.option.delta()
    assert_american_theta_error(option)
    @testkit.assert_golden(escrowed_npv, spot_npv, atol=5.0e-2, rtol=0.0)
    @testkit.assert_golden(escrowed_delta, spot_delta, atol=5.0e-2, rtol=0.0)

    dates[0] = today.add_days(1)
    let spot = american_dividend_engine(market, dates, amounts, Spot)
    let escrowed = american_dividend_engine(market, dates, amounts, Escrowed)
    market.vol.set_value(0.3)
    let spot_npv = american_npv(option, spot)
    market.vol.set_value(100.0 / 95.0 * 0.3)
    let escrowed_npv = american_npv(option, escrowed)
    ignore(option.option.theta())
    @testkit.assert_golden(escrowed_npv, spot_npv, atol=5.0e-2, rtol=0.0)
  })
}

///|
test "americanoption.cpp::testCallPutParity" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 4, 8)
    @observe.Settings::set(evaluation_date=Some(today))
    for
      (spot, strike, days, vol, r, q) in [
        (100.0, 100.0, 365, 0.5, 0.15, 0.02),
        (100.0, 90.0, 365, 0.5, 0.15, 0.02),
        (100.0, 125.0, 730, 0.4, 0.15, 0.05),
        (100.0, 125.0, 730, 0.4, 0.06, 0.05),
      ] {
      let expiry = today.add_days(days)
      let t_grid = (days.to_double() / 365.0 * 50.0).to_int()
      let put_market = american_market(today, spot, r, q, vol)
      let call_market = american_market(today, strike, q, r, vol)
      let put_engine = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
        put_market.process,
        t_grid~,
        x_grid=400,
      )
      let call_engine = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
        call_market.process,
        t_grid~,
        x_grid=400,
      )
      let put = american_npv(
        american_option(Put, strike, today, expiry),
        put_engine,
      )
      let call = american_npv(
        american_option(Call, spot, today, expiry),
        call_engine,
      )
      @testkit.assert_golden(put, call, atol=0.001, rtol=0.0)
    }
  })
}

///|
test "americanoption.cpp::testFdEarliestExerciseDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = today.add_period(@time.Period::new(1, Years))
    let market = american_market(today, 80.0, 0.05, 0.0, 0.25)
    let engine = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
      market.process,
      t_grid=200,
      x_grid=200,
      damping_steps=0,
    )
    let full = american_npv(
      american_option(Put, 100.0, today, maturity),
      engine,
    )
    let euro = american_european_npv(Put, 100.0, maturity, market)
    assert_true(full - euro > 1.0)
    let late_start = maturity.sub_period(@time.Period::new(3, Months))
    let late = american_npv(
      american_option(Put, 100.0, late_start, maturity),
      engine,
    )
    assert_true(full - late > 0.01)
    assert_true(late > euro + 0.01)
    let mid_start = maturity.sub_period(@time.Period::new(6, Months))
    let middle = american_npv(
      american_option(Put, 100.0, mid_start, maturity),
      engine,
    )
    assert_true(middle >= late - 1.0e-8)
    assert_true(full >= middle - 1.0e-8)
  })
}

///|
test "americanoption.cpp::testQdNegativeDividendYield" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 12, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@time.Period::new(18, Months))
    let market = american_market(today, 100.0, 0.0, 0.0, 0.4)
    let option = american_option(Put, 90.0, today, expiry)
    let plus = QdPlusAmericanEngine::new(Some(market.process))
    let fp = QdFpAmericanEngine::new(Some(market.process))
    let fdm = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
      market.process,
      t_grid=800,
      x_grid=200,
    )
    let tol = 1.5e-2
    for r in [0.025, 0.5, 0.0, 1.0e-6] {
      market.r.set_value(r)
      for q in [-0.05, -0.1, -0.5, 0.0] {
        market.q.set_value(q)
        let fp_price = american_npv(option, fp)
        let plus_price = american_npv(option, plus)
        let fdm_price = american_npv(option, fdm)
        @testkit.assert_golden(fp_price, fdm_price, atol=tol, rtol=0.0)
        @testkit.assert_golden(plus_price, fdm_price, atol=5.0 * tol, rtol=0.0)
      }
    }
  })
}
