// Ported from QuantLib v1.44 test-suite/matrices.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2007, 2008 Klaus Spanderen
// Copyright (C) 2007 Neil Firth
// Copyright (C) 2016 Peter Caspers

///|
fn matrices_test_fixtures() -> (
  Array[@linear_algebra.Matrix],
  @linear_algebra.Matrix,
) raise {
  let m1 = @linear_algebra.Matrix::from_rows([
    [1.0, 0.9, 0.7],
    [0.9, 1.0, 0.4],
    [0.7, 0.4, 1.0],
  ])
  let m2 = @linear_algebra.Matrix::from_rows([
    [1.0, 0.9, 0.7],
    [0.9, 1.0, 0.3],
    [0.7, 0.3, 1.0],
  ])
  let m3 = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 3.0, 4.0],
    [2.0, 0.0, 2.0, 1.0],
    [0.0, 1.0, 0.0, 0.0],
  ])
  let m4 = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 400.0],
    [2.0, 0.0, 1.0],
    [30.0, 2.0, 0.0],
    [2.0, 0.0, 1.05],
  ])
  let m5 = @linear_algebra.Matrix::from_rows([
    [2.0, -1.0, 0.0, 0.0],
    [-1.0, 2.0, -1.0, 0.0],
    [0.0, -1.0, 2.0, -1.0],
    [0.0, 0.0, -1.0, 2.0],
  ])
  let m6 = @linear_algebra.Matrix::from_rows([
    [1.0, -0.8084124981, 0.1915875019, 0.106775049],
    [-0.8084124981, 1.0, -0.6562326948, 0.1915875019],
    [0.1915875019, -0.6562326948, 1.0, -0.8084124981],
    [0.106775049, 0.1915875019, -0.8084124981, 1.0],
  ])
  let m7 = @linear_algebra.Matrix::from_rows([
    [1.0, 0.3, 0.2],
    [0.9, 1.0, 0.4],
    [0.7, 1.2, 1.0],
  ])
  let identity = @linear_algebra.Matrix::from_rows([
    [1.0, 0.0, 0.0],
    [0.0, 1.0, 0.0],
    [0.0, 0.0, 1.0],
  ])
  ([m1, m2, m3, m4, m5, m6, m7], identity)
}

///|
fn matrices_test_norm(matrix : @linear_algebra.Matrix) -> Double {
  let mut sum = 0.0
  for value in matrix.iter() {
    sum += value * value
  }
  sum.sqrt()
}

///|
fn matrices_test_assert_close_matrix(
  actual : @linear_algebra.Matrix,
  expected : @linear_algebra.Matrix,
  percent : Double,
) -> Unit raise {
  assert_eq(actual.rows(), expected.rows())
  assert_eq(actual.columns(), expected.columns())
  for i in 0..<actual.rows() {
    for j in 0..<actual.columns() {
      @testkit.assert_close_percent(actual[(i, j)], expected[(i, j)], percent)
    }
  }
}

///|
fn matrices_test_assert_close_array(
  actual : @linear_algebra.QlArray,
  expected : @linear_algebra.QlArray,
  tolerance : Double,
) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  for i in 0..<actual.length() {
    assert_true((actual[i] - expected[i]).abs() <= tolerance)
  }
}

///|
fn matrices_test_assert_equal_array(
  actual : @linear_algebra.QlArray,
  expected : @linear_algebra.QlArray,
) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  for i in 0..<actual.length() {
    assert_eq(actual[i], expected[i])
  }
}

///|
test "matrices.cpp::testEigenvectors" {
  let (fixtures, identity) = matrices_test_fixtures()
  for matrix in [fixtures[0], fixtures[1]] {
    let decomposition = @linear_algebra.SymmetricSchurDecomposition::new(matrix)
    let eigenvalues = decomposition.eigenvalues()
    let eigenvectors = decomposition.eigenvectors()
    let mut minimum_holder = @base.QL_MAX_REAL
    for i in 0..<3 {
      let vector = @linear_algebra.QlArray::from_iter(
        eigenvectors.column_iter(i),
      )
      let lhs = matrix.mul_vector(vector)
      let rhs = vector.mul_scalar(eigenvalues[i])
      assert_true(lhs.sub_checked(rhs).norm2() <= 1.0e-15)
      assert_true(eigenvalues[i] < minimum_holder)
      minimum_holder = eigenvalues[i]
    }
    let product = eigenvectors.mul_checked(
      @linear_algebra.transpose(eigenvectors),
    )
    assert_true(matrices_test_norm(product.sub_checked(identity)) <= 1.0e-15)
  }
}

///|
test "matrices.cpp::testSqrt" {
  let (fixtures, _) = matrices_test_fixtures()
  let root = @optimization.pseudoSqrt(
    fixtures[0],
    salvaging_algorithm=NoSalvaging,
  )
  let product = root.mul_checked(@linear_algebra.transpose(root))
  assert_true(matrices_test_norm(product.sub_checked(fixtures[0])) <= 1.0e-12)
}

///|
test "matrices.cpp::testHighamSqrt" {
  let (fixtures, _) = matrices_test_fixtures()
  let higham = @optimization.pseudoSqrt(fixtures[4], salvaging_algorithm=Higham)
  let expected = @optimization.pseudoSqrt(
    fixtures[5],
    salvaging_algorithm=NoSalvaging,
  )
  assert_true(matrices_test_norm(expected.sub_checked(higham)) <= 1.0e-4)
}

///|
test "matrices.cpp::testSVD" {
  let (fixtures, identity) = matrices_test_fixtures()
  let test_matrices = [fixtures[0], fixtures[1], fixtures[2], fixtures[3]]
  for matrix in test_matrices {
    let decomposition = @linear_algebra.SVD::new(matrix)
    let u = decomposition.u()
    let singular_values = decomposition.singularValues()
    let diagonal = decomposition.s()
    let v = decomposition.v()
    for i in 0..<diagonal.rows() {
      assert_eq(diagonal[(i, i)], singular_values[i])
    }
    let uu = @linear_algebra.transpose(u).mul_checked(u)
    assert_true(matrices_test_norm(uu.sub_checked(identity)) <= 1.0e-12)
    let vv = @linear_algebra.transpose(v).mul_checked(v)
    assert_true(matrices_test_norm(vv.sub_checked(identity)) <= 1.0e-12)
    let reconstructed = u
      .mul_checked(diagonal)
      .mul_checked(@linear_algebra.transpose(v))
    assert_true(
      matrices_test_norm(reconstructed.sub_checked(matrix)) <= 1.0e-12,
    )
  }
}

///|
test "matrices.cpp::testQRDecomposition" {
  let (fixtures, identity) = matrices_test_fixtures()
  let m3t = @linear_algebra.transpose(fixtures[2])
  let m4t = @linear_algebra.transpose(fixtures[3])
  let matrices = [
    fixtures[0],
    fixtures[1],
    identity,
    fixtures[2],
    m3t,
    fixtures[3],
    m4t,
    fixtures[4],
  ]
  for matrix in matrices {
    let q : @linear_algebra.Matrix = Default::default()
    let r : @linear_algebra.Matrix = Default::default()
    let pivots = @linear_algebra.qrDecomposition(matrix, q, r, pivot=true)
    let permutation = @linear_algebra.Matrix::new(
      matrix.columns(),
      matrix.columns(),
    )
    for i in 0..<permutation.columns() {
      permutation.set((pivots[i], i), 1.0)
    }
    let permuted = matrix.mul_checked(permutation)
    let qr = q.mul_checked(r)
    assert_true(matrices_test_norm(qr.sub_checked(permuted)) <= 1.0e-12)

    let _ = @linear_algebra.qrDecomposition(matrix, q, r, pivot=false)
    let qr_without_pivot = q.mul_checked(r)
    assert_true(
      matrices_test_norm(qr_without_pivot.sub_checked(matrix)) <= 1.0e-12,
    )
  }
}

///|
test "matrices.cpp::testQRSolve" {
  let (fixtures, identity) = matrices_test_fixtures()
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  let big_matrix = @linear_algebra.Matrix::new(50, 100)
  for i in 0..<50 {
    big_matrix.set((i, i), i.to_double() + 1.0)
  }
  let random_matrix = @linear_algebra.Matrix::new(50, 200)
  for i in 0..<50 {
    for j in 0..<200 {
      random_matrix.set((i, j), rng.nextReal())
    }
  }
  let matrices = [
    fixtures[0],
    fixtures[1],
    fixtures[2],
    @linear_algebra.transpose(fixtures[2]),
    fixtures[3],
    @linear_algebra.transpose(fixtures[3]),
    fixtures[4],
    identity,
    fixtures[6],
    big_matrix,
    @linear_algebra.transpose(big_matrix),
    random_matrix,
    @linear_algebra.transpose(random_matrix),
  ]
  for matrix in matrices {
    let b = @linear_algebra.QlArray::new(matrix.rows())
    for _ in 0..<10 {
      for i in 0..<b.length() {
        b.set(i, rng.nextReal())
      }
      let x = @linear_algebra.qrSolve(matrix, b, pivot=true)
      if matrix.columns() >= matrix.rows() {
        let residual = matrix.mul_vector(x).sub_checked(b)
        assert_true(residual.norm2() <= 1.0e-12)
      } else {
        let n = matrix.columns()
        let reference = @linear_algebra.QlArray::new(n)
        let decomposition = @linear_algebra.SVD::new(matrix)
        let u = decomposition.u()
        let v = decomposition.v()
        let singular_values = decomposition.singularValues()
        let threshold = n.to_double() * @base.QL_EPSILON
        for i in 0..<n {
          if singular_values[i] > threshold {
            let column = @linear_algebra.QlArray::from_iter(u.column_iter(i))
            let coefficient = column.dot_product(b) / singular_values[i]
            for j in 0..<n {
              reference.set(j, reference[j] + coefficient * v[(j, i)])
            }
          }
        }
        assert_true(reference.sub_checked(x).norm2() <= 1.0e-12)
      }
    }
  }
}

///|
test "matrices.cpp::testInverse" {
  let (fixtures, identity3) = matrices_test_fixtures()
  let matrices = [fixtures[0], fixtures[1], identity3, fixtures[4]]
  for matrix in matrices {
    let inverse = @linear_algebra.inverse(matrix)
    let identity = @linear_algebra.Matrix::new(matrix.rows(), matrix.rows())
    for i in 0..<matrix.rows() {
      identity.set((i, i), 1.0)
    }
    let left = inverse.mul_checked(matrix)
    let right = matrix.mul_checked(inverse)
    assert_true(matrices_test_norm(left.sub_checked(identity)) <= 1.0e-12)
    assert_true(matrices_test_norm(right.sub_checked(identity)) <= 1.0e-12)
  }
}

///|
test "matrices.cpp::testDeterminant" {
  let (fixtures, identity) = matrices_test_fixtures()
  let tolerance = 1.0e-10
  let matrices = [fixtures[0], fixtures[1], fixtures[4], fixtures[5], identity]
  let expected = [0.044, -0.012, 5.0, 5.7621e-11, 1.0]
  for j in 0..<matrices.length() {
    let calculated = @linear_algebra.determinant(matrices[j])
    assert_true((expected[j] - calculated).abs() <= tolerance)
  }
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  for j in 0..<100 {
    let matrix = @linear_algebra.Matrix::new(3, 3)
    for i in 0..<3 {
      for k in 0..<3 {
        matrix.set((i, k), rng.nextReal())
      }
    }
    if j % 3 == 0 {
      let row = (3.0 * rng.nextReal()).to_int()
      for k in 0..<3 {
        matrix.set((row, k), 0.0)
      }
    }
    let a = matrix[(0, 0)]
    let b = matrix[(0, 1)]
    let c = matrix[(0, 2)]
    let d = matrix[(1, 0)]
    let e = matrix[(1, 1)]
    let f = matrix[(1, 2)]
    let g = matrix[(2, 0)]
    let h = matrix[(2, 1)]
    let i = matrix[(2, 2)]
    let expected = a * e * i +
      b * f * g +
      c * d * h -
      (g * e * c + h * f * a + i * d * b)
    let calculated = @linear_algebra.determinant(matrix)
    assert_true((expected - calculated).abs() <= tolerance)
  }
}

///|
test "matrices.cpp::testOrthogonalProjection" {
  let dimension = 1000
  let number_vectors = 50
  let test_matrix = @linear_algebra.Matrix::new(number_vectors, dimension)
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1UL)
  for i in 0..<number_vectors {
    for j in 0..<dimension {
      test_matrix.set((i, j), rng.nextReal())
    }
  }
  let projector = @linear_algebra.OrthogonalProjections::new(
    test_matrix, 100.0, 1.0e-6,
  )
  let valid = projector.valid_vectors()
  let mut orthogonality_failures = 0
  let mut projection_failures = 0
  for i in 0..<number_vectors {
    if valid[i] {
      let projected = projector.get_vector(i)
      for j in 0..<number_vectors {
        if valid[j] && i != j {
          let mut dot = 0.0
          for k in 0..<dimension {
            dot += test_matrix[(j, k)] * projected[k]
          }
          if dot.abs() > 1.0e-11 {
            orthogonality_failures += 1
          }
        }
      }
      let mut inner_product = 0.0
      let mut norm_squared = 0.0
      for j in 0..<dimension {
        inner_product += projected[j] * test_matrix[(i, j)]
        norm_squared += test_matrix[(i, j)] * test_matrix[(i, j)]
      }
      if (inner_product - norm_squared).abs() > 1.0e-11 {
        projection_failures += 1
      }
    }
  }
  assert_true(orthogonality_failures == 0 && projection_failures == 0)
}

///|
test "matrices.cpp::testCholeskyDecomposition" {
  let rows = [
    [
      6.4e-05, 5.28e-05, 2.28e-05, 0.00032, 0.00036, 6.4e-05, 6.3968010664e-06, 7.2e-05,
      7.19460269899e-06, 1.2e-05, 1.19970004999e-06,
    ],
    [
      5.28e-05, 0.000121, 1.045e-05, 0.00044, 0.000165, 2.2e-05, 2.19890036657e-06,
      1.65e-05, 1.64876311852e-06, 1.1e-05, 1.09972504583e-06,
    ],
    [
      2.28e-05, 1.045e-05, 9.025e-05, 0.0, 0.0001425, 9.5e-06, 9.49525158294e-07,
      2.85e-05, 2.84786356835e-06, 4.75e-06, 4.74881269789e-07,
    ],
    [
      0.00032, 0.00044, 0.0, 0.04, 0.009, 0.0008, 7.996001333e-05, 0.0006, 5.99550224916e-05,
      0.0001, 9.99750041661e-06,
    ],
    [
      0.00036, 0.000165, 0.0001425, 0.009, 0.0225, 0.0003, 2.99850049987e-05, 0.001125,
      0.000112415667172, 0.000225, 2.24943759374e-05,
    ],
    [
      6.4e-05, 2.2e-05, 9.5e-06, 0.0008, 0.0003, 0.0001, 9.99500166625e-06, 7.5e-05,
      7.49437781145e-06, 2.0e-05, 1.99950008332e-06,
    ],
    [
      6.3968010664e-06, 2.19890036657e-06, 9.49525158294e-07, 7.996001333e-05, 2.99850049987e-05,
      9.99500166625e-06, 9.99000583083e-07, 7.49625124969e-06, 7.49063187129e-07,
      1.99900033325e-06, 1.99850066645e-07,
    ],
    [
      7.2e-05, 1.65e-05, 2.85e-05, 0.0006, 0.001125, 7.5e-05, 7.49625124969e-06,
      0.000225, 2.24831334343e-05, 1.5e-05, 1.49962506249e-06,
    ],
    [
      7.19460269899e-06, 1.64876311852e-06, 2.84786356835e-06, 5.99550224916e-05,
      0.000112415667172, 7.49437781145e-06, 7.49063187129e-07, 2.24831334343e-05,
      2.24662795123e-06, 1.49887556229e-06, 1.49850090584e-07,
    ],
    [
      1.2e-05, 1.1e-05, 4.75e-06, 0.0001, 0.000225, 2.0e-05, 1.99900033325e-06, 1.5e-05,
      1.49887556229e-06, 2.5e-05, 2.49937510415e-06,
    ],
    [
      1.19970004999e-06, 1.09972504583e-06, 4.74881269789e-07, 9.99750041661e-06,
      2.24943759374e-05, 1.99950008332e-06, 1.99850066645e-07, 1.49962506249e-06,
      1.49850090584e-07, 2.49937510415e-06, 2.49875036451e-07,
    ],
  ]
  let matrix = @linear_algebra.Matrix::from_rows(rows)
  let lower = @linear_algebra.cholesky_decomposition(matrix, flexible=true)
  let reproduced = lower.mul_checked(@linear_algebra.transpose(lower))
  for i in 0..<11 {
    for j in 0..<11 {
      assert_false(reproduced[(i, j)].is_nan())
      assert_true((matrix[(i, j)] - reproduced[(i, j)]).abs() <= 1.0e-12)
    }
  }
}

///|
test "matrices.cpp::testIterativeSolvers" {
  let (fixtures, _) = matrices_test_fixtures()
  let matrix = fixtures[0]
  let b = @linear_algebra.QlArray::from_iter([1.0, 0.5, 3.0].iter())
  let relative_tolerance = 1.0e4 * @base.QL_EPSILON
  let multiply : @linear_algebra.MatrixMult = x => {
    matrix.mul_vector(x) catch {
      error => abort(error.message())
    }
  }
  let solution = @linear_algebra.BiCGstab::new(multiply, 3, relative_tolerance)
    .solve(b)
    .x()
  assert_true(
    matrix.mul_vector(solution).sub_checked(b).norm2() / b.norm2() <=
    relative_tolerance,
  )

  let gmres = @linear_algebra.GMRES::new(multiply, 3, relative_tolerance).solve(
    b,
    x0=b,
  )
  assert_true(
    matrix.mul_vector(gmres.x()).sub_checked(b).norm2() / b.norm2() <=
    relative_tolerance,
  )
  for error in gmres.errors() {
    let solution = @linear_algebra.GMRES::new(multiply, 10, 1.01 * error)
      .solve(b, x0=b)
      .x()
    let calculated = matrix.mul_vector(solution).sub_checked(b).norm2() /
      b.norm2()
    assert_true((calculated - error).abs() <= relative_tolerance)
  }

  let inverse = @linear_algebra.inverse(matrix)
  let preconditioned_inverse : @linear_algebra.MatrixMult = x => {
    inverse.mul_vector(x) catch {
      error => abort(error.message())
    }
  }
  let exact = @linear_algebra.GMRES::new(
      multiply,
      1,
      relative_tolerance,
      preconditioner=preconditioned_inverse,
    )
    .solve(b, x0=b)
    .x()
  assert_true(
    matrix.mul_vector(exact).sub_checked(b).norm2() / b.norm2() <=
    relative_tolerance,
  )

  let nonsense = @linear_algebra.GMRES::new(
      multiply,
      3,
      relative_tolerance,
      preconditioner=multiply,
    )
    .solve(b, x0=b)
    .x()
  assert_true(
    matrix.mul_vector(nonsense).sub_checked(b).norm2() / b.norm2() <=
    relative_tolerance,
  )
}

///|
test "matrices.cpp::testInitializers" {
  let empty = @linear_algebra.Matrix::from_rows([])
  assert_eq(empty.rows(), 0)
  assert_eq(empty.columns(), 0)
  let matrix = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 3.0],
    [4.0, 5.0, 6.0],
  ])
  assert_eq(matrix.rows(), 2)
  assert_eq(matrix.columns(), 3)
  assert_eq(matrix[(0, 0)], 1.0)
  assert_eq(matrix[(0, 1)], 2.0)
  assert_eq(matrix[(0, 2)], 3.0)
  assert_eq(matrix[(1, 0)], 4.0)
  assert_eq(matrix[(1, 1)], 5.0)
  assert_eq(matrix[(1, 2)], 6.0)
}

///|
fn sparse_matrix_to_coordinate_tuple(
  matrix : @linear_algebra.SparseMatrix,
) -> Array[(Int32, Int32, Double)] {
  let coordinates = []
  for (row, column), value in matrix.values {
    coordinates.push((row, column, value))
  }
  // QuantLib's compressed matrix visits entries in row-major order.
  coordinates.sort_by((a, b) => {
    let row_order = a.0.compare(b.0)
    if row_order == 0 {
      a.1.compare(b.1)
    } else {
      row_order
    }
  })
  coordinates
}

///|
test "matrices.cpp::testSparseMatrixMemory" {
  let matrix = @linear_algebra.SparseMatrix::new(8, 4)
  // D0268 replaces the compressed row layout checks with empty values and row count.
  assert_eq(matrix.rows, 8)
  assert_eq(matrix.columns, 4)
  assert_eq(matrix.values.length(), 0)
  assert_eq(sparse_matrix_to_coordinate_tuple(matrix).length(), 0)

  matrix.set(3, 1, 42.0)
  let coordinates = sparse_matrix_to_coordinate_tuple(matrix)
  assert_eq(coordinates.length(), 1)
  assert_eq(coordinates[0], (3, 1, 42.0))

  matrix.set(1, 2, 6.0)
  let coordinates = sparse_matrix_to_coordinate_tuple(matrix)
  assert_eq(coordinates.length(), 2)
  assert_eq(coordinates[0], (1, 2, 6.0))

  let vector = @linear_algebra.QlArray::from_iter([1.0, 2.0, 3.0, 4.0].iter())
  matrices_test_assert_equal_array(
    @linear_algebra.prod(matrix, vector),
    @linear_algebra.QlArray::from_iter([0.0, 18.0, 0.0, 84.0].iter()),
  )

  matrix.set(3, 2, 43.0)
  let coordinates = sparse_matrix_to_coordinate_tuple(matrix)
  assert_eq(coordinates.length(), 3)
  assert_eq(coordinates[2], (3, 2, 43.0))

  matrix.set(7, 3, 44.0)
  let coordinates = sparse_matrix_to_coordinate_tuple(matrix)
  assert_eq(coordinates.length(), 4)
  assert_eq(coordinates[3], (7, 3, 44.0))

  let entries_per_row = Array::make(matrix.rows, 0)
  for (row, _), _ in matrix.values {
    entries_per_row[row] += 1
  }
  let mut entries = 0
  for count in entries_per_row {
    entries += count
  }
  assert_eq(entries, 4)
}

///|
test "matrices.cpp::testOperators" {
  let get_matrix = fn() -> @linear_algebra.Matrix raise {
    @linear_algebra.Matrix::new(2, 3, fill=4.0)
  }
  let matrix = get_matrix()
  let tolerance = 100.0 * @base.QL_EPSILON
  let negative = @linear_algebra.Matrix::new(2, 3, fill=-4.0)
  matrices_test_assert_close_matrix(-matrix, negative, tolerance)
  matrices_test_assert_close_matrix(-get_matrix(), negative, tolerance)
  let sum = @linear_algebra.Matrix::new(2, 3, fill=8.0)
  matrices_test_assert_close_matrix(matrix + matrix, sum, tolerance)
  matrices_test_assert_close_matrix(matrix + get_matrix(), sum, tolerance)
  matrices_test_assert_close_matrix(get_matrix() + matrix, sum, tolerance)
  matrices_test_assert_close_matrix(get_matrix() + get_matrix(), sum, tolerance)
  let difference = @linear_algebra.Matrix::new(2, 3)
  matrices_test_assert_close_matrix(matrix - matrix, difference, tolerance)
  matrices_test_assert_close_matrix(
    matrix - get_matrix(),
    difference,
    tolerance,
  )
  matrices_test_assert_close_matrix(
    get_matrix() - matrix,
    difference,
    tolerance,
  )
  matrices_test_assert_close_matrix(
    get_matrix() - get_matrix(),
    difference,
    tolerance,
  )
  let scalar_product = @linear_algebra.Matrix::new(2, 3, fill=6.0)
  matrices_test_assert_close_matrix(
    matrix.mul_scalar(1.5),
    scalar_product,
    tolerance,
  )
  matrices_test_assert_close_matrix(
    get_matrix().mul_scalar(1.5),
    scalar_product,
    tolerance,
  )
  matrices_test_assert_close_matrix(
    matrix.scalar_mul(1.5),
    scalar_product,
    tolerance,
  )
  matrices_test_assert_close_matrix(
    get_matrix().scalar_mul(1.5),
    scalar_product,
    tolerance,
  )
  let scalar_quotient = @linear_algebra.Matrix::new(2, 3, fill=2.0)
  matrices_test_assert_close_matrix(
    matrix.div_scalar(2.0),
    scalar_quotient,
    tolerance,
  )
  matrices_test_assert_close_matrix(
    get_matrix().div_scalar(2.0),
    scalar_quotient,
    tolerance,
  )
}

///|
fn matrices_test_correlation(size : Int32) -> @linear_algebra.Matrix raise {
  let matrix = @linear_algebra.Matrix::new(size, size)
  for i in 0..<size {
    for j in i..<size {
      let penalty = if i != j { 0.02 * (i + j).to_double() } else { 0.0 }
      let value = @core_math.exp(
        -0.1 * (i.to_double() - j.to_double()).abs() - penalty,
      )
      matrix.set((i, j), value)
      matrix.set((j, i), value)
    }
  }
  matrix
}

///|
test "matrices.cpp::testPrincipalMatrixSqrt" {
  for size in [1, 4, 10, 40] {
    let correlation = matrices_test_correlation(size)
    let root = @optimization.pseudoSqrt(
      correlation,
      salvaging_algorithm=Principal,
    )
    matrices_test_assert_close_matrix(
      root,
      @linear_algebra.transpose(root),
      1.0e3 * @base.QL_EPSILON,
    )
    matrices_test_assert_close_matrix(
      root.mul_checked(root),
      correlation,
      1.0e5 * @base.QL_EPSILON,
    )
  }
}

///|
test "matrices.cpp::testCholeskySolverFor" {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  for size in [1, 4, 10, 25, 50] {
    let b = @linear_algebra.QlArray::new(size)
    for i in 0..<size {
      b.set(i, rng.nextReal())
    }
    let correlation = matrices_test_correlation(size)
    let solution = @linear_algebra.cholesky_solve_for(
      @linear_algebra.cholesky_decomposition(correlation),
      b,
    )
    assert_true(
      correlation.mul_vector(solution).sub_checked(b).norm2() <=
      20.0 * size.to_double().sqrt() * @base.QL_EPSILON,
    )
  }
}

///|
test "matrices.cpp::testCholeskySolverForIncomplete" {
  let matrix = @linear_algebra.Matrix::new(4, 4)
  matrix.set((0, 0), 1.0)
  matrix.set((1, 1), 1.0)
  matrix.set((0, 1), 0.9)
  matrix.set((1, 0), 0.9)
  let lower = @linear_algebra.cholesky_decomposition(matrix, flexible=true)
  matrices_test_assert_close_matrix(
    lower.mul_checked(@linear_algebra.transpose(lower)),
    matrix,
    100.0 * @base.QL_EPSILON,
  )
}

///|
test "matrices.cpp::testHouseholderTransformation" {
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  for size in 1..<10 {
    let vector = @linear_algebra.QlArray::new(size)
    let input = @linear_algebra.QlArray::new(size)
    for i in 0..<size {
      vector.set(i, rng.nextReal() - 0.5)
      input.set(i, rng.nextReal() - 0.5)
    }
    let identity = @linear_algebra.Matrix::new(size, size)
    for i in 0..<size {
      identity.set((i, i), 1.0)
    }
    let expected_matrix = identity.sub_checked(
      @linear_algebra.outer_product(vector, vector).scalar_mul(2.0),
    )
    let expected = expected_matrix.mul_vector(input)
    let calculated = @linear_algebra.HouseholderTransformation::new(vector).apply(
      input,
    )
    matrices_test_assert_close_array(
      calculated,
      expected,
      1.0e4 * @base.QL_EPSILON,
    )
  }
}

///|
test "matrices.cpp::testHouseholderReflection" {
  let tolerance = 1.0e4 * @base.QL_EPSILON
  let basis = index => {
    let vector = @linear_algebra.QlArray::new(5)
    vector.set(index, 1.0)
    vector
  }
  let e0 = basis(0)
  let reflection = @linear_algebra.HouseholderReflection::new(e0)
  for i in 0..<5 {
    matrices_test_assert_close_array(reflection.apply(basis(i)), e0, tolerance)
    let scaled = basis(i).mul_scalar(@base.M_PI)
    let expected_scaled = e0.mul_scalar(@base.M_PI)
    matrices_test_assert_close_array(
      reflection.apply(scaled),
      expected_scaled,
      tolerance,
    )
    let input = basis(i).add_checked(e0)
    let expected_value = if i == 0 { 2.0 } else { @base.M_SQRT2 }
    matrices_test_assert_close_array(
      reflection.apply(input),
      e0.mul_scalar(expected_value),
      tolerance,
    )
  }
  let axis = @linear_algebra.QlArray::from_iter([1.0, 0.0, 0.0].iter())
  let axis_reflection = @linear_algebra.HouseholderReflection::new(axis)
  let mut x = 10.0
  while x > 1.0e-50 {
    for third in [0.0, 1.0e-3] {
      let input = @linear_algebra.QlArray::from_iter([10.0, x, third].iter())
      let expected = @linear_algebra.QlArray::from_iter(
        [(100.0 + x * x + third * third).sqrt(), 0.0, 0.0].iter(),
      )
      matrices_test_assert_close_array(
        axis_reflection.apply(input),
        expected,
        tolerance,
      )
    }
    x *= 0.1
  }
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
  for i in 0..<100 {
    let vector = @linear_algebra.QlArray::from_iter(
      [rng.nextReal(), rng.nextReal(), rng.nextReal()].iter(),
    ).sub_scalar(0.5)
    let axis = i % 3
    let unit = @linear_algebra.QlArray::new(3)
    unit.set(axis, 1.0)
    let transform = @linear_algebra.HouseholderTransformation::new(
      vector.div_scalar(vector.norm2()),
    )
    let u = transform.getMatrix()
    let eu = u.mul_vector(unit)
    let a = @linear_algebra.QlArray::from_iter(
      [rng.nextReal(), rng.nextReal(), rng.nextReal()].iter(),
    ).sub_scalar(0.5)
    let reflection_vector = @linear_algebra.HouseholderReflection::new(eu).reflectionVector(
      a,
    )
    let h = @linear_algebra.HouseholderTransformation::new(reflection_vector).getMatrix()
    let actual = u.mul_checked(h).mul_vector(a)
    let expected = unit.mul_scalar(a.norm2())
    matrices_test_assert_close_array(actual, expected, tolerance)
  }
}
