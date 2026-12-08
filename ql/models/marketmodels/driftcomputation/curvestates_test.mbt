// Ported from QuantLib v1.44 test-suite/curvestates.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 StatPro Italia srl

///|
priv struct CurveStateTestData {
  rate_times : Array[Double]
  number_of_rates : Int32
  taus : Array[Double]
  forwards : Array[Double]
  coterminal_rates : Array[Double]
  pseudo : @linear_algebra.Matrix
  alive : Int32
}

///|
fn CurveStateTestData::new() -> Self raise @base.QlError {
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  let end_date = today.add_period(@time.Period::new(10, @time.Years))
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::new(
    today,
    end_date,
    @time.Period::new(6, @time.Months),
    calendar,
    @time.Following,
    @time.Following,
    @time.Backward,
    false,
  )
  let dates = schedule.dates()
  let day_counter = @daycounters.SimpleDayCounter::new()
  let rate_times = Array::make(dates.length() - 1, 0.0)
  for i in 1..<dates.length() {
    rate_times[i - 1] = day_counter.year_fraction(today, dates[i])
  }
  let number_of_rates = rate_times.length() - 1
  let accruals = Array::make(number_of_rates, 0.0)
  for i in 0..<number_of_rates {
    accruals[i] = rate_times[i + 1] - rate_times[i]
  }
  let evolution = @marketmodels.EvolutionDescription::new(
    rate_times,
    evolution_times=rate_times[0:number_of_rates],
  )
  let taus = evolution.rate_taus()
  let forwards = Array::make(number_of_rates, 0.0)
  for i in 0..<forwards.length() {
    forwards[i] = 0.04 + 0.001 * i.to_double()
  }
  let discounts = Array::make(rate_times.length(), 0.0)
  discounts[0] = 0.95
  for i in 0..<forwards.length() {
    discounts[i + 1] = discounts[i] / (1.0 + forwards[i] * accruals[i])
  }
  let coterminal_rates = Array::make(number_of_rates, 0.0)
  let coterminal_annuities = Array::make(number_of_rates, 0.0)
  let last_rate = number_of_rates - 1
  coterminal_annuities[last_rate] = accruals[last_rate] *
    discounts[number_of_rates]
  coterminal_rates[last_rate] = (
      discounts[last_rate] - discounts[number_of_rates]
    ) /
    coterminal_annuities[last_rate]
  for i = last_rate - 1; i >= 0; i = i - 1 {
    coterminal_annuities[i] = coterminal_annuities[i + 1] +
      accruals[i] * discounts[i + 1]
    coterminal_rates[i] = (discounts[i] - discounts[number_of_rates]) /
      coterminal_annuities[i]
  }
  {
    rate_times,
    number_of_rates,
    taus,
    forwards,
    coterminal_rates,
    pseudo: @linear_algebra.Matrix::new(
      number_of_rates,
      number_of_rates,
      fill=0.1,
    ),
    alive: evolution.first_alive_rate()[0],
  }
}

///|
fn assert_close_absolute(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  assert_true((actual - expected).abs() <= tolerance)
}

///|
test "curvestates.cpp::testLMMCurveState" {
  @testkit.with_saved_settings(() => {
    let vars = CurveStateTestData::new()
    let state = @curvestates.LMMCurveState::new(vars.rate_times)
    state.set_on_forward_rates(vars.forwards)
    let calculator = LMMDriftCalculator::new(
      vars.pseudo,
      Array::make(vars.number_of_rates, 0.0),
      vars.taus,
      vars.number_of_rates,
      vars.alive,
    )
    let drifts = Array::make(vars.number_of_rates, 0.0)
    calculator.compute(state, drifts)
    let expected_drifts = [
      -0.0825792, -0.0787625, -0.0748546, -0.0708555, -0.0667655, -0.0625846, -0.0583128,
      -0.0539504, -0.0494972, -0.0449536, -0.0403194, -0.0355949, -0.0307801, -0.025875,
      -0.0208799, -0.0157948, -0.0106197, -0.00535471, 0.0,
    ]
    let expected_ratios = [
      1.58379, 1.55274, 1.52154, 1.49025, 1.45888, 1.42748, 1.39607, 1.36468, 1.33335,
      1.3021, 1.27096, 1.23996, 1.20913, 1.17848, 1.14806, 1.11788, 1.08796, 1.05833,
      1.029,
    ]
    let expected_forwards = [
      0.04, 0.041, 0.042, 0.043, 0.044, 0.045, 0.046, 0.047, 0.048, 0.049, 0.05,
      0.051, 0.052, 0.053, 0.054, 0.055, 0.056, 0.057, 0.058,
    ]
    for i in 0..<vars.number_of_rates {
      assert_close_absolute(drifts[i], expected_drifts[i], 1.0e-4)
      assert_close_absolute(
        state.discount_ratio(i, vars.number_of_rates),
        expected_ratios[i],
        1.0e-4,
      )
      assert_close_absolute(state.forward_rate(i), expected_forwards[i], 1.0e-4)
    }
  })
}

///|
test "curvestates.cpp::testCoterminalSwapCurveState" {
  @testkit.with_saved_settings(() => {
    let vars = CurveStateTestData::new()
    let state = @curvestates.CoterminalSwapCurveState::new(vars.rate_times)
    state.set_on_coterminal_swap_rates(vars.coterminal_rates)
    let calculator = SMMDriftCalculator::new(
      vars.pseudo,
      Array::make(vars.number_of_rates, 0.0),
      vars.taus,
      vars.number_of_rates,
      vars.alive,
    )
    let drifts = Array::make(vars.number_of_rates, 0.0)
    calculator.compute(state, drifts)
    let expected_drifts = [
      -0.0472372, -0.0447452, -0.042233, -0.0397016, -0.0371516, -0.034584, -0.0319995,
      -0.0293991, -0.0267836, -0.0241539, -0.0215109, -0.0188555, -0.0161887, -0.0135113,
      -0.0108244, -0.00812878, -0.00542554, -0.00271562, 0.0,
    ]
    let expected_ratios = [
      1.58379, 1.55274, 1.52154, 1.49025, 1.45888, 1.42748, 1.39607, 1.36468, 1.33335,
      1.3021, 1.27096, 1.23996, 1.20913, 1.17848, 1.14806, 1.11788, 1.08796, 1.05833,
      1.029,
    ]
    let expected_forwards = [
      0.04, 0.041, 0.042, 0.043, 0.044, 0.045, 0.046, 0.047, 0.048, 0.049, 0.05,
      0.051, 0.052, 0.053, 0.054, 0.055, 0.056, 0.057, 0.058,
    ]
    let expected_annuities = [
      12.0934, 11.317, 10.5563, 9.81115, 9.08171, 8.36797, 7.66994, 6.9876, 6.32092,
      5.66988, 5.0344, 4.41442, 3.80986, 3.22061, 2.64658, 2.08764, 1.54366, 1.0145,
      0.5,
    ]
    for i in 0..<vars.number_of_rates {
      assert_close_absolute(drifts[i], expected_drifts[i], 1.0e-4)
      assert_close_absolute(
        state.discount_ratio(i, vars.number_of_rates),
        expected_ratios[i],
        1.0e-4,
      )
      assert_close_absolute(state.forward_rate(i), expected_forwards[i], 1.0e-4)
      assert_close_absolute(
        state.coterminal_swap_rate(i),
        vars.coterminal_rates[i],
        1.0e-4,
      )
      assert_close_absolute(
        state.coterminal_swap_annuity(vars.number_of_rates, i),
        expected_annuities[i],
        1.0e-4,
      )
    }
  })
}

///|
test "curvestates.cpp::testCMSwapCurveState" {
  @testkit.with_saved_settings(() => {
    let vars = CurveStateTestData::new()
    let spanning_forwards = 1
    let state = @curvestates.CMSwapCurveState::new(
      vars.rate_times,
      spanning_forwards,
    )
    state.set_on_cm_swap_rates(vars.forwards)
    let calculator = CMSMMDriftCalculator::new(
      vars.pseudo,
      Array::make(vars.number_of_rates, 0.0),
      vars.taus,
      vars.number_of_rates,
      vars.alive,
      spanning_forwards,
    )
    let drifts = Array::make(vars.number_of_rates, 0.0)
    calculator.compute(state, drifts)
    let expected_drifts = [
      -0.0825792, -0.0787625, -0.0748546, -0.0708555, -0.0667655, -0.0625846, -0.0583128,
      -0.0539504, -0.0494972, -0.0449536, -0.0403194, -0.0355949, -0.0307801, -0.025875,
      -0.0208799, -0.0157948, -0.0106197, -0.00535471, 0.0,
    ]
    let expected_ratios = [
      1.58379, 1.55274, 1.52154, 1.49025, 1.45888, 1.42748, 1.39607, 1.36468, 1.33335,
      1.3021, 1.27096, 1.23996, 1.20913, 1.17848, 1.14806, 1.11788, 1.08796, 1.05833,
      1.029,
    ]
    let expected_forwards = [
      0.04, 0.041, 0.042, 0.043, 0.044, 0.045, 0.046, 0.047, 0.048, 0.049, 0.05,
      0.051, 0.052, 0.053, 0.054, 0.055, 0.056, 0.057, 0.058,
    ]
    let expected_annuities = [
      0.776368, 0.760772, 0.745125, 0.729442, 0.713739, 0.698034, 0.68234, 0.666673,
      0.651048, 0.635479, 0.619979, 0.604563, 0.589242, 0.574031, 0.558939, 0.54398,
      0.529163, 0.5145, 0.5,
    ]
    for i in 0..<vars.number_of_rates {
      assert_close_absolute(drifts[i], expected_drifts[i], 1.0e-4)
      assert_close_absolute(
        state.discount_ratio(i, vars.number_of_rates),
        expected_ratios[i],
        1.0e-4,
      )
      assert_close_absolute(state.forward_rate(i), expected_forwards[i], 1.0e-4)
      assert_close_absolute(
        state.cm_swap_rate(i, spanning_forwards),
        expected_forwards[i],
        1.0e-4,
      )
      assert_close_absolute(
        state.cm_swap_annuity(vars.number_of_rates, i, spanning_forwards),
        expected_annuities[i],
        1.0e-4,
      )
    }
  })
}

///|
test "drift calculators accept buffers with unused tail elements" {
  let rate_times = [0.5, 1.0, 1.5]
  let taus = [0.5, 0.5]
  let displacements = [0.0, 0.0]
  let pseudo = @linear_algebra.Matrix::new(2, 2, fill=0.1)
  let forwards = [0.05, 0.06]

  let lmm_state = @curvestates.LMMCurveState::new(rate_times)
  lmm_state.set_on_forward_rates(forwards)
  let lmm = LMMDriftCalculator::new(pseudo, displacements, taus, 2, 0)
  let lmm_drifts = [0.0, 0.0, 99.0]
  lmm.compute(lmm_state, lmm_drifts)
  assert_eq(lmm_drifts[2], 99.0)
  let lmm_long_inputs = [0.0, 0.0, 99.0]
  lmm.compute_forwards([0.05, 0.06, 9.0], lmm_long_inputs)
  assert_eq(lmm_long_inputs[2], 99.0)

  let normal = LMMNormalDriftCalculator::new(pseudo, taus, 2, 0)
  let normal_drifts = [0.0, 0.0, 99.0]
  normal.compute(lmm_state, normal_drifts)
  assert_eq(normal_drifts[2], 99.0)
  let normal_long_inputs = [0.0, 0.0, 99.0]
  normal.compute_forwards([0.05, 0.06, 9.0], normal_long_inputs)
  assert_eq(normal_long_inputs[2], 99.0)

  let cms_state = @curvestates.CMSwapCurveState::new(rate_times, 1)
  cms_state.set_on_cm_swap_rates(forwards)
  let cms = CMSMMDriftCalculator::new(pseudo, displacements, taus, 2, 0, 1)
  let cms_drifts = [0.0, 0.0, 99.0]
  cms.compute(cms_state, cms_drifts)
  assert_eq(cms_drifts[2], 99.0)

  let coterminal_state = @curvestates.CoterminalSwapCurveState::new(rate_times)
  coterminal_state.set_on_coterminal_swap_rates(forwards)
  let smm = SMMDriftCalculator::new(pseudo, displacements, taus, 2, 0)
  let smm_drifts = [0.0, 0.0, 99.0]
  smm.compute(coterminal_state, smm_drifts)
  assert_eq(smm_drifts[2], 99.0)
}
