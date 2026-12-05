///|
test "convex monotone snapshots helper maps when constructed" {
  let first = @interpolations.ConvexMonotoneInterpolation::new(
    [0.0, 1.0],
    [0.0, 0.02],
    0.3,
    0.7,
    true,
  )
  let helpers = first.get_existing_helpers()
  let replacement = @interpolations.ConvexMonotoneInterpolation::new(
    [0.0, 1.0],
    [0.0, 0.04],
    0.3,
    0.7,
    true,
  ).get_existing_helpers()
  let extended = @interpolations.ConvexMonotoneInterpolation::new(
    [0.0, 1.0, 2.0],
    [0.0, 0.02, 0.06],
    0.3,
    0.7,
    true,
    pre_existing_helpers=helpers,
  )

  helpers.set(1.0, replacement.get(1.0).unwrap())
  extended.update()

  assert_true(@math.close(extended.value(0.5), 0.02))
}

///|
test "convex monotone local interpolation accepts factory interpolation" {
  let factory = @interpolations.ConvexMonotone::new()
  let previous = factory.interpolate([0.0, 1.0], [0.0, 0.02])
  let extended = factory.local_interpolate(
    [0.0, 1.0, 2.0],
    [0.0, 0.02, 0.06],
    1,
    previous,
    3,
  )

  assert_true(@math.close(extended.call(0.5), 0.02))
  let concrete = @interpolations.ConvexMonotoneInterpolation::from_interpolation(
    extended,
  )
  assert_true(@math.close(concrete.call(0.5), 0.02))
}

///|
test "convex monotone interpolation forwards base range and extrapolation API" {
  let interpolation = @interpolations.ConvexMonotoneInterpolation::new(
    [0.0, 1.0],
    [0.0, 0.02],
    0.3,
    0.7,
    true,
  )

  assert_false(interpolation.empty())
  assert_true(interpolation.is_in_range(0.5))
  assert_true(@math.close(interpolation.x_min(), 0.0))
  assert_true(@math.close(interpolation.x_max(), 1.0))
  assert_eq(interpolation.x_values(), [0.0, 1.0])
  assert_eq(interpolation.y_values(), [0.0, 0.02])
  assert_false(interpolation.allows_extrapolation())
  interpolation.enable_extrapolation()
  assert_true(interpolation.allows_extrapolation())
  assert_true(@math.close(interpolation.call(1.5), 0.02))
  interpolation.disable_extrapolation()
  assert_false(interpolation.allows_extrapolation())
}
