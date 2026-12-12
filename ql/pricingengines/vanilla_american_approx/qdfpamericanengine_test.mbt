// Ported from QuantLib v1.44 test-suite/americanoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2005 Joseph Wang

///|
using @vanilla_american_approx {
  type FixedPointEquation,
  type QdFpAmericanEngine,
  type QdFpLegendreScheme,
  type QdFpLegendreTanhSinhScheme,
  type QdFpTanhSinhIterationScheme,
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
test "americanoption.cpp::testQdFpIterationScheme" {
  let tol = 1.0e-8
  let schemes : Array[&@vanilla_american_approx.QdFpIterationScheme] = [
    QdFpLegendreScheme::new(32, 6, 18, 36),
    QdFpLegendreTanhSinhScheme::new(32, 6, 18, tol),
    QdFpTanhSinhIterationScheme::new(6, 18, tol),
  ]
  let normal = @distributions.NormalDistribution::new()
  for scheme in schemes {
    assert_eq(scheme.get_number_of_chebyshev_interpolation_nodes(), 18)
    assert_eq(scheme.get_number_of_jacobi_newton_fixed_point_steps(), 1)
    assert_eq(scheme.get_number_of_naive_fixed_point_steps(), 5)
    let fixed = scheme
      .get_fixed_point_integrator()
      .call(x => normal.evaluate(x), -10.0, 10.0)
    let price = scheme
      .get_exercise_boundary_to_price_integrator()
      .call(x => normal.evaluate(x), -10.0, 10.0)
    @testkit.assert_golden(fixed, 1.0, atol=tol, rtol=0.0)
    @testkit.assert_golden(price, 1.0, atol=tol, rtol=0.0)
  }
}

///|
test "americanoption.cpp::testAndersenLakeHighPrecisionExample" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 7, 25)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@time.Period::new(1, Years))
    let rows = [
      (24, 3, 9, 0.05, 0.1069528125898476, 0.1069524359360852, 1.0e-6),
      (5, 1, 4, 0.05, 0.1070237787625299, 0.1070042740171235, 1.0e-3),
      (11, 2, 5, 0.05, 0.106938750864602, 0.1069479057531648, 1.0e-4),
      (35, 8, 16, 0.05, 0.1069527032381714, 0.106952558361499, 1.0e-9),
      (65, 8, 32, 0.05, 0.1069527028247546, 0.1069526779971959, 1.0e-11),
      (5, 1, 4, 0.075, 0.3674420299196104, 0.3674766444325588, 1.0e-3),
      (11, 2, 5, 0.075, 0.3671056766787473, 0.3671024005532715, 1.0e-4),
      (35, 8, 16, 0.075, 0.3671116758420414, 0.3671111055677869, 1.0e-9),
      (65, 8, 32, 0.075, 0.3671112309062572, 0.3671111267813689, 1.0e-11),
    ]
    for (l, m, n, r, a, b, tol) in rows {
      let market = american_market(today, 100.0, r, 0.05, 0.25)
      let option = american_option(Put, 100.0, today, expiry)
      let european = american_european_npv(Put, 100.0, expiry, market)
      let equations : Array[(FixedPointEquation, Double)] = [
        (FP_A, a),
        (FP_B, b),
      ]
      for (equation, expected) in equations {
        let scheme = QdFpLegendreTanhSinhScheme::new(l, m, n, tol)
        let engine = QdFpAmericanEngine::new(
          Some(market.process),
          iteration_scheme=scheme,
          fp_equation=equation,
        )
        @testkit.assert_golden(
          american_npv(option, engine) - european,
          expected,
          atol=tol,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "americanoption.cpp::testQdEngineStandardExample" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 6, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@time.Period::new(1, Years))
    let market = american_market(today, 100.0, 0.075, 0.05, 0.25)
    let option = american_option(Put, 95.0, today, expiry)
    let european = american_european_npv(Put, 95.0, expiry, market)
    let equations : Array[(FixedPointEquation, Double)] = [
      (FP_A, 0.2386475283369327),
      (FP_B, 0.2386596962737606),
    ]
    for (equation, expected) in equations {
      let scheme = QdFpLegendreScheme::new(32, 2, 15, 48)
      let engine = QdFpAmericanEngine::new(
        Some(market.process),
        iteration_scheme=scheme,
        fp_equation=equation,
      )
      @testkit.assert_golden(
        american_npv(option, engine) - european,
        expected,
        atol=7.0e-15,
        rtol=0.0,
      )
    }
  })
}

///|
priv struct QdFpGaussLobattoScheme {
  steps : Int32
  nodes : Int32
  quadrature : &@integrals.Integrator
}

///|
fn QdFpGaussLobattoScheme::new(
  m : Int32,
  n : Int32,
  eps : Double,
) -> QdFpGaussLobattoScheme raise {
  {
    steps: m,
    nodes: n,
    quadrature: @integrals.GaussLobattoIntegral::new(
      100000,
      @base.QL_MAX_REAL,
      relative_accuracy=0.1 * eps,
    ),
  }
}

///|
impl @vanilla_american_approx.QdFpIterationScheme for QdFpGaussLobattoScheme with fn get_number_of_chebyshev_interpolation_nodes(
  self,
) {
  self.nodes
}

///|
impl @vanilla_american_approx.QdFpIterationScheme for QdFpGaussLobattoScheme with fn get_number_of_naive_fixed_point_steps(
  self,
) {
  self.steps - 1
}

///|
impl @vanilla_american_approx.QdFpIterationScheme for QdFpGaussLobattoScheme with fn get_number_of_jacobi_newton_fixed_point_steps(
  _self,
) {
  1
}

///|
impl @vanilla_american_approx.QdFpIterationScheme for QdFpGaussLobattoScheme with fn get_fixed_point_integrator(
  self,
) {
  self.quadrature
}

///|
impl @vanilla_american_approx.QdFpIterationScheme for QdFpGaussLobattoScheme with fn get_exercise_boundary_to_price_integrator(
  self,
) {
  self.quadrature
}

///|
test "americanoption.cpp::testQdEngineWithLobattoIntegral" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 11, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@time.Period::new(2, Years))
    let market = american_market(today, 36.0, 0.075, 0.01, 0.40)
    let option = american_option(Put, 40.0, today, expiry)
    let lobatto = QdFpGaussLobattoScheme::new(10, 30, 1.0e-10)
    let equations : Array[FixedPointEquation] = [FP_A, FP_B]
    for equation in equations {
      let high_engine = QdFpAmericanEngine::new(
        Some(market.process),
        iteration_scheme=QdFpAmericanEngine::high_precision_scheme(),
        fp_equation=equation,
      )
      let lobatto_engine = QdFpAmericanEngine::new(
        Some(market.process),
        iteration_scheme=lobatto,
        fp_equation=equation,
      )
      for s in [36.0, 40.0 - 1.0e-8, 40.0, 40.0 + 1.0e-8, 50.0] {
        market.spot.set_value(s)
        let high_npv = american_npv(option, high_engine)
        let lobatto_npv = american_npv(option, lobatto_engine)
        assert_false(lobatto_npv.is_nan())
        @testkit.assert_golden(lobatto_npv, high_npv, atol=1.0e-11, rtol=0.0)
      }
    }
  })
}

///|
test "americanoption.cpp::testBulkQdFpAmericanEngine" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 6, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(today, 1.0, 0.0, 0.0, 0.0)
    let process = Some(market.process)
    let fast = QdFpAmericanEngine::new(
      process,
      iteration_scheme=QdFpAmericanEngine::fast_scheme(),
    )
    let accurate = QdFpAmericanEngine::new(
      process,
      iteration_scheme=QdFpAmericanEngine::accurate_scheme(),
    )
    let lobatto = QdFpAmericanEngine::new(
      process,
      iteration_scheme=QdFpGaussLobattoScheme::new(3, 7, 1.0e-5),
    )
    let stats_accurate = @statistics.IncrementalStatistics::new()
    let stats_lobatto = @statistics.IncrementalStatistics::new()
    for days in [30, 182, 365] {
      let option = american_option(Put, 100.0, today, today.add_days(days))
      for r in [0.02, 0.04, 0.06, 0.1] {
        market.r.set_value(r)
        for q in [0.0, 0.04, 0.08, 0.12] {
          market.q.set_value(q)
          for vol in [0.1, 0.25, 0.6] {
            market.vol.set_value(vol)
            for s in [25.0, 75.0, 100.0, 125.0, 200.0] {
              market.spot.set_value(s)
              let fast_npv = american_npv(option, fast)
              let accurate_npv = american_npv(option, accurate)
              stats_accurate.add((fast_npv - accurate_npv).abs())
              let lobatto_npv = american_npv(option, lobatto)
              stats_lobatto.add((accurate_npv - lobatto_npv).abs())
            }
          }
        }
      }
    }
    for stats in [stats_accurate, stats_lobatto] {
      @testkit.assert_golden(
        stats.standard_deviation(),
        0.0,
        atol=1.0e-4,
        rtol=0.0,
      )
      @testkit.assert_golden(stats.max(), 0.0, atol=2.5e-3, rtol=0.0)
    }
  })
}

///|
test "americanoption.cpp::testQdEnginesNotBelowExerciseValue" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 8, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let cases : Array[
      (@valuation.OptionType, Double, Double, Double, Double, Int32),
    ] = [
      (Call, 60.0, -0.10, 0.06, 0.40, 10),
      (Call, 80.0, -0.05, 0.06, 0.20, 10),
      (Put, 140.0, 0.06, 0.0, 0.20, 10),
    ]
    for (type_, strike, r, q, vol, years) in cases {
      let market = american_market(today, 100.0, r, q, vol)
      let expiry = today.add_period(@time.Period::new(years, Years))
      let payoff = @instruments.PlainVanillaPayoff::new(type_, strike)
      let intrinsic = @valuation.Payoff::evaluate(payoff, 100.0)
      let engines : Array[&@instruments.OneAssetOptionEngine] = [
        QdPlusAmericanEngine::new(Some(market.process)),
        QdFpAmericanEngine::new(Some(market.process)),
      ]
      for engine in engines {
        let option = american_option(type_, strike, today, expiry)
        assert_true(american_npv(option, engine) >= intrinsic)
      }
    }
  })
}
