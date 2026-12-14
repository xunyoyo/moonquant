// Regression coverage for the maximum-homogeneity calibration branches.

///|
test "first caplet quadratic and conflicting constraint branches" {
  // caplet variance, homogeneous first component, homogeneous second component,
  // correlation, priority, success, first solution component, swaption error.
  let cases = [
    (0.25, 0.6, 0.8, 1.0, 1.0, true, 0.5, 0.0),
    (9.0, 0.6, 0.8, 1.0, 0.49, false, -2.0, 3.0),
    (9.0, 0.6, 0.8, 1.0, 0.5, false, 1.0, 0.0),
    (0.0, 0.6, 0.8, 0.5, 1.0, false, 0.5, 0.0),
    (0.0, 0.1, 0.1, 0.5, 0.49, false, 0.5, 0.02.sqrt() - 0.5),
    (0.0, 0.1, 0.1, 0.5, 0.5, false, 0.02.sqrt(), 0.0),
  ]
  for
    (
      variance,
      h0,
      h1,
      correlation,
      priority,
      expected_success,
      expected_first,
      expected_swap_error,
    ) in cases {
    let solution = [9.0, 9.0, 9.0]
    let (success, swap_error, cap_error) = caplet_closest_point(
      0,
      [h0, h1],
      [1.0],
      variance,
      [correlation],
      1.0,
      -1.0,
      priority,
      100,
      1.0e-10,
      solution,
      1.0,
    )
    assert_eq(success, expected_success)
    assert_true((solution[0] - expected_first).abs() < 1.0e-14)
    assert_true((swap_error - expected_swap_error).abs() < 1.0e-14)
    assert_eq(solution[2], 9.0)
    let homogeneous_variance = h0 * h0 + h1 * h1
    if success || (variance == 0.0 && homogeneous_variance > 0.25) {
      assert_true(
        (solution[1] - (homogeneous_variance - 0.25).sqrt()).abs() < 1.0e-14,
      )
    } else {
      assert_eq(solution[1], 0.0)
    }
    let expected_cap_error = if success || priority < 0.5 {
      0.0
    } else {
      (solution[0] * solution[0] - 2.0 * correlation * solution[0] + 1.0).sqrt() -
      variance.sqrt()
    }
    assert_true((cap_error - expected_cap_error).abs() < 1.0e-14)
  }
}

///|
test "later caplet projection and weighted minimization satisfy both surfaces" {
  for iterations in [0, 100] {
    for final_weight in [0.5, 1.0, 2.0] {
      let solution = [9.0, 9.0, 9.0, 9.0]
      let (success, swap_error, cap_error) = caplet_closest_point(
        1,
        [0.6, 0.2, 0.8],
        [1.0, 0.0],
        0.25,
        [1.0, 1.0],
        1.0,
        -1.0,
        1.0,
        iterations,
        1.0e-10,
        solution,
        final_weight,
      )
      assert_true(success)
      assert_eq(swap_error, 0.0)
      assert_eq(cap_error, 0.0)
      let swap_variance = solution[0] * solution[0] +
        solution[1] * solution[1] +
        solution[2] * solution[2]
      let cap_variance = (solution[0] - 1.0) * (solution[0] - 1.0) +
        solution[1] * solution[1]
      assert_true((swap_variance - 1.04).abs() < 1.0e-12)
      assert_true((cap_variance - 0.25).abs() < 1.0e-12)
      assert_eq(solution[3], 0.0)
    }
  }
}

///|
test "later caplet empty intersection trades off errors at each priority" {
  for priority in [0.0, 0.5, 1.0] {
    let solution = Array::make(3, 9.0)
    let (success, swap_error, cap_error) = caplet_closest_point(
      1,
      [0.6, 0.0, 0.8],
      [1.0, 0.0],
      16.0,
      [1.0, 1.0],
      1.0,
      -1.0,
      priority,
      100,
      1.0e-10,
      solution,
      1.0,
    )
    assert_false(success)
    let expected = priority + (1.0 - priority) * -3.0
    assert_true((solution[0] - expected).abs() < 1.0e-14)
    assert_eq(solution[1], 0.0)
    assert_eq(solution[2], 0.0)
    assert_true((swap_error - (expected - 1.0)).abs() < 1.0e-14)
    assert_true((cap_error - (-3.0 - expected)).abs() < 1.0e-14)
  }
}

///|
test "later caplet negative cylinder radius preserves zero radius fallback" {
  let solution = Array::make(3, 9.0)
  let (success, swap_error, cap_error) = caplet_closest_point(
    1,
    [0.6, 0.0, 0.8],
    [1.0, 0.0],
    0.0,
    [0.5, 0.5],
    1.0,
    -1.0,
    1.0,
    0,
    1.0e-10,
    solution,
    1.0,
  )
  assert_true(success)
  assert_eq(swap_error, 0.0)
  assert_eq(cap_error, 0.0)
  assert_true((solution[0] - 0.5).abs() < 1.0e-14)
  assert_eq(solution[1], 0.0)
  assert_true((solution[2] - 0.75.sqrt()).abs() < 1.0e-14)
}

///|
test "maximum homogeneity retains v1.44 repeated deformation index and partial outputs" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  let deformation = @ref.Ref::new(12.0)
  let swap_error = @ref.Ref::new(13.0)
  let old_root = @linear_algebra.Matrix::from_rows([[5.0]])
  let roots = [old_root, old_root, old_root]
  let failures = CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
    evolution,
    correlation,
    variances,
    [0.4, 0.2],
    curve,
    0.0,
    1.0,
    2,
    100,
    1.0e-8,
    deformation,
    swap_error,
    roots,
  )
  assert_eq(failures, 0U)
  assert_eq(swap_error.val, 0.0)
  assert_eq(roots.length(), 2)
  let z_inverse = @linear_algebra.inverse(
    @curvestates.coterminal_swap_zed_matrix(curve, 0.0),
  )
  let expected_first = ((0.16 - z_inverse[(0, 0)] * z_inverse[(0, 0)] * 0.04) /
  (z_inverse[(0, 1)] * z_inverse[(0, 1)])).sqrt()
  let calibrated_first = (roots[0][(1, 0)] * roots[0][(1, 0)] +
  roots[0][(1, 1)] * roots[0][(1, 1)]).sqrt()
  assert_true((calibrated_first - expected_first).abs() < 1.0e-14)
  let expected_deformation = 2.0 *
    (-expected_first - 0.2) *
    (-expected_first - 0.2)
  assert_true((deformation.val - expected_deformation).abs() < 1.0e-14)
  assert_eq(old_root[(0, 0)], 5.0)

  correlation.matrices[0] = @linear_algebra.Matrix::from_rows([
    [1.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ])
  let partial_roots = [old_root, old_root, old_root]
  let result = Ok(
    CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
      evolution,
      correlation,
      variances,
      [0.4, 0.2],
      curve,
      0.0,
      1.0,
      2,
      100,
      1.0e-8,
      deformation,
      swap_error,
      partial_roots,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Postcondition(_)))
  assert_eq(partial_roots.length(), 2)
  assert_eq(partial_roots[0].rows(), 3)
  assert_true(partial_roots[1] == old_root)
}

///|
test "maximum homogeneity factors fail before resetting caller outputs" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  for factors in [0, 3] {
    let deformation = @ref.Ref::new(12.0)
    let swap_error = @ref.Ref::new(13.0)
    let roots = [@linear_algebra.Matrix::from_rows([[5.0]])]
    let result = Ok(
      CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
        evolution,
        correlation,
        variances,
        [0.6, 0.2],
        curve,
        0.0,
        1.0,
        factors,
        100,
        1.0e-8,
        deformation,
        swap_error,
        roots,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.Requirement(_)))
    assert_eq(deformation.val, 12.0)
    assert_eq(swap_error.val, 13.0)
    assert_eq(roots.length(), 1)
    assert_eq(roots[0][(0, 0)], 5.0)
  }
}

///|
test "maximum homogeneity checks malformed variance profiles and pseudo-roots" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  let deformation = @ref.Ref::new(12.0)
  let swap_error = @ref.Ref::new(13.0)
  let old_root = @linear_algebra.Matrix::from_rows([[5.0]])
  let roots = [old_root]
  variances[0] = CTSMMCalibrationVariance::{
    rate_times: [1.0, 2.0, 3.0],
    variances: [],
    volatilities: [],
  }
  let result = Ok(
    CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
      evolution,
      correlation,
      variances,
      [0.4, 0.2],
      curve,
      0.0,
      1.0,
      2,
      100,
      1.0e-8,
      deformation,
      swap_error,
      roots,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(@base.Requirement("missing variance for swap rate 0 at step 0")),
  )
  assert_eq(deformation.val, 0.0)
  assert_eq(swap_error.val, 0.0)
  assert_true(roots[0] == old_root)

  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  correlation.matrices[0] = @linear_algebra.Matrix::from_rows([[1.0]])
  let result = Ok(
    CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
      evolution,
      correlation,
      variances,
      [0.4, 0.2],
      curve,
      0.0,
      1.0,
      2,
      100,
      1.0e-8,
      deformation,
      swap_error,
      roots,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Postcondition(_)))
  assert_true(roots[0] == old_root)
}

///|
test "maximum homogeneity reports infeasible targets through both calibration entry points" {
  let (evolution, correlation, variances, curve) = alpha_calibration_fixture()
  for priority in [0.0, 1.0] {
    let deformation = @ref.Ref::new(-1.0)
    let swap_error = @ref.Ref::new(-1.0)
    let roots = []
    let failures = CTSMMCapletMaxHomogeneityCalibration::capletMaxHomogeneityCalibration(
      evolution,
      correlation,
      variances,
      [0.6, 0.2],
      curve,
      0.0,
      priority,
      2,
      100,
      1.0e-8,
      deformation,
      swap_error,
      roots,
    )
    assert_eq(failures, 1U)
    assert_eq(roots.length(), 2)
    if priority == 0.0 {
      assert_true(swap_error.val > 0.0)
    } else {
      assert_eq(swap_error.val, 0.0)
    }
    let concrete = CTSMMCapletMaxHomogeneityCalibration::new(
      evolution,
      correlation,
      variances,
      [0.6, 0.2],
      curve,
      0.0,
      caplet0_swaption1_priority=priority,
    )
    let calibrator : &CTSMMCapletCalibration = concrete
    assert_false(calibrator.calibrate(2U, 1U, 1.0e-8))
    assert_eq(calibrator.failures(), failures)
    assert_eq(calibrator.deformation_size(), deformation.val)
    assert_eq(concrete.total_swaption_error_.val, swap_error.val)
    let calibrated_roots = calibrator.swap_pseudo_roots()
    for step in 0..<2 {
      assert_true(calibrated_roots[step] == roots[step])
    }
  }
}
