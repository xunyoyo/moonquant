///|
test "array arithmetic and explicit copies" {
  let a = @linear_algebra.QlArray::from_buffer([2.0, 6.0])
  let b = @linear_algebra.QlArray::new(2, fill=2.0)
  assert_eq((a + b)[0], 4.0)
  assert_eq((a - b)[1], 4.0)
  assert_eq((a * b)[1], 12.0)
  assert_eq((a / b)[1], 3.0)
  assert_eq((-a)[0], -2.0)
  let copy = a.copy()
  copy[1] = 9.0
  a.set_checked(0, 3.0)
  assert_eq(copy[0], 2.0)
  assert_eq(a.get_checked(1), 6.0)
  assert_true((Some(a.get_checked(-1)) catch { _ => None }) is None)
}

///|
test "matrix arithmetic, checked indices, and explicit copies" {
  let a = @linear_algebra.Matrix::new(2, 3)
  a[(0, 1)] = 2.0
  a.set_checked(1, 2, 3.0)
  let b = @linear_algebra.Matrix::new(3, 1, fill=4.0)
  let product = a * b
  assert_eq(product.rows(), 2)
  assert_eq(product.columns(), 1)
  assert_eq(product[(0, 0)], 8.0)
  assert_eq(product.get_checked(1, 0), 12.0)
  assert_eq((a + a)[(1, 2)], 6.0)
  assert_eq((a - a)[(1, 2)], 0.0)
  assert_eq((-a)[(0, 1)], -2.0)
  let copy = a.copy()
  copy[(0, 1)] = 9.0
  assert_eq(a[(0, 1)], 2.0)
  assert_true((Some(a.get_checked(0, 3)) catch { _ => None }) is None)
  assert_true(
    (Some(@linear_algebra.Matrix::new(65536, 65536)) catch { _ => None })
    is None,
  )
}

///|
test "checked array arithmetic raises a catchable error for unequal lengths" {
  let a = @linear_algebra.QlArray::from_buffer([2.0])
  let b = @linear_algebra.QlArray::from_buffer([2.0, 6.0])
  let add = Ok(a.add_checked(b)) catch { error => Err(error) }
  let sub = Ok(a.sub_checked(b)) catch { error => Err(error) }
  let mul = Ok(a.mul_checked(b)) catch { error => Err(error) }
  let div = Ok(a.div_checked(b)) catch { error => Err(error) }
  assert_true(add is Err(@base.QlError::Requirement("array sizes must match")))
  assert_true(sub is Err(@base.QlError::Requirement("array sizes must match")))
  assert_true(mul is Err(@base.QlError::Requirement("array sizes must match")))
  assert_true(div is Err(@base.QlError::Requirement("array sizes must match")))
}

///|
test "checked matrix arithmetic raises a catchable error for incompatible shapes" {
  let row = @linear_algebra.Matrix::new(1, 2)
  let column = @linear_algebra.Matrix::new(2, 1)
  let add = Ok(row.add_checked(column)) catch { error => Err(error) }
  let sub = Ok(row.sub_checked(column)) catch { error => Err(error) }
  let mul = Ok(row.mul_checked(row)) catch { error => Err(error) }
  assert_true(
    add is Err(@base.QlError::Requirement("matrix shapes must match")),
  )
  assert_true(
    sub is Err(@base.QlError::Requirement("matrix shapes must match")),
  )
  assert_true(
    mul is Err(@base.QlError::Requirement("incompatible matrix product shapes")),
  )
  let tall = @linear_algebra.Matrix::new(65536, 0)
  let wide = @linear_algebra.Matrix::new(0, 65536)
  let overflow = Ok(tall.mul_checked(wide)) catch { error => Err(error) }
  assert_true(
    overflow
    is Err(@base.QlError::Requirement("matrix size exceeds the index range")),
  )
}
