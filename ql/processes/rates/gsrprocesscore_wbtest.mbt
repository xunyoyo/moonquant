///|
test "GsrProcessCore clears all cached results and refreshes reversion flags" {
  let times = @linear_algebra.QlArray::from_iter([1.0].iter())
  let vols = @linear_algebra.QlArray::from_iter([0.125, 0.25].iter())
  let reversions = @linear_algebra.QlArray::from_iter([0.0].iter())
  let core = GsrProcessCore::new(
    times,
    vols,
    reversions,
    forward_measure_time=3.0,
  )
  let old = [
    core.expectation_x0dep_part(0.0, 1.0, 2.0),
    core.expectation_rn_part(0.0, 2.0),
    core.expectation_tf_part(0.0, 2.0),
    core.variance(0.0, 2.0),
    core.y(2.0),
    core.g(0.0, 2.0),
  ]
  let new_times = @linear_algebra.QlArray::from_iter([0.5].iter())
  let new_vols = @linear_algebra.QlArray::from_iter([0.25, 0.5].iter())
  let new_reversions = @linear_algebra.QlArray::from_iter([0.08, -0.02].iter())
  core.set_times(new_times)
  core.set_vols(new_vols)
  core.set_reversions(new_reversions)
  assert_eq(core.expectation_x0dep_part(0.0, 2.0, 2.0), 2.0 * old[0])
  assert_eq(core.expectation_rn_part(0.0, 2.0), old[1])
  assert_eq(core.expectation_tf_part(0.0, 2.0), old[2])
  assert_eq(core.variance(0.0, 2.0), old[3])
  assert_eq(core.y(2.0), old[4])
  assert_eq(core.g(0.0, 2.0), old[5])

  core.flushCache()
  let fresh = GsrProcessCore::new(
    new_times,
    new_vols,
    new_reversions,
    forward_measure_time=3.0,
  )
  assert_eq(
    core.expectation_x0dep_part(0.0, 1.0, 2.0),
    fresh.expectation_x0dep_part(0.0, 1.0, 2.0),
  )
  assert_eq(
    core.expectation_rn_part(0.0, 2.0),
    fresh.expectation_rn_part(0.0, 2.0),
  )
  assert_eq(
    core.expectation_tf_part(0.0, 2.0),
    fresh.expectation_tf_part(0.0, 2.0),
  )
  assert_eq(core.variance(0.0, 2.0), fresh.variance(0.0, 2.0))
  assert_eq(core.y(2.0), fresh.y(2.0))
  assert_eq(core.g(0.0, 2.0), fresh.g(0.0, 2.0))
}
