///|
test "PiecewiseConstantAbcdVariance integrates up to its reset index" {
  let times = [0.5, 1.5, 2.0, 3.0]
  let abcd = PiecewiseConstantAbcdVariance::new(0.25, 0.0, 0.5, 0.0, 1, times)
  let piecewise : &PiecewiseConstantVariance = abcd
  let first_variance = 0.0625 * (@core_math.exp(-1.0) - @core_math.exp(-1.5))
  let second_variance = 0.0625 * (1.0 - @core_math.exp(-1.0))
  assert_eq(abcd.getABCD(), (0.25, 0.0, 0.5, 0.0))
  assert_true((piecewise.variance(0) - first_variance).abs() < 1.0e-14)
  assert_true((piecewise.variance(1) - second_variance).abs() < 1.0e-14)
  assert_true(
    (piecewise.volatility(0) - (first_variance / 0.5).sqrt()).abs() < 1.0e-14,
  )
  assert_true(
    (piecewise.volatility(1) - second_variance.sqrt()).abs() < 1.0e-14,
  )
  assert_eq(piecewise.variance(2), 0.0)
  assert_eq(piecewise.volatility(2), 0.0)
  times[0] = 0.25
  let snapshot = piecewise.rate_times()
  snapshot[0] = 0.25
  assert_eq(abcd.rate_times(), [0.5, 1.5, 2.0, 3.0])
}
