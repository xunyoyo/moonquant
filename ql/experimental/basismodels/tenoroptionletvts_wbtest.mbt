///|
test "tenor optionlet smile includes covariance of the base FRA rates" {
  let rho_inf = @interpolations.LinearInterpolation::new([0.0, 2.0], [0.0, 0.5])
  let beta = @interpolations.LinearInterpolation::new([0.0, 2.0], [1.0, 3.0])
  let correlation = TwoParameterCorrelation::new(rho_inf, beta)
  let expected_correlation = 0.25 + 0.75 * @math.exp(-1.0)
  assert_true(
    (correlation.call(1.0, 1.5) - expected_correlation).abs() < 1.0e-15,
  )

  let day_counter = @time.DayCounter::new()
  let first : &@volatility.SmileSection = @volatility.FlatSmileSection::with_exercise_time(
    1.0,
    0.01,
    day_counter,
    volatility_type=@volatility.Normal,
  )
  let second : &@volatility.SmileSection = @volatility.FlatSmileSection::with_exercise_time(
    1.5,
    0.02,
    day_counter,
    volatility_type=@volatility.Normal,
  )
  let smile : TenorOptionletSmileSection = {
    smile_base_: @volatility.SmileSectionBase::with_exercise_time(
      1.0,
      volatility_type=@volatility.Normal,
    ),
    correlation_: correlation,
    base_smiles_: [first, second],
    base_start_times_: [1.0, 1.5],
    base_fra_rates_: [0.02, 0.04],
    target_fra_rate_: 0.03,
    weights_: [0.4, 0.6],
  }
  let expected = (0.00016 + 0.000096 * expected_correlation).sqrt()
  let volatility = @volatility.SmileSection::volatility(smile, 0.035)
  assert_true((volatility - expected).abs() < 1.0e-15)
}
