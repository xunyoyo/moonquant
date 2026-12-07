// Ported from QuantLib v1.44 test-suite/covariance.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003 RiskMap srl

///|
test "covariance.cpp::testRankReduction" {
  let bad_correlation = @linear_algebra.Matrix::from_rows([
    [1.0, 0.9, 0.7],
    [0.9, 1.0, 0.3],
    [0.7, 0.3, 1.0],
  ])
  let good_correlation = @linear_algebra.Matrix::from_rows([
    [1.0, 0.894024408508599, 0.696319066114392],
    [0.894024408508599, 1.0, 0.300969036104592],
    [0.696319066114392, 0.300969036104592, 1.0],
  ])
  let root = rankReducedSqrt(
    bad_correlation,
    3,
    1.0,
    salvaging_algorithm=SalvagingAlgorithmType::Spectral,
  )
  let calculated_correlation = root.mul_checked(@linear_algebra.transpose(root))
  for i in 0..<3 {
    for j in 0..<3 {
      assert_true(
        (calculated_correlation[(i, j)] - good_correlation[(i, j)]).abs() <=
        1.0e-10,
      )
    }
  }

  let bad_covariance = @linear_algebra.Matrix::from_rows([
    [0.04000, 0.03240, 0.02240],
    [0.03240, 0.03240, 0.00864],
    [0.02240, 0.00864, 0.02560],
  ])
  let _ = pseudoSqrt(
    bad_covariance,
    salvaging_algorithm=SalvagingAlgorithmType::Spectral,
  )
  let covariance_root = rankReducedSqrt(
    bad_covariance,
    3,
    1.0,
    salvaging_algorithm=SalvagingAlgorithmType::Spectral,
  )
  let good_covariance = covariance_root.mul_checked(
    @linear_algebra.transpose(covariance_root),
  )
  assert_true(matrix_norm(good_covariance - bad_covariance) <= 4.0e-4)
}

///|
test "covariance.cpp::testSalvagingMatrix" {
  let bad_correlation = @linear_algebra.Matrix::from_rows([
    [1.0, 0.9, 0.7],
    [0.9, 1.0, 0.3],
    [0.7, 0.3, 1.0],
  ])
  let good_correlation = @linear_algebra.Matrix::from_rows([
    [1.0, 0.894024408508599, 0.696319066114392],
    [0.894024408508599, 1.0, 0.300969036104592],
    [0.696319066114392, 0.300969036104592, 1.0],
  ])
  let root = pseudoSqrt(
    bad_correlation,
    salvaging_algorithm=SalvagingAlgorithmType::Spectral,
  )
  let calculated_correlation = root.mul_checked(@linear_algebra.transpose(root))
  for i in 0..<3 {
    for j in 0..<3 {
      assert_true(
        (calculated_correlation[(i, j)] - good_correlation[(i, j)]).abs() <=
        1.0e-10,
      )
    }
  }

  let bad_covariance = @linear_algebra.Matrix::from_rows([
    [0.04000, 0.03240, 0.02240],
    [0.03240, 0.03240, 0.00864],
    [0.02240, 0.00864, 0.02560],
  ])
  let covariance_root = pseudoSqrt(
    bad_covariance,
    salvaging_algorithm=SalvagingAlgorithmType::Spectral,
  )
  let good_covariance = covariance_root.mul_checked(
    @linear_algebra.transpose(covariance_root),
  )
  assert_true(matrix_norm(good_covariance - bad_covariance) <= 4.0e-4)
}

///|
test "covariance.cpp::testCovariance" {
  let data = [[3.0, 9.0], [2.0, 7.0], [4.0, 12.0], [5.0, 15.0], [6.0, 17.0]]
  let expected_correlation = @linear_algebra.Matrix::from_rows([
    [1.0, 0.9970544855015813],
    [0.9970544855015813, 1.0],
  ])
  let statistics : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
    dimension=2,
  )
  for sample in data {
    statistics.add(sample)
  }
  let standard_deviations = statistics.standardDeviation()
  let calculated_statistics_covariance = statistics.covariance()
  let calculated_statistics_correlation = statistics.correlation()
  let expected_covariance = @linear_algebra.Matrix::from_rows([
    [standard_deviations[0] * standard_deviations[0], 6.5],
    [6.5, standard_deviations[1] * standard_deviations[1]],
  ])
  for i in 0..<2 {
    for j in 0..<2 {
      assert_true(
        (calculated_statistics_correlation[(i, j)] -
        expected_correlation[(i, j)]).abs() <=
        1.0e-10,
      )
      assert_true(
        (calculated_statistics_covariance[(i, j)] - expected_covariance[(i, j)]).abs() <=
        1.0e-10,
      )
    }
  }
  let calculated_covariance = getCovariance(
    @linear_algebra.QlArray::from_iter(standard_deviations.iter()),
    expected_correlation,
  )
  for i in 0..<2 {
    for j in 0..<2 {
      assert_true(
        (calculated_covariance[(i, j)] - expected_covariance[(i, j)]).abs() <=
        1.0e-10,
      )
    }
  }

  let decomposition = CovarianceDecomposition::new(expected_covariance)
  let calculated_correlation = decomposition.correlationMatrix()
  let calculated_standard_deviations = decomposition.standardDeviations()
  let variances = decomposition.variances()
  for i in 0..<2 {
    assert_true(
      (calculated_standard_deviations[i] - standard_deviations[i]).abs() <=
      1.0e-16,
    )
    assert_true(
      (variances[i] - standard_deviations[i] * standard_deviations[i]).abs() <=
      1.0e-14,
    )
    for j in 0..<2 {
      assert_true(
        (calculated_correlation[(i, j)] - expected_correlation[(i, j)]).abs() <=
        1.0e-14,
      )
    }
  }
}

///|
fn matrix_norm(matrix : @linear_algebra.Matrix) -> Double {
  let mut sum = 0.0
  for value in matrix.iter() {
    sum += value * value
  }
  sum.sqrt()
}
