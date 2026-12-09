///|
priv suberror AbcdCalibrationTestError {
  Cancelled
}

///|
priv struct AbcdCalibrationFailingOptimizer(Unit)

///|
impl @optimization.OptimizationMethod for AbcdCalibrationFailingOptimizer with fn minimize(
  _,
  _,
  _,
) {
  raise AbcdCalibrationTestError::Cancelled
}

///|
test "ABCD calibration default construction starts with zero coefficients" {
  let calibration = @parametric.AbcdCalibration::new_default()
  assert_eq(calibration.a(), 0.0)
  assert_eq(calibration.b(), 0.0)
  assert_eq(calibration.c(), 0.0)
  assert_eq(calibration.d(), 0.0)
}

///|
test "ABCD calibration preserves optimizer errors" {
  let optimizer : &@optimization.OptimizationMethod = AbcdCalibrationFailingOptimizer(
    (),
  )
  let calibration = @parametric.AbcdCalibration::new(
    [1.0, 2.0, 3.0, 4.0],
    [0.20, 0.19, 0.18, 0.17],
    optimization_method=optimizer,
  )
  let result : Result[Unit, Error] = Ok(calibration.compute()) catch {
    error => Err(error)
  }
  assert_true(result is Err(AbcdCalibrationTestError::Cancelled))
}
