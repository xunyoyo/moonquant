// Ported from QuantLib v1.44 test-suite/americanoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2005 Joseph Wang

///|
using @vanilla_american_approx {
  type JuQuadraticApproximationEngine,
  type BaroneAdesiWhaleyApproximationEngine,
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
test "americanoption.cpp::testJuValues" {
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
    for row in ju_rows() {
      american_apply_ju_row(market, row)
      let expiry = today.add_days((row.t * 360.0).round().to_int())
      let option = american_option(row.type_, row.strike, today, expiry)
      let engine = JuQuadraticApproximationEngine::new(market.process)
      @testkit.assert_golden(
        american_npv(option, engine),
        row.expected,
        atol=1.0e-3,
        rtol=0.0,
      )
    }
  })
}

///|
test "americanoption.cpp::testJuValuesAtZeroRate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 8, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(
      today,
      100.0,
      0.0,
      0.04,
      0.30,
      dc=american_actual360(),
    )
    let expiry = today.add_period(@time.Period::new(1, Years))
    let engine = JuQuadraticApproximationEngine::new(market.process)
    let types : Array[@valuation.OptionType] = [Call, Put]
    for type_ in types {
      for q in [0.04, 0.0] {
        for s in [70.0, 85.0, 100.0, 115.0, 130.0] {
          let option = american_option(type_, 100.0, today, expiry)
          option.set_pricing_engine(engine)
          market.spot.set_value(s)
          market.q.set_value(q)
          market.r.set_value(0.0)
          let calculated = @valuation.Instrument::npv(option)
          market.r.set_value(1.0e-10)
          let expected = @valuation.Instrument::npv(option)
          @testkit.assert_golden(calculated, expected, atol=1.0e-6, rtol=0.0)
        }
      }
    }
  })
}

///|
test "americanoption.cpp::testBaroneAdesiWhaleyAndJuAtLowVolatility" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 5, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(180)
    let market = american_market(today, 100.0, 0.05, 0.02, 0.20)
    let types : Array[@valuation.OptionType] = [Put, Call]
    for type_ in types {
      for s in [80.0, 100.0, 120.0] {
        for v in [1.0e-3, 5.0e-4, 0.0] {
          market.spot.set_value(s)
          market.vol.set_value(v)
          let payoff = @instruments.PlainVanillaPayoff::new(type_, 100.0)
          let intrinsic = @valuation.Payoff::evaluate(payoff, s)
          let floor = american_european_npv(type_, 100.0, expiry, market).max(
            intrinsic,
          )
          let engines : Array[&@instruments.OneAssetOptionEngine] = [
            BaroneAdesiWhaleyApproximationEngine::new(market.process),
            JuQuadraticApproximationEngine::new(market.process),
          ]
          for engine in engines {
            let option = american_option(type_, 100.0, today, expiry)
            let calculated = american_npv(option, engine)
            assert_true(
              calculated >= floor - 1.0e-6 && calculated <= floor + 1.0e-2,
            )
          }
        }
      }
    }
  })
}

///|
test "americanoption.cpp::testJuNotBelowExerciseValue" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 8, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let cases : Array[
      (@valuation.OptionType, Double, Double, Double, Double, Int32),
    ] = [
      (Call, 60.0, 0.03, 0.02, 0.10, 3),
      (Call, 60.0, 0.06, 0.04, 0.10, 10),
      (Put, 140.0, 0.03, 0.04, 0.03, 10),
    ]
    for (type_, strike, r, q, v, years) in cases {
      let market = american_market(today, 100.0, r, q, v)
      let expiry = today.add_period(@time.Period::new(years, Years))
      let payoff = @instruments.PlainVanillaPayoff::new(type_, strike)
      let intrinsic = @valuation.Payoff::evaluate(payoff, 100.0)
      let option = american_option(type_, strike, today, expiry)
      assert_true(
        american_npv(
          option,
          JuQuadraticApproximationEngine::new(market.process),
        ) >=
        intrinsic,
      )
    }
  })
}

///|
fn assert_american_negative_rate(
  option : @options.VanillaOption,
  engine : &@instruments.OneAssetOptionEngine,
) -> Unit raise {
  let result = Ok(american_npv(option, engine)) catch { err => Err(err) }
  guard result is Err(@base.QlError::Requirement(message)) else {
    fail("expected a negative interest rates requirement error")
  }
  assert_true(message.contains("negative interest rates"))
}

///|
test "americanoption.cpp::testBaroneAdesiWhaleyNegativeRates" {
  @observe.with_saved_settings(() => {
    let today = american_test_today()
    let expiry = today.add_period(@time.Period::new(1, Years))
    let market = american_market(
      today,
      36.0,
      -0.012,
      0.0,
      0.20,
      dc=american_actual360(),
    )
    let baw = BaroneAdesiWhaleyApproximationEngine::new(market.process)
    let ju = JuQuadraticApproximationEngine::new(market.process)
    let put = american_option(Put, 40.0, today, expiry)
    let reference = american_european_npv(Put, 40.0, expiry, market)
    @testkit.assert_golden(
      american_npv(put, baw),
      reference,
      atol=1.0e-6,
      rtol=0.0,
    )
    @testkit.assert_golden(
      american_npv(put, ju),
      reference,
      atol=1.0e-6,
      rtol=0.0,
    )
    market.q.set_value(0.06)
    assert_american_negative_rate(
      american_option(Call, 40.0, today, expiry),
      baw,
    )
    market.spot.set_value(100.0)
    market.q.set_value(0.0)
    market.r.set_value(-0.05)
    market.vol.set_value(0.03)
    let long_expiry = today.add_period(@time.Period::new(3, Years))
    let call = american_option(Call, 80.0, today, long_expiry)
    assert_american_negative_rate(call, baw)
    assert_american_negative_rate(call, ju)
  })
}

///|
test "americanoption.cpp::testQdPlusBoundaryValues" {
  let engine = @vanilla_american_approx.QdPlusAmericanEngine::new(
    None,
    interpolation_points=10,
  )
  for
    (tau, expected) in [
      (4.9, 87.76960949965387),
      (4.0, 88.39053003614612),
      (2.5, 90.14327315762256),
      (1.0, 94.49793803095984),
      (0.1, 106.2588964442338),
    ] {
    let (evaluations, boundary) = engine.put_exercise_boundary_at_tau(
      100.0, 120.0, 0.1, 0.03, 0.25, 5.0, tau,
    )
    @testkit.assert_golden(boundary, expected, atol=1.0e-12, rtol=0.0)
    assert_true(evaluations <= 10)
  }
}

///|
test "americanoption.cpp::testQdPlusBoundaryConvergence" {
  let cases = [
    (0.10, 0.03, 120.0, 2000),
    (0.0001, 0.03, 120.0, 2000),
    (0.0001, 0.000002, 120.0, 2000),
    (0.01, 0.75, 120.0, 2000),
    (0.03, 0.0, 30.0, 2000),
    (0.03, 0.0, 1.0e7, 2500),
    (0.075, 0.0, 1.0e-8, 2000),
  ]
  let solvers : Array[@vanilla_american_approx.SolverType] = [
    Brent,
    Newton,
    Ridder,
    Halley,
    SuperHalley,
  ]
  for (r, q, strike, limit) in cases {
    for solver in solvers {
      let engine = @vanilla_american_approx.QdPlusAmericanEngine::new(
        None,
        interpolation_points=@base.null(),
        solver_type=solver,
        eps=1.0e-8,
      )
      let mut evaluations = 0
      for tau = 0.0; tau < 10.0; tau = tau + 0.1 {
        let (count, _) = engine.put_exercise_boundary_at_tau(
          100.0, strike, r, q, 0.25, 10.0, tau,
        )
        evaluations += count
      }
      let max_evaluations = match solver {
        Halley | SuperHalley => 750
        _ => limit
      }
      assert_true(evaluations <= max_evaluations)
    }
  }
}

///|
test "americanoption.cpp::testQdAmericanEngines" {
  let edges : Array[
    (
      @valuation.OptionType,
      Double,
      Double,
      Int32,
      Double,
      Double,
      Double,
      Double,
      Double,
    ),
  ] = [
    (Put, 100.0, 120.0, 3650, 0.25, 0.10, 0.03, 22.97383256003585, 1.0e-8),
    (Call, 120.0, 100.0, 3650, 0.25, 0.03, 0.10, 22.97383256003585, 1.0e-8),
    (Put, 100.0, 0.0, 365, 0.25, 0.02, 0.02, 0.0, 1.0e-14),
    (Put, 100.0, 1.0e-8, 365, 0.25, 0.02, 0.02, 0.0, 1.0e-14),
    (Call, 100.0, 0.0, 365, 0.25, 0.05, 0.01, 100.0, 1.0e-11),
    (Call, 100.0, 1.0e-7, 365, 0.25, 0.05, 0.01, 100.0 - 1.0e-7, 1.0e-9),
    (Call, 100.0, 50.0, 365, 0.0, 0.05, 0.01, 51.4435121498811085, 1.0e-10),
    (Call, 100.0, 50.0, 365, 1.0e-8, 0.05, 0.01, 51.4435121498811156, 1.0e-8),
    (
      Put,
      100.0,
      120.0,
      4 * 3650,
      1.0e-6,
      0.01,
      0.50,
      108.980920365700442,
      1.0e-4,
    ),
    (Put, 100.0, 120.0, 4 * 3650, 0.0, 0.01, 0.50, 108.980904561184602, 1.0e-10),
    (Put, 100.0, 120.0, 365, 1.0e-7, 0.05, 0.01, 20.0, 1.0e-9),
    (Put, 100.0, 120.0, 365, 0.0, 0.05, 0.01, 20.0, 1.0e-12),
    (Put, 100.0, 120.0, 365, 1.0e-7, 0.00, 0.05, 24.8770575499286082, 1.0e-8),
    (Put, 100.0, 120.0, 365, 0.0, 0.00, 0.05, 24.8770575499286082, 1.0e-10),
    (Put, 1.0e-6, 120.0, 365, 0.25, -0.075, 0.05, 129.346097154926355, 1.0e-9),
    (Put, 0.0, 120.0, 365, 0.25, -0.075, 0.05, 129.346098106155779, 1.0e-10),
    (Call, 1.0e-6, 120.0, 365, 0.25, 0.075, 0.05, 0.0, 1.0e-14),
    (Call, 0.0, 120.0, 365, 0.25, 0.075, 0.05, 0.0, 1.0e-14),
    (Put, 100.0, 120.0, 1, 0.25, 0.05, 0.0, 20.0, 1.0e-10),
    (Put, 100.0, 120.0, 0, 0.25, 0.05, 0.0, 0.0, 1.0e-14),
    (Put, 0.0, 0.0, 365, 0.0, 0.0, 0.0, 0.0, 1.0e-14),
    (Call, 100.0, 1.0e-7, 365, 1.0e-8, 0.05, 0.025, 100.0 - 1.0e-7, 1.0e-8),
    (Call, 100.0, 0.0, 365, 1.0e-8, 0.05, 0.025, 100.0, 1.0e-8),
    (Call, 100.0, 1.0e-7, 365, 0.0, 0.05, 0.025, 100.0 - 1.0e-7, 1.0e-8),
    (Call, 100.0, 0.0, 365, 0.0, 0.05, 0.025, 100.0, 1.0e-8),
    (Call, 1.0e-8, 100.0, 365, 1.0e-8, 0.05, 0.025, 0.0, 1.0e-10),
    (Call, 0.0, 100.0, 365, 0.0, 0.05, 0.025, 0.0, 1.0e-14),
    (Call, 100.0, 100.0, 365, 0.25, 0.0, 0.025, 8.871505915120776, 1.0e-8),
    (Call, 100.0, 100.0, 365, 0.25, 0.05, 0.0, 12.3359989303687243, 1.0e-8),
    (Call, 1.0e10, 100.0, 365, 0.25, 0.01, 0.05, 1.0e10 - 100.0, -1.0),
    (Call, 100.0, 1.0e10, 365, 0.25, 0.01, 0.05, 0.0, 1.0e-14),
    (Call, 100.0, 100.0, 365, 100.0, 0.01, 0.05, 99.9874942266127, 1.0e-8),
    (Call, 100.0, 100.0, 365, 0.25, 0.10, 10.0, 0.1159627202107989, 1.0e-8),
    (
      Call,
      100.0,
      100.0,
      170 * 365,
      0.25,
      0.01,
      0.002,
      80.37468392429741,
      1.0e-8,
    ),
  ]
  let pde_values = [
    581.46895, 113.78442, 581.44547, 1408.579, 49.19448, 1060.27367, 834.83366, 176.48305,
    120.38008, 307.11264, 602.7006, 233.80171, 204.74596, 0.30987, 0.0, 0.0, 5.36215,
    0.01711, 0.0, 84.51193, 0.67131, 0.06414, 152.67188, 54.75257, 90.31861, 168.50289,
    18.38926, 0.0, 282.4995, 0.0, 0.08428, 12.30929, 42.26359, 139.87748, 0.28724,
    0.00421, 0.0, 0.00206, 0.0, 658.60427, 140.51139, 23.17387, 0.35612, 0.0, 909.14828,
    0.0, 0.11549, 5.46749, 144.25428, 2576.6754, 562.16484, 0.0, 122.725, 383.48463,
    278.7447, 3.52566, 82.34348, 81.06139, 0.0, 10.42824, 4.95917, 25.28602, 31.38869,
    3.53697, 0.0, 0.012, 0.0, 0.4263, 162.16184, 0.4618, 97.714, 283.03442, 0.38176,
    70.25367, 134.94142, 2.19293, 226.4746, 76.74309, 46.03123, 15.76214, 0.01666,
    1806.26208, 0.0, 103.93726, 6.82956, 337.81301, 0.64236, 677.63248, 25.01763,
    443.79052, 1793.78327, 118.6293, 185.79849, 11.59313, 679.01736, 17.99005, 403.57554,
    1.67418, 0.0, 0.03795, 3326.09089, 71.1996, 0.0, 485.10353, 0.0, 1681.25166,
    0.0, 43.15432, 0.75825, 0.05895, 34.71493, 0.00015, 5.58671, 115.98793, 37.7713,
    399.24494, 0.00766, 445.42207, 152.65397, 0.0, 47.05874, 0.96921, 14.21875, 257.84754,
    109.62533, 2553.99295, 138.46663, 192.33614, 81.41877, 18.21403, 113.926, 27.28409,
    174.77093, 42.70527, 0.90326, 0.0, 967.9901, 616.0143, 253.56442, 0.00397, 2493.82098,
    9.29406, 11.00023, 0.0, 0.0, 234.12481, 0.0, 72.46356, 0.0, 9.00932, 48.67934,
    29.42756, 13.4271, 0.0, 0.0, 0.0, 0.0, 20.71417, 48.57474, 2.26452, 0.0, 109.0243,
    0.0, 21.26801, 1.21164, 0.0, 86.25232, 36.00437, 4.53844, 7.40503, 313.53602,
    379.76105, 165.84347, 77.19665, 9.02466, 0.10634, 214.84982, 6.13387, 133.44645,
    303.25953, 0.0, 134.26724, 246.89804, 0.0, 123.32975, 32.83429, 9.56819, 7.42582,
    0.0, 73.82832, 196.84831, 0.00001, 72.70391, 2173.8649, 123.00513, 153.83539,
    21.63003, 209.84752, 30.12425, 0.0, 197.6502, 0.0, 164.02863, 7.65143, 56.57631,
    2392.70018, 0.0, 0.0, 34.23457, 171.08459, 0.49387, 31.13395, 237.68801, 0.01262,
    0.0, 0.0, 0.0, 0.0, 41.56635, 0.0, 8.41535, 55.01775, 310.50094, 0.0, 14.85456,
    174.34018, 7.19772, 0.00001, 0.0, 91.70874, 0.00001, 17.51724, 0.00587, 0.0,
    532.24902, 2.05553, 36.80843, 0.0, 33.39288, 0.00006, 0.04439, 1.3434, 0.0, 0.41816,
    926.37642, 0.0, 247.61559, 151.98965, 0.35243, 4.33198, 23294.47744, 0.00791,
    12.51996, 53.47727, 167.95572, 0.0062, 6.8482, 0.0, 347.83408, 852.85742, 558.21422,
    0.0, 53.89293, 78.61011, 187.3978, 9.18927, 0.00553, 113.48101, 1467.30556, 74.82251,
    94.84476, 0.0, 101.3649, 59.27007, 0.0, 773.81251, 0.0, 542.7889, 0.0, 68.96209,
    96.0435, 0.00004, 0.10738, 0.00187, 324.97758, 245.68455, 30.52818, 129.84472,
    0.0, 46.86288, 368.41675, 139.29763, 4.4393, 16.29594, 25.7554, 64.02621, 89.41363,
    0.62751, 219.65237, 0.26039, 0.0, 12.02172, 101.97733, 69.37456, 45.81122, 1263.33603,
    164.31607, 15.88788, 0.0, 48.77797, 0.13233, 147.16808, 10.31217, 7.50634, 7.48611,
    177.95409, 225.77562, 3.56947, 0.02531, 4.88869, 8.76632, 0.0, 0.0, 0.02214,
    305.08468, 44.52185, 182.17332, 538.31458, 0.0, 46.97229, 0.0, 31.94202, 410.43038,
    0.0, 70.35432, 15.58346, 74.14177, 953.67663, 11.79128, 59.83061, 0.0, 37.86557,
    1184.22731, 2411.37823, 0.0, 0.0, 0.0, 0.0, 49.3179, 236.38654, 21.36225, 218.048,
    517.57006, 0.0, 0.0, 12.52933, 256.71967, 0.00025, 1.47981, 158.19166, 0.0, 1923.70709,
    4.94441, 1199.81196, 45.92353, 85.73255, 14.91338, 88.81459, 21.42459, 3456.9466,
    31.97838, 233.26863, 49.34801, 2684.07758, 0.0, 0.0, 32.24149, 0.0, 111.79552,
    0.00506, 8.77602, 0.0, 406.54213, 0.32974, 365.53998, 1.49714, 19.65603, 37.33877,
    205.06928, 0.01805, 589.23478, 9.58273, 0.02946, 286.48706, 463.34512, 528.21392,
    0.0, 47.71294, 21.0864, 114.81771, 80.489, 21.30905, 41.95873, 19.03598, 156.09295,
    0.0, 73.6509, 0.0, 0.0, 168.17576, 0.0, 32.71243, 36.75044, 177.64583, 0.05618,
    156.38616, 1370.4754, 24.5976, 59.83173, 0.0, 354.93074, 34.96889, 0.00532, 16.95287,
    1259.72993, 241.05777, 18.9778, 0.57635, 43.98093, 25.2678, 369.39896, 0.31549,
    0.0, 31.95512, 101.60559, 11.22079, 970.16273, 0.0, 0.0, 1.55445, 0.0, 18.6067,
    0.0, 1124.20117, 52.67762, 10.38273, 0.0, 10.22588, 251.27813, 0.0, 431.82244,
    0.0, 1.31252, 0.0, 84.72154, 100.98411, 160.95557, 129.51372, 0.00026, 103.81663,
    421.64767, 0.00031, 0.0, 104.48529, 162.59225, 0.0, 1504.0869, 88.11253, 4.14052,
    0.07195, 203.78754, 0.00002, 42.5395, 0.0, 17.05087, 26.89157, 64.64923, 0.0,
    390.87453, 124.55406, 0.01018, 94.23963,
  ]
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2022, 6, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = american_market(today, 1.0, 0.0, 0.0, 0.0)
    let engine = @vanilla_american_approx.QdPlusAmericanEngine::new(
      Some(market.process),
      interpolation_points=8,
      solver_type=Halley,
      eps=1.0e-10,
    )
    let rng = @randomnumbers.InverseCumulativeRng::with_inverse_cumulative(
      @randomnumbers.MersenneTwisterUniformRng::new(seed=12345UL),
      @distributions.InverseCumulativeNormal::new(),
    )
    let rows = []
    for pde in pde_values {
      let type_ : @valuation.OptionType = if rng.next().value > 0.0 {
        Call
      } else {
        Put
      }
      let spot = 100.0 * @math.exp(1.5 * rng.next().value)
      let strike = 100.0 * @math.exp(1.5 * rng.next().value)
      let days = (1.0 + 365.0 * @math.exp(2.0 * rng.next().value)).to_int()
      let vol = 0.5 * @math.exp(rng.next().value)
      let r = 0.10 * @math.exp(rng.next().value)
      let q = 0.10 * @math.exp(rng.next().value)
      rows.push((type_, spot, strike, days, vol, r, q, pde, -1.0))
    }
    for edge in edges {
      rows.push(edge)
    }
    for (type_, s, strike, days, vol, r, q, expected, precision) in rows {
      market.spot.set_value(s)
      market.r.set_value(r)
      market.q.set_value(q)
      market.vol.set_value(vol)
      let option = american_option(type_, strike, today, today.add_days(days))
      let calculated = american_npv(option, engine)
      if precision > 0.0 {
        @testkit.assert_golden(calculated, expected, atol=precision, rtol=0.0)
      } else if expected > 0.1 {
        @testkit.assert_golden(calculated, expected, atol=0.0, rtol=0.005)
      } else {
        @testkit.assert_golden(calculated, expected, atol=5.0e-4, rtol=0.0)
      }
    }
  })
}
