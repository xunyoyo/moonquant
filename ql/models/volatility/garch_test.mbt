// Ported from QuantLib v1.44 test-suite/garch.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Liquidnet Holdings, Inc.

///|
test "garch.cpp::testCalculation" {
  let mut date = @time.Date::new(1962, 7, 7)
  let quotes = @fixings.TimeSeries::new()
  for _ in 0..<10 {
    quotes.set(date, 0.1)
    date = date.add_days(1)
  }
  let output = calculate(quotes, 0.2, 0.3, 0.2)
  let expected = [
    0.452769, 0.513323, 0.530141, 0.5350841, 0.536558, 0.536999, 0.537132, 0.537171,
    0.537183, 0.537187,
  ]
  assert_eq(output.size(), 10)
  let output_dates = output.dates()
  for i in 0..<expected.length() {
    let actual_date = output_dates[i]
    assert_true(actual_date.serial_number() >= 22835)
    assert_true(actual_date.serial_number() <= 22844)
    assert_true((output.get(actual_date) - expected[i]).abs() <= 1.0e-6)
  }
}

///|
struct GarchTestDummyOptimizer {}

///|
pub impl @optimization.OptimizationMethod for GarchTestDummyOptimizer with fn minimize(
  _self,
  problem,
  _criteria,
) {
  problem.set_function_value(problem.value(problem.current_value()))
  @optimization.Type::None
}

///|
test "garch.cpp::testCalibration" {
  let mut date = @time.Date::new(1962, 7, 7)
  let quotes = @fixings.TimeSeries::new()
  let initial_model = Garch11::new(0.2, 0.3, 0.4)
  let mut return_value = 0.0
  let mut variance = 0.0
  let inverse = @distributions.InverseCumulativeNormal::new()
  let rng = @randomnumbers.InverseCumulativeRng::with_inverse_cumulative(
    @randomnumbers.MersenneTwisterUniformRng::new(seed=48UL),
    inverse,
  )
  let mut index = 0
  while index < 50000 {
    variance = initial_model.forecast(return_value, variance)
    return_value = rng.next().value * variance.sqrt()
    quotes.set(date, return_value)
    date = date.add_days(1)
    index += 1
  }

  let expected = [0.207592, 0.281979, 0.204647, -0.0217413]
  let expected1 = [0.265749, 0.156956, 0.230964, -0.0227179]
  let expected2 = [0.269896, 0.211373, 0.207534, -0.022798]
  let expected3 = [0.265196, 0.277364, 0.678812, -0.216313]

  let cgarch1 = Garch11::from_series(quotes)
  assert_garch_results(cgarch1, expected)

  let cgarch2 = Garch11::from_series(quotes, mode=MomentMatchingGuess)
  let dummy = GarchTestDummyOptimizer::{ }
  let dummy_ref : &@optimization.OptimizationMethod = dummy
  let short_criteria = @optimization.EndCriteria::new(3, 2, 0.0, 0.0, 0.0)
  cgarch2.calibrate_with_method(quotes, dummy_ref, short_criteria)
  assert_garch_results(cgarch2, expected1)
  cgarch2.calibrate(quotes)
  assert_garch_results(cgarch2, expected)

  let cgarch3 = Garch11::from_series(quotes, mode=GammaGuess)
  cgarch3.calibrate_with_method(quotes, dummy_ref, short_criteria)
  assert_garch_results(cgarch3, expected2)
  cgarch3.calibrate(quotes)
  assert_garch_results(cgarch3, expected)

  let cgarch4 = Garch11::from_series(quotes, mode=DoubleOptimization)
  cgarch4.calibrate(quotes)
  assert_garch_results(cgarch4, expected)

  let levenberg_marquardt = @optimization.LevenbergMarquardt::new()
  let levenberg_marquardt_ref : &@optimization.OptimizationMethod = levenberg_marquardt
  let lm_criteria = @optimization.EndCriteria::new(
    100000, 500, 1.0e-8, 1.0e-8, 1.0e-8,
  )
  cgarch4.calibrate_with_method(quotes, levenberg_marquardt_ref, lm_criteria)
  assert_garch_results(cgarch4, expected3)

  let squared = Array::map(quotes.values(), value => value * value)
  let mean_squared = squared.iter().fold(init=0.0, (sum, value) => sum + value) /
    squared.length().to_double()
  let calibrated_r2 = Garch11::calibrate_r2(BestOfTwo, squared, mean_squared)
  assert_true(calibrated_r2.problem is Some(_))
  assert_true(calibrated_r2.alpha >= 0.0)
  assert_true(calibrated_r2.beta >= 0.0)
  assert_true(calibrated_r2.omega > 0.0)

  let criteria = @optimization.EndCriteria::new(3, 2, 0.0, 0.0, 0.0)
  let optimizer = GarchTestDummyOptimizer::{ }
  let optimizer_ref : &@optimization.OptimizationMethod = optimizer
  let initial_guess = @linear_algebra.QlArray::new(3)
  initial_guess[0] = 0.4
  initial_guess[1] = 0.2
  initial_guess[2] = 0.3
  let with_method = Garch11::calibrate_r2_with_method(
    MomentMatchingGuess,
    squared,
    mean_squared,
    optimizer_ref,
    criteria,
  )
  assert_true(with_method.problem is Some(_))
  assert_true(with_method.alpha >= 0.0)
  assert_true(with_method.beta >= 0.0)
  assert_true(with_method.omega > 0.0)
  let with_guess = Garch11::calibrate_r2_with_guess(
    squared, mean_squared, optimizer_ref, criteria, initial_guess,
  )
  assert_garch_calibration_result(with_guess, 0.2, 0.3, 0.4)
  let centered_with_guess = Garch11::calibrate_r2_with_guess_centered(
    squared, optimizer_ref, criteria, initial_guess,
  )
  assert_garch_calibration_result(centered_with_guess, 0.2, 0.3, 0.4)
  let constraint = @optimization.NoConstraint::new()
  let with_constraint = Garch11::calibrate_r2_with_constraint(
    squared, mean_squared, optimizer_ref, constraint, criteria, initial_guess,
  )
  assert_garch_calibration_result(with_constraint, 0.2, 0.3, 0.4)
  let centered_with_constraint = Garch11::calibrate_r2_with_constraint_centered(
    squared, optimizer_ref, constraint, criteria, initial_guess,
  )
  assert_garch_calibration_result(centered_with_constraint, 0.2, 0.3, 0.4)

  let guess_model = Garch11::new(0.2, 0.3, 0.4)
  guess_model.calibrate_with_guess(
    quotes, optimizer_ref, criteria, initial_guess,
  )
  assert_true((guess_model.alpha() - 0.2).abs() <= 1.0e-12)
  assert_true((guess_model.beta() - 0.3).abs() <= 1.0e-12)
  assert_true((guess_model.omega() - 0.4).abs() <= 1.0e-12)
}

///|
fn assert_garch_calibration_result(
  result : Garch11CalibrationResult,
  alpha : Double,
  beta : Double,
  omega : Double,
) -> Unit raise {
  assert_true(result.problem is Some(_))
  assert_true((result.alpha - alpha).abs() <= 1.0e-12)
  assert_true((result.beta - beta).abs() <= 1.0e-12)
  assert_true((result.omega - omega).abs() <= 1.0e-12)
}

///|
fn assert_garch_results(
  model : Garch11,
  expected : Array[Double],
) -> Unit raise {
  assert_true((model.alpha() - expected[0]).abs() <= 1.0e-6)
  assert_true((model.beta() - expected[1]).abs() <= 1.0e-6)
  assert_true((model.omega() - expected[2]).abs() <= 1.0e-6)
  assert_true((model.logLikelihood() - expected[3]).abs() <= 1.0e-6)
}
