///|
fn read_piecewise_correlation(
  correlation : &@marketmodels.PiecewiseConstantCorrelation,
) -> (Array[Double], Array[Double], Int32, Int32, Double) raise @base.QlError {
  let times = @marketmodels.PiecewiseConstantCorrelation::times(correlation)
  let rate_times = @marketmodels.PiecewiseConstantCorrelation::rate_times(
    correlation,
  )
  let number_of_rates = @marketmodels.PiecewiseConstantCorrelation::number_of_rates(
    correlation,
  )
  let correlations = @marketmodels.PiecewiseConstantCorrelation::correlations(
    correlation,
  )
  let first_correlation = @marketmodels.PiecewiseConstantCorrelation::correlation(
    correlation, 0,
  )
  (
    times,
    rate_times,
    number_of_rates,
    correlations.length(),
    first_correlation.at((0, 0)),
  )
}

///|
test "exponential_forward_correlation::public_base_trait_access" {
  let correlation = ExponentialForwardCorrelation::new([1.0, 2.0, 3.0])
  let (times, rate_times, number_of_rates, count, first_diagonal) = read_piecewise_correlation(
    correlation,
  )
  assert_eq(times, [1.0, 2.0])
  assert_eq(rate_times, [1.0, 2.0, 3.0])
  assert_eq(number_of_rates, 2)
  assert_eq(count, 2)
  assert_eq(first_diagonal, 1.0)
}
