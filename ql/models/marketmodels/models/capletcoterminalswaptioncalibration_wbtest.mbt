// Ported from QuantLib v1.44 test-suite/marketmodel_smmcapletcalibration.cpp.
// Ported from QuantLib v1.44 test-suite/marketmodel_smmcapletalphacalibration.cpp.
// Ported from QuantLib v1.44 test-suite/marketmodel_smmcaplethomocalibration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Mark Joshi

///|
struct CapletCalibrationFixture {
  evolution : @marketmodels.EvolutionDescription
  correlation : &@marketmodels.PiecewiseConstantCorrelation
  variances : Array[&PiecewiseConstantVariance]
  caplets : Array[Double]
  curve : &@marketmodels.CurveState
  rate_times : Array[Double]
  number_of_factors : Int32
  alpha : Double
  displacement : Double
}

///|
fn original_calibration_fixture() -> CapletCalibrationFixture raise @base.QlError {
  let today = @time.Date::new(2015, 9, 16)
  let end_date = today.add_period(@time.Period::new(66, @time.Months))
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let dates = @schedules.Schedule::new(
    today,
    end_date,
    @time.Period::new(6, @time.Months),
    calendar,
    @time.BusinessDayConvention::Following,
    @time.BusinessDayConvention::Following,
    @time.DateGeneration::Backward,
    false,
  )
  let day_counter = @daycounters.SimpleDayCounter::new()
  let rate_times = Array::make(dates.size() - 1, 0.0)
  for i in 1..<dates.size() {
    rate_times[i - 1] = day_counter.year_fraction(today, dates.date(i))
  }
  let accruals = Array::make(rate_times.length() - 1, 0.0)
  for i in 1..<rate_times.length() {
    accruals[i - 1] = rate_times[i] - rate_times[i - 1]
  }
  let forwards = Array::makei(accruals.length(), i => {
    0.03 + 0.0025 * i.to_double()
  })
  let evolution = @marketmodels.EvolutionDescription::new(rate_times)
  let curve_state = @curvestates.LMMCurveState::new(rate_times)
  curve_state.set_on_forward_rates(forwards)
  let curve : &@marketmodels.CurveState = curve_state
  let forward_correlation = @correlations.ExponentialForwardCorrelation::new(
    rate_times,
    long_term_corr=0.5,
    beta=0.2,
  )
  let correlation : &@marketmodels.PiecewiseConstantCorrelation = @correlations.CotSwapFromFwdCorrelation::new(
    forward_correlation, curve, 0.0,
  )
  let number_of_rates = forwards.length()
  let variances : Array[&PiecewiseConstantVariance] = Array::makei(
    number_of_rates,
    i => PiecewiseConstantAbcdVariance::new(0.0, 0.17, 1.0, 0.1, i, rate_times),
  )
  let caplets = [
    0.1640, 0.1740, 0.1840, 0.1940, 0.1840, 0.1740, 0.1640, 0.1540, 0.1440, 0.1340376439125532,
  ]
  {
    evolution,
    correlation,
    variances,
    caplets,
    curve,
    rate_times,
    number_of_factors: 3,
    alpha: -0.05,
    displacement: 0.0,
  }
}

///|
fn assert_original_swaption_fit(
  roots : Array[@linear_algebra.Matrix],
  variances : Array[&PiecewiseConstantVariance],
  rate_times : Array[Double],
) -> Unit raise {
  let number_of_rates = variances.length()
  let covariance = @linear_algebra.Matrix::new(number_of_rates, number_of_rates)
  for i, root in roots {
    covariance.add_assign(root.mul_checked(@linear_algebra.transpose(root)))
    let expected = variances[i].total_volatility(i)
    let actual = (covariance[(i, i)] / rate_times[i]).sqrt()
    @testkit.assert_golden(actual, expected, atol=1.0e-14, rtol=0.0)
  }
}

///|
fn assert_caplet_fit(
  covariance : @linear_algebra.Matrix,
  caplets : Array[Double],
  rate_times : Array[Double],
  tolerance : Double,
) -> Unit raise {
  for i in 0..<caplets.length() {
    let actual = (covariance[(i, i)] / rate_times[i]).sqrt()
    @testkit.assert_golden(actual, caplets[i], atol=tolerance, rtol=0.0)
  }
}

///|
test "marketmodel_smmcapletcalibration.cpp::testFunction" {
  @testkit.with_saved_settings(() => {
    let fixture = original_calibration_fixture()
    let calibrator = CTSMMCapletOriginalCalibration::new(
      fixture.evolution,
      fixture.correlation,
      fixture.variances,
      fixture.caplets,
      fixture.curve,
      fixture.displacement,
      Array::make(fixture.variances.length(), fixture.alpha),
      true,
      false,
    )
    assert_true(
      CTSMMCapletCalibration::calibrate(
        calibrator,
        3U,
        2U,
        1.0e-5,
        inner_max_iterations=50U,
        inner_tolerance=1.0e-9,
      ),
    )
    let roots = CTSMMCapletCalibration::swap_pseudo_roots(calibrator)
    assert_original_swaption_fit(roots, fixture.variances, fixture.rate_times)
    let swap_model : &@marketmodels.MarketModel = PseudoRootFacade::new(
      roots,
      fixture.rate_times,
      fixture.curve.coterminal_swap_rates(),
      Array::make(fixture.variances.length(), fixture.displacement),
    )
    let forward_model : &@marketmodels.MarketModel = CotSwapToFwdAdapter::new(
      swap_model,
    )
    assert_caplet_fit(
      forward_model.total_covariance(fixture.evolution.number_of_steps() - 1),
      fixture.caplets,
      fixture.rate_times,
      1.0e-4,
    )
  })
}

///|
test "marketmodel_smmcapletalphacalibration.cpp::testFunction" {
  @testkit.with_saved_settings(() => {
    let fixture = original_calibration_fixture()
    let calibrator = CTSMMCapletAlphaFormCalibration::new(
      fixture.evolution,
      fixture.correlation,
      fixture.variances,
      fixture.caplets,
      fixture.curve,
      fixture.displacement,
      Array::make(fixture.variances.length(), 0.0),
      Array::make(fixture.variances.length(), 1.0),
      Array::make(fixture.variances.length(), -1.0),
      false,
    )
    assert_true(
      CTSMMCapletCalibration::calibrate(
        calibrator,
        3U,
        10U,
        1.0e-4,
        inner_max_iterations=100U,
        inner_tolerance=1.0e-8,
      ),
    )
    let roots = CTSMMCapletCalibration::swap_pseudo_roots(calibrator)
    assert_original_swaption_fit(roots, fixture.variances, fixture.rate_times)
    let swap_model : &@marketmodels.MarketModel = PseudoRootFacade::new(
      roots,
      fixture.rate_times,
      fixture.curve.coterminal_swap_rates(),
      Array::make(fixture.variances.length(), fixture.displacement),
    )
    let forward_model : &@marketmodels.MarketModel = CotSwapToFwdAdapter::new(
      swap_model,
    )
    assert_caplet_fit(
      forward_model.total_covariance(fixture.evolution.number_of_steps() - 1),
      fixture.caplets,
      fixture.rate_times,
      1.0e-4,
    )
  })
}

///|
test "marketmodel_smmcaplethomocalibration.cpp::testFunction" {
  @testkit.with_saved_settings(() => {
    let fixture = original_calibration_fixture()
    let calibrator = CTSMMCapletMaxHomogeneityCalibration::new(
      fixture.evolution,
      fixture.correlation,
      fixture.variances,
      fixture.caplets,
      fixture.curve,
      fixture.displacement,
      caplet0_swaption1_priority=1.0,
    )
    assert_true(
      CTSMMCapletCalibration::calibrate(
        calibrator,
        3U,
        10U,
        1.0e-4,
        inner_max_iterations=100U,
        inner_tolerance=1.0e-8,
      ),
    )
    let roots = CTSMMCapletCalibration::swap_pseudo_roots(calibrator)
    assert_original_swaption_fit(roots, fixture.variances, fixture.rate_times)
    let swap_model : &@marketmodels.MarketModel = PseudoRootFacade::new(
      roots,
      fixture.rate_times,
      fixture.curve.coterminal_swap_rates(),
      Array::make(fixture.variances.length(), fixture.displacement),
    )
    let forward_model : &@marketmodels.MarketModel = CotSwapToFwdAdapter::new(
      swap_model,
    )
    assert_caplet_fit(
      forward_model.total_covariance(fixture.evolution.number_of_steps() - 1),
      fixture.caplets,
      fixture.rate_times,
      1.0e-4,
    )
    let period_model : &@marketmodels.MarketModel = FwdPeriodAdapter::new(
      forward_model,
      2,
      0,
      [],
    )
    ignore(period_model)
  })
}

///|
test "marketmodel_smmcaplethomocalibration.cpp::testPeriodFunction" {
  @testkit.with_saved_settings(() => {
    let fixture = original_calibration_fixture()
    let period = 2
    let offset = fixture.variances.length() % period
    let number_of_big_rates = fixture.variances.length() / period
    let big_rate_times = Array::make(number_of_big_rates + 1, 0.0)
    for i in 0..<=number_of_big_rates {
      big_rate_times[i] = fixture.rate_times[i * period + offset]
    }
    let big_variances = Array::makei(number_of_big_rates, i => {
      PiecewiseConstantAbcdVariance::new(0.0, 0.17, 1.0, 0.1, i, big_rate_times)
    })
    let variance_interpolator = VolatilityInterpolationSpecifierabcd::new(
      period,
      offset,
      big_variances,
      fixture.rate_times,
    )
    let roots = []
    let scales = []
    let iterations = @ref.Ref::new(0)
    let deformation = @ref.Ref::new(0.0)
    let swap_error = @ref.Ref::new(0.0)
    let improvement = @ref.Ref::new(0.0)
    let model_swaption_volatilities = @linear_algebra.Matrix::new(
      fixture.variances.length(),
      fixture.variances.length(),
    )
    ignore(
      capletSwaptionPeriodicCalibration(
        fixture.evolution,
        fixture.correlation,
        variance_interpolator,
        fixture.caplets,
        fixture.curve,
        fixture.displacement,
        1.0,
        fixture.number_of_factors,
        period,
        100,
        1.0e-8,
        10,
        1.0e-5,
        30,
        1.0e-5,
        deformation,
        swap_error,
        roots,
        scales,
        iterations,
        improvement,
        model_swaption_volatilities,
      ),
    )
    let swap_model : &@marketmodels.MarketModel = PseudoRootFacade::new(
      roots,
      fixture.rate_times,
      fixture.curve.coterminal_swap_rates(),
      Array::make(fixture.variances.length(), fixture.displacement),
    )
    let forward_model : &@marketmodels.MarketModel = CotSwapToFwdAdapter::new(
      swap_model,
    )
    assert_caplet_fit(
      forward_model.total_covariance(fixture.evolution.number_of_steps() - 1),
      fixture.caplets,
      fixture.rate_times,
      1.0e-4,
    )
    let adapted_forward_model : &@marketmodels.MarketModel = FwdPeriodAdapter::new(
      forward_model,
      period,
      offset,
      Array::make(number_of_big_rates, fixture.displacement),
    )
    let adapted_swap_model : &@marketmodels.MarketModel = FwdToCotSwapAdapter::new(
      adapted_forward_model,
    )
    let covariance = adapted_swap_model.total_covariance(
      adapted_swap_model.number_of_steps() - 1,
    )
    for i in 0..<number_of_big_rates {
      @testkit.assert_golden(
        (covariance[(i, i)] / adapted_swap_model.evolution().rate_times()[i]).sqrt(),
        PiecewiseConstantVariance::total_volatility(big_variances[i], i),
        atol=2.0e-5,
        rtol=0.0,
      )
    }
  })
}

///|
test "marketmodel_smmcaplethomocalibration.cpp::testSphereCylinder" {
  let optimizer = @optimization.SphereCylinderOptimizer::new(
    1.0,
    0.5,
    1.5,
    1.0 / 3.0.sqrt(),
    1.0 / 3.0.sqrt(),
    1.0 / 3.0.sqrt(),
  )
  let y1 = @ref.Ref::new(0.0)
  let y2 = @ref.Ref::new(0.0)
  let y3 = @ref.Ref::new(0.0)
  optimizer.find_closest(100, 1.0e-8, y1, y2, y3)
  @testkit.assert_golden(y1.val, 1.0, atol=1.0e-12, rtol=0.0)
  @testkit.assert_golden(y2.val, 0.0, atol=1.0e-12, rtol=0.0)
  @testkit.assert_golden(y3.val, 0.0, atol=1.0e-12, rtol=0.0)
  assert_true(optimizer.find_by_projection(y1, y2, y3))
  @testkit.assert_golden(y1.val, 1.0, atol=1.0e-12, rtol=0.0)
  @testkit.assert_golden(y2.val, 0.0, atol=1.0e-12, rtol=0.0)
  @testkit.assert_golden(y3.val, 0.0, atol=1.0e-12, rtol=0.0)
  let second = @optimization.SphereCylinderOptimizer::new(
    5.0,
    1.0,
    1.0,
    1.0,
    2.0,
    20.0.sqrt(),
  )
  second.find_closest(100, 1.0e-8, y1, y2, y3)
  @testkit.assert_golden(y1.val, 1.03306, atol=1.0e-4, rtol=0.0)
  @testkit.assert_golden(y2.val, 0.999453, atol=1.0e-4, rtol=0.0)
  @testkit.assert_golden(y3.val, 4.78893, atol=1.0e-4, rtol=0.0)
  assert_true(second.find_by_projection(y1, y2, y3))
  @testkit.assert_golden(y1.val, 1.0, atol=1.0e-4, rtol=0.0)
  @testkit.assert_golden(y2.val, 1.0, atol=1.0e-4, rtol=0.0)
  @testkit.assert_golden(y3.val, 23.0.sqrt(), atol=1.0e-4, rtol=0.0)
}
