///|
test "ABCD interpolation keeps QuantLib reset indices on an offset grid" {
  let small_times = [0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5]
  let big_times = [1.0, 2.0, 3.0]
  let originals = [
    @models.PiecewiseConstantAbcdVariance::new(
      0.125, 0.25, 0.5, 0.0625, 0, big_times,
    ),
    @models.PiecewiseConstantAbcdVariance::new(
      0.25, 0.125, 1.0, 0.125, 1, big_times,
    ),
  ]
  let model = @models.VolatilityInterpolationSpecifierabcd::new(
    2, 1, originals, small_times,
  )
  let spec : &@models.VolatilityInterpolationSpecifier = model
  assert_eq(spec.get_period(), 2)
  assert_eq(spec.get_offset(), 1)
  assert_eq(spec.get_no_big_rates(), 2)
  assert_eq(spec.get_no_small_rates(), 6)
  let initial = spec.interpolated_variances()
  assert_eq(initial.length(), 6)
  let original_last_vol = spec.original_variances()[1].total_volatility(1)
  assert_true(
    (initial[5].total_volatility(5) - original_last_vol).abs() < 1.0e-14,
  )

  let scales = [2.0, 0.5]
  spec.set_scaling_factors(scales)
  scales[0] = 9.0
  spec.set_last_caplet_vol(0.375)
  let interpolated = spec.interpolated_variances()
  let expected = [
    (0.25, 0.5, 0.5, 0.125, 0),
    (0.1875, 0.28125, 0.75, 0.09375, 0),
    (0.1875, 0.28125, 0.75, 0.09375, 1),
    (0.125, 0.0625, 1.0, 0.0625, 3),
    (0.125, 0.0625, 1.0, 0.0625, 4),
  ]
  for i, coefficients in expected {
    let (a, b, c, d, reset_index) = coefficients
    let variance = @models.PiecewiseConstantAbcdVariance::new(
      a, b, c, d, reset_index, small_times,
    )
    assert_eq(interpolated[i].variances(), variance.variances())
  }
  assert_true((interpolated[5].total_volatility(5) - 0.375).abs() < 1.0e-14)

  let original_snapshot = spec.original_variances()
  original_snapshot[1] = original_snapshot[0]
  interpolated[5] = interpolated[0]
  originals[1] = originals[0]
  small_times[0] = 0.25
  assert_eq(spec.original_variances()[1].total_volatility(1), original_last_vol)
  assert_true(
    (spec.interpolated_variances()[5].total_volatility(5) - 0.375).abs() <
    1.0e-14,
  )
  model.set_last_caplet_vol_checked(0.0)
  assert_eq(spec.interpolated_variances()[0].rate_times()[0], 0.5)
  assert_eq(spec.interpolated_variances()[5].total_volatility(5), 0.0)
  assert_true(
    (initial[5].total_volatility(5) - original_last_vol).abs() < 1.0e-14,
  )
}

///|
test "ABCD interpolation rejects invalid input and preserves state on retry" {
  let times = [0.5, 1.0, 1.5]
  let original = @models.PiecewiseConstantAbcdVariance::new(
    0.0,
    0.0,
    1.0,
    0.25,
    0,
    [0.5, 1.5],
  )
  for (period, offset) in [(0, 0), (1, 0), (2, -1)] {
    let result = Ok(
      @models.VolatilityInterpolationSpecifierabcd::new(
        period,
        offset,
        [original],
        times,
      ),
    ) catch {
      error => Err(error)
    }
    guard result is Err(@base.Requirement(message)) else {
      fail("expected an invalid grid size")
    }
    assert_eq(message, "size mismatch in VolatilityInterpolationSpecifierabcd")
  }
  let mismatched = Ok(
    @models.VolatilityInterpolationSpecifierabcd::new(2, 0, [original], [
      0.5, 1.0, 2.0,
    ]),
  ) catch {
    error => Err(error)
  }
  guard mismatched is Err(@base.Requirement(message)) else {
    fail("expected mismatched rate times")
  }
  assert_eq(
    message, "rate times in variances passed in don't match small times in VolatilityInterpolationSpecifierabcd",
  )

  let model = @models.VolatilityInterpolationSpecifierabcd::new(
    2,
    0,
    [original],
    times,
    last_caplet_vol=0.375,
  )
  let wrong_size = Ok(model.set_scaling_factors_checked([])) catch {
    error => Err(error)
  }
  guard wrong_size is Err(@base.Requirement(message)) else {
    fail("expected an invalid scale count")
  }
  assert_eq(
    message, "inappropriate number of scales passed in to VolatilityInterpolationSpecifierabcd::setScalingFactors ",
  )
  let invalid_scale = Ok(model.set_scaling_factors_checked([-1.0])) catch {
    error => Err(error)
  }
  assert_true(invalid_scale is Err(@base.Requirement(_)))
  model.set_last_caplet_vol_checked(0.5)
  assert_eq(model.interpolated_variances()[0].total_volatility(0), 0.25)

  let invalid_vol = Ok(model.set_last_caplet_vol_checked(-1.0)) catch {
    error => Err(error)
  }
  assert_true(invalid_vol is Err(@base.Requirement(_)))
  model.set_scaling_factors_checked([2.0])
  let interpolated = model.interpolated_variances()
  assert_eq(interpolated[0].total_volatility(0), 0.5)
  assert_true((interpolated[1].total_volatility(1) - 0.5).abs() < 1.0e-14)
}
