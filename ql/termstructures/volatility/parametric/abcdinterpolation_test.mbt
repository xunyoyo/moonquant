///|
test "ABCD refreshes diagnostics when the shared interpolation updates" {
  let times = [1.0, 2.0]
  let vols = [0.25, 0.5]
  let abcd = @parametric.AbcdInterpolation::new(
    times,
    vols,
    a=0.0,
    b=0.0,
    d=0.25,
    a_is_fixed=true,
    b_is_fixed=true,
    c_is_fixed=true,
    d_is_fixed=true,
    update=false,
  )
  assert_true(@base.is_null(abcd.rms_error()))
  assert_true(@base.is_null(abcd.max_error()))
  assert_true(abcd.k_values().is_empty())
  let uncalibrated = Ok(abcd.call(1.0)) catch { error => Err(error) }
  assert_true(uncalibrated is Err(@base.Failure(_)))

  let interpolation = abcd.as_interpolation()
  interpolation.update()
  assert_true((abcd.call(1.5) - 0.25).abs() < 1.0e-14)
  assert_true((abcd.k(1.5) - 1.5).abs() < 1.0e-14)
  assert_true((abcd.k(0.0) - 0.0).abs() < 1.0e-14)
  assert_true((abcd.k(3.0) - 3.0).abs() < 1.0e-14)
  assert_true((abcd.k_at(3.0, [2.0, 4.0]) - 1.5).abs() < 1.0e-14)
  assert_true((abcd.rms_error() - 0.25).abs() < 1.0e-14)
  assert_true((abcd.max_error() - 0.25).abs() < 1.0e-14)

  vols[1] = 0.25
  abcd.update()
  assert_true((abcd.k_values()[1] - 1.0).abs() < 1.0e-14)
  assert_true(abcd.rms_error() < 1.0e-14)
  assert_true(abcd.max_error() < 1.0e-14)
}
