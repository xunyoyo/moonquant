///|
test "bootstrap interpolation factories retain their QuantLib traits and node values" {
  let cases : Array[(@piecewise.StandardBootstrapInterpolator, Int32)] = [
    (Linear, 2),
    (LogLinear, 2),
    (BackwardFlat, 1),
    (ForwardFlat, 2),
  ]
  for entry in cases {
    let (interpolator, required) = entry
    assert_false(@piecewise.BootstrapInterpolator::global(interpolator))
    assert_eq(
      @piecewise.BootstrapInterpolator::required_points(interpolator),
      required,
    )
    let times = [0.0, 1.0, 2.0]
    let values = [1.0, 2.0, 3.0]
    let interpolation = @interpolations.interpolate_without_update(
      @piecewise.BootstrapInterpolator::factory(interpolator),
      times,
      values,
    )
    // Samples can change before the bootstrapper calls update.
    values[1] = 4.0
    interpolation.update()
    for i in 0..<times.length() {
      assert_true((interpolation.call(times[i]) - values[i]).abs() < 1.0e-14)
    }
  }
}
