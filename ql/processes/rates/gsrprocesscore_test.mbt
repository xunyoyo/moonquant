///|
test "GsrProcessCore piecewise moments and bond loading" {
  let core = @rates.GsrProcessCore::new(
    @linear_algebra.QlArray::from_iter([0.5, 1.0, 1.75].iter()),
    @linear_algebra.QlArray::from_iter([0.02, 0.03, 0.01, 0.04].iter()),
    @linear_algebra.QlArray::from_iter([0.08, 0.0, -0.02, 0.0].iter()),
    forward_measure_time=3.0,
  )
  assert_eq(core.sigma(0.499), 0.02)
  assert_eq(core.sigma(0.5), 0.03)
  assert_eq(core.reversion(0.5), 0.0)
  assert_eq(core.reversion(1.0), -0.02)
  assert_eq(core.sigma(2.5), 0.04)

  // Reference drift integrals use Simpson's rule on each parameter interval.
  let cases = [
    (
      0.25,
      2.25,
      [
        0.29850374375780464, 0.0017729373528139322, -0.0024763851156602776, 0.0018408526256737468,
        0.001937903648794882, 2.2245655740097985,
      ],
    ),
    (
      0.5,
      0.5,
      [
        0.3, 0.00020860456701670525, -0.001023545052700019, 0.00045, 0.0006422091340334106,
        0.5,
      ],
    ),
    (
      0.75,
      1.0,
      [
        0.3045339193847157, 0.0006556008427721252, -0.0006146779315315733, 0.00030798860502333344,
        0.0007379036487948819, 1.005653230785949,
      ],
    ),
  ]
  for (w, dt, expected) in cases {
    let t = w + dt
    let actual = [
      core.expectation_x0dep_part(w, 0.3, dt),
      core.expectation_rn_part(w, dt),
      core.expectation_tf_part(w, dt),
      core.variance(w, dt),
      core.y(t),
      core.g(w, t),
    ]
    for i, value in actual {
      @testkit.assert_golden(value, expected[i], atol=1.0e-14, rtol=1.0e-12)
    }
  }
  assert_eq(core.expectation_x0dep_part(0.25, 0.0, 2.25), 0.0)
  assert_eq(core.expectation_x0dep_part(0.5, 0.3, 0.0), 0.3)
  assert_eq(core.expectation_rn_part(0.5, 0.0), 0.0)
  assert_eq(core.expectation_tf_part(0.5, 0.0), 0.0)
  assert_eq(core.variance(0.5, 0.0), 0.0)
  assert_eq(core.y(0.0), 0.0)
  assert_eq(core.g(0.5, 0.5), 0.0)
}

///|
test "GsrProcessCore constructor copies and validates parameter arrays" {
  let constant = @rates.GsrProcessCore::new(
    @linear_algebra.QlArray::new(0),
    @linear_algebra.QlArray::from_iter([0.125].iter()),
    @linear_algebra.QlArray::from_iter([0.0001].iter()),
  )
  assert_true(constant.g(0.0, 1.0) < 1.0)

  let times = @linear_algebra.QlArray::from_iter([0.5, 1.0].iter())
  let vols = @linear_algebra.QlArray::from_iter([0.125, 0.25, 0.5].iter())
  let reversions = @linear_algebra.QlArray::from_iter([0.00005].iter())
  let core = @rates.GsrProcessCore::new(times, vols, reversions)
  assert_eq(core.reversion(2.0), 0.00005)
  assert_eq(core.g(1.0, 61.0), 59.0)
  assert_true(core.expectation_x0dep_part(1.0, 1.0, 1.0) < 1.0)

  times[0] = 1.0
  vols[0] = 1.0
  reversions[0] = 0.01
  assert_eq(core.sigma(0.0), 0.125)
  assert_eq(core.sigma(0.5), 0.25)
  assert_eq(core.reversion(2.0), 0.00005)

  let short_vols = @linear_algebra.QlArray::from_iter([0.125, 0.25].iter())
  let wrong_vol_count = Ok(
    @rates.GsrProcessCore::new(times, short_vols, reversions),
  ) catch {
    error => Err(error)
  }
  assert_true(
    wrong_vol_count is Err(@base.Requirement(message)) &&
    message.has_prefix("number of volatilities"),
  )

  let extra_reversion = @linear_algebra.QlArray::from_iter([0.01, 0.02].iter())
  let wrong_reversion_count = Ok(
    @rates.GsrProcessCore::new(times, vols, extra_reversion),
  ) catch {
    error => Err(error)
  }
  assert_true(
    wrong_reversion_count is Err(@base.Requirement(message)) &&
    message.has_prefix("number of reversions"),
  )

  let repeated_time = Ok(@rates.GsrProcessCore::new(times, vols, reversions)) catch {
    error => Err(error)
  }
  assert_true(
    repeated_time is Err(@base.Requirement(message)) &&
    message.has_prefix("times must be increasing"),
  )
}
