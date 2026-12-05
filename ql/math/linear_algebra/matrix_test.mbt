///|
test "matrix row writes and iterators follow the captured storage across swap" {
  let matrix = @linear_algebra.Matrix::from_rows([
    [1.0, 2.0, 3.0],
    [4.0, 5.0, 6.0],
  ])
  let row = matrix.row(1)
  let all = matrix.iter()
  let reverse = matrix.rev_iter()
  let forward_row = matrix.row_iter(1)
  let reverse_row = matrix.row_rev_iter(1)
  let forward_column = matrix.column_iter(1)
  let reverse_column = matrix.column_rev_iter(1)
  let diagonal = matrix.diagonal_iter()
  let copied_diagonal = matrix.diagonal()
  row[0] = 40.0
  assert_eq(matrix[(1, 0)], 40.0)
  matrix[(1, 1)] = 50.0
  assert_eq(row[1], 50.0)
  assert_eq(all.next(), Some(1.0))

  let other = @linear_algebra.Matrix::new(1, 1, fill=99.0)
  @linear_algebra.swap(matrix, other)
  other[(0, 1)] = 20.0
  row[2] = 60.0
  assert_eq(other[(1, 2)], 60.0)
  assert_eq(matrix.iter().collect(), [99.0])
  assert_eq(all.collect(), [20.0, 3.0, 40.0, 50.0, 60.0])
  assert_eq(reverse.collect(), [60.0, 50.0, 40.0, 3.0, 20.0, 1.0])
  assert_eq(forward_row.collect(), [40.0, 50.0, 60.0])
  assert_eq(reverse_row.collect(), [60.0, 50.0, 40.0])
  assert_eq(forward_column.collect(), [20.0, 50.0])
  assert_eq(reverse_column.collect(), [50.0, 20.0])
  assert_eq(diagonal.collect(), [1.0, 50.0])
  assert_eq(copied_diagonal.iter().collect(), [1.0, 5.0])
}

///|
test "matrix assignment copies values and preserves existing views" {
  let matrix = @linear_algebra.Matrix::from_rows([[1.0, 2.0]])
  let row = matrix.row(0)
  let values = matrix.row_iter(0)
  let replacement = @linear_algebra.Matrix::from_rows([[3.0], [4.0]])
  matrix.assign(replacement)
  row[0] = 10.0
  replacement[(0, 0)] = 30.0
  assert_eq(values.collect(), [10.0, 2.0])
  assert_eq(matrix.iter().collect(), [3.0, 4.0])
  assert_eq(matrix.size1(), 2)
  assert_eq(matrix.size2(), 1)
  let invalid_row = Ok(matrix.row(-1)) catch { error => Err(error) }
  let invalid_column = Ok(matrix.column_iter(1)) catch { error => Err(error) }
  assert_true(
    invalid_row is Err(@base.QlError::Requirement("matrix access out of range")),
  )
  assert_true(
    invalid_column
    is Err(@base.QlError::Requirement("matrix column index out of bounds")),
  )
}

///|
test "matrix zero extents preserve shapes and allow empty traversals" {
  let empty : @linear_algebra.Matrix = Default::default()
  let tall = @linear_algebra.Matrix::new(3, 0)
  let wide = @linear_algebra.transpose(tall)
  assert_true(tall.is_empty())
  assert_true(wide.is_empty())
  assert_eq(wide.rows(), 0)
  assert_eq(wide.columns(), 3)
  assert_true(wide != empty)
  assert_true(tall.row(2).is_empty())
  assert_eq(tall.row_rev_iter(2).next(), None)
  assert_eq(wide.column_iter(2).next(), None)
  assert_eq(wide.column_rev_iter(2).next(), None)
  assert_eq(wide.diagonal_iter().next(), None)
  assert_eq(@linear_algebra.determinant(empty), 1.0)
  assert_true(@linear_algebra.inverse(empty) == empty)
}

///|
test "matrix outer product, transpose, and vector products" {
  let first = @linear_algebra.QlArray::from_buffer([2.0, 3.0])
  let second = @linear_algebra.QlArray::from_buffer([4.0, 5.0, 6.0])
  let matrix = @linear_algebra.outer_product(first, second)
  assert_true(
    @linear_algebra.outer_product_from_iter(first.iter(), second.iter()) ==
    matrix,
  )
  assert_eq(matrix.iter().collect(), [8.0, 10.0, 12.0, 12.0, 15.0, 18.0])
  assert_eq(@linear_algebra.transpose(matrix).iter().collect(), [
    8.0, 12.0, 10.0, 15.0, 12.0, 18.0,
  ])
  assert_eq(matrix.mul_vector(second).iter().collect(), [154.0, 231.0])
  assert_eq(matrix.vector_mul(first).iter().collect(), [52.0, 65.0, 78.0])
  let empty = @linear_algebra.QlArray::new(0)
  let no_first = Ok(@linear_algebra.outer_product(empty, empty)) catch {
    error => Err(error)
  }
  let no_second = Ok(@linear_algebra.outer_product(first, empty)) catch {
    error => Err(error)
  }
  assert_true(no_first is Err(@base.QlError::Requirement("null first vector")))
  assert_true(
    no_second is Err(@base.QlError::Requirement("null second vector")),
  )
}

///|
test "matrix determinant and inverse use row pivoting" {
  let matrix = @linear_algebra.Matrix::from_rows([
    [0.0, 2.0, 1.0],
    [1.0, 0.0, 3.0],
    [4.0, 1.0, 8.0],
  ])
  let snapshot = matrix.copy()
  let inverted = @linear_algebra.inverse(matrix)
  let product = matrix * inverted
  @testkit.assert_close_fraction(
    @linear_algebra.determinant(matrix),
    9.0,
    1.0e-14,
  )
  for row in 0..<3 {
    for column in 0..<3 {
      let expected = if row == column { 1.0 } else { 0.0 }
      @testkit.assert_golden(
        product[(row, column)],
        expected,
        atol=1.0e-14,
        rtol=0.0,
      )
    }
  }
  assert_true(matrix == snapshot)

  let odd_swap = @linear_algebra.Matrix::from_rows([[0.0, 2.0], [4.0, 0.0]])
  assert_eq(@linear_algebra.determinant(odd_swap), -8.0)
  let singular = @linear_algebra.Matrix::from_rows([[1.0, 2.0], [2.0, 4.0]])
  assert_eq(@linear_algebra.determinant(singular), 0.0)
  let singular_inverse = Ok(@linear_algebra.inverse(singular)) catch {
    error => Err(error)
  }
  assert_true(
    singular_inverse is Err(@base.QlError::Requirement("singular matrix given")),
  )
  let rectangle = @linear_algebra.Matrix::new(2, 3)
  let rectangle_inverse = Ok(@linear_algebra.inverse(rectangle)) catch {
    error => Err(error)
  }
  let rectangle_det = Ok(@linear_algebra.determinant(rectangle)) catch {
    error => Err(error)
  }
  assert_true(
    rectangle_inverse is Err(@base.QlError::Requirement("matrix is not square")),
  )
  assert_true(
    rectangle_det is Err(@base.QlError::Requirement("matrix is not square")),
  )
}
