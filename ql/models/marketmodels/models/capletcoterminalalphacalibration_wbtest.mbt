// Regression coverage for caller-owned calibration outputs.

///|
priv struct AlphaCalibrationCorrelation {
  matrices : Array[@linear_algebra.Matrix]
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for AlphaCalibrationCorrelation with fn times(
  _self,
) {
  [1.0, 2.0]
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for AlphaCalibrationCorrelation with fn rate_times(
  _self,
) {
  [1.0, 2.0, 3.0]
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for AlphaCalibrationCorrelation with fn number_of_rates(
  _self,
) {
  2
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for AlphaCalibrationCorrelation with fn correlations(
  self,
) {
  self.matrices
}

///|
fn alpha_calibration_fixture() -> (
  @marketmodels.EvolutionDescription,
  AlphaCalibrationCorrelation,
  Array[&PiecewiseConstantVariance],
  @curvestates.LMMCurveState,
) raise @base.QlError {
  let times = [1.0, 2.0, 3.0]
  let evolution = @marketmodels.EvolutionDescription::new(times)
  let identity = @linear_algebra.Matrix::from_rows([[1.0, 0.0], [0.0, 1.0]])
  let correlation = { matrices: [identity, identity], }
  let variances : Array[&PiecewiseConstantVariance] = [
    PiecewiseConstantAbcdVariance::new(0.0, 0.0, 1.0, 0.2, 0, times),
    PiecewiseConstantAbcdVariance::new(0.0, 0.0, 1.0, 0.2, 1, times),
  ]
  let curve = @curvestates.LMMCurveState::new(times)
  curve.set_on_forward_rates([0.04, 0.04])
  (evolution, correlation, variances, curve)
}

///|
test "alpha calibration retains unsolved output slots in both solver modes" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  let form = AlphaFormLinearHyperbolic::new(evolution.rate_times())
  let prior_root = @linear_algebra.Matrix::from_rows([[5.0]])
  for maximize in [false, true] {
    let alpha = [2.0, 3.0]
    let a = [4.0, 5.0, 6.0]
    let b = [7.0, 9.0]
    let roots = [prior_root]
    let result = Ok(
      CTSMMCapletAlphaFormCalibration::capletAlphaFormCalibration(
        evolution,
        correlation,
        variances,
        [0.01, 0.2],
        curve,
        0.0,
        [0.25, 0.0],
        [1.0, 1.0],
        [-1.0, -1.0],
        maximize,
        form,
        2,
        10,
        1.0e-8,
        alpha,
        a,
        b,
        roots,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.Failure("alpha form failure")))
    assert_eq(alpha, [0.25, 3.0])
    assert_eq(a, [1.0, 5.0])
    assert_eq(b, [1.0, 9.0])
    assert_eq(roots.length(), 1)
    assert_true(roots[0] == prior_root)

    let concrete = CTSMMCapletAlphaFormCalibration::new(
      evolution,
      correlation,
      variances,
      [0.01, 0.2],
      curve,
      0.0,
      [0.25, 0.0],
      [1.0, 1.0],
      [-1.0, -1.0],
      maximize,
    )
    concrete.alpha_[1] = 3.0
    concrete.a_[1] = 5.0
    concrete.b_[1] = 9.0
    let calibrator : &CTSMMCapletCalibration = concrete
    let result = Ok(calibrator.calibrate(2U, 1U, 1.0e-8)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.Failure("alpha form failure")))
    assert_eq(concrete.alpha_, [0.25, 3.0])
    assert_eq(concrete.a_, [1.0, 5.0])
    assert_eq(concrete.b_, [1.0, 9.0])
  }
}

///|
test "alpha calibration preserves b when the remaining variance is negative" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  let alpha = [2.0, 3.0]
  let a = [4.0, 5.0]
  let b = [7.0, 9.0]
  let roots = []
  let failures = CTSMMCapletAlphaFormCalibration::capletAlphaFormCalibration(
    evolution,
    correlation,
    variances,
    [0.6, 0.2],
    curve,
    0.0,
    [0.25, 0.0],
    [1.0, 1.0],
    [-1.0, -1.0],
    false,
    AlphaFormLinearHyperbolic::new(evolution.rate_times()),
    2,
    10,
    1.0e-8,
    alpha,
    a,
    b,
    roots,
  )
  assert_eq(failures, 0U)
  assert_eq(alpha, [0.25, 0.0])
  assert_true(a[1] != 5.0)
  assert_eq(b, [1.0, 9.0])
  assert_eq(roots.length(), 2)
}

///|
test "alpha calibration retains later pseudo-roots on a postcondition failure" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  correlation.matrices[0] = @linear_algebra.Matrix::from_rows([
    [1.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ])
  let prior_root = @linear_algebra.Matrix::from_rows([[5.0]])
  let roots = [prior_root, prior_root, prior_root]
  let alpha = []
  let a = []
  let b = []
  let result = Ok(
    CTSMMCapletAlphaFormCalibration::capletAlphaFormCalibration(
      evolution,
      correlation,
      variances,
      [0.6, 0.2],
      curve,
      0.0,
      [0.25, 0.0],
      [1.0, 1.0],
      [-1.0, -1.0],
      false,
      AlphaFormLinearHyperbolic::new(evolution.rate_times()),
      2,
      10,
      1.0e-8,
      alpha,
      a,
      b,
      roots,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Postcondition(_)))
  assert_eq(b, [1.0, 0.0])
  assert_eq(roots.length(), 2)
  assert_eq(roots[0].rows(), 3)
  assert_true(roots[1] == prior_root)
}
