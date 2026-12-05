// Ported from QuantLib v1.44 `test-suite/array.cpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 StatPro Italia srl

///|
test "array.cpp::testConstruction" {
  let empty = @linear_algebra.QlArray::new(0)
  assert_true(empty.is_empty())

  let size = 5
  let sized = @linear_algebra.QlArray::new(size)
  assert_eq(sized.length(), size)

  let value = 42.0
  let filled = @linear_algebra.QlArray::new(size, fill=value)
  assert_eq(filled.length(), size)
  for i in 0..<size {
    assert_eq(filled[i], value)
  }

  let increment = 3.0
  let stepped = @linear_algebra.QlArray::new(size, fill=value, increment~)
  assert_eq(stepped.length(), size)
  for i in 0..<size {
    assert_eq(stepped[i], value + i.to_double() * increment)
  }

  let empty_copy = empty.copy()
  assert_eq(empty_copy.length(), empty.length())
  let copy = filled.copy()
  assert_eq(copy.length(), filled.length())
  for i in 0..<filled.length() {
    assert_eq(copy[i], filled[i])
  }

  let transformed = @linear_algebra.QlArray::new(5)
  for i in 0..<transformed.length() {
    transformed[i] = i.to_double()
  }
  for i in 0..<transformed.length() {
    let x = transformed[i]
    transformed[i] = x * x
  }
  for i in 0..<transformed.length() {
    let x = i.to_double()
    assert_true((transformed[i] - x * x).abs() < 1.0e-5)
  }

  let integers : FixedArray[Int32] = [1, 2, 3, 4, 5]
  let converted = @linear_algebra.QlArray::from_iter(
    integers.iter().map(i => i.to_double()),
  )
  assert_eq(sized.length(), size)
  assert_eq(converted.length(), size)
  for i in 0..<size {
    assert_eq(converted[i], (i + 1).to_double())
  }
}

///|
fn array_for_functions() -> @linear_algebra.QlArray raise @base.QlError {
  let a = @linear_algebra.QlArray::new(5)
  for i in 0..<a.length() {
    a[i] = @math.sin(i.to_double()) + 1.1
  }
  a
}

///|
test "array.cpp::testArrayFunctions" {
  let a = array_for_functions()
  let exponent = -2.3
  let power = a.pow(exponent)
  let exponential = a.exp()
  let logarithm = a.log()
  let square_root = a.sqrt()
  let absolute = a.abs()
  let temporary_power = array_for_functions().pow(exponent)
  let temporary_exponential = array_for_functions().exp()
  let temporary_logarithm = array_for_functions().log()
  let temporary_square_root = array_for_functions().sqrt()
  let temporary_absolute = array_for_functions().abs()

  let tol = 10.0 * @base.QL_EPSILON
  for i in 0..<a.length() {
    let x = a[i]
    @testkit.assert_golden(power[i], @math.pow(x, exponent), atol=tol, rtol=0.0)
    @testkit.assert_golden(
      temporary_power[i],
      @math.pow(x, exponent),
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(exponential[i], @math.exp(x), atol=tol, rtol=0.0)
    @testkit.assert_golden(
      temporary_exponential[i],
      @math.exp(x),
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(logarithm[i], @math.ln(x), atol=tol, rtol=0.0)
    @testkit.assert_golden(
      temporary_logarithm[i],
      @math.ln(x),
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(square_root[i], x.sqrt(), atol=tol, rtol=0.0)
    @testkit.assert_golden(
      temporary_square_root[i],
      x.sqrt(),
      atol=tol,
      rtol=0.0,
    )
    @testkit.assert_golden(absolute[i], x.abs(), atol=tol, rtol=0.0)
    @testkit.assert_golden(temporary_absolute[i], x.abs(), atol=tol, rtol=0.0)
  }
}

///|
test "array.cpp::testArrayResize" {
  let a = @linear_algebra.QlArray::new(10, fill=1.0, increment=1.0)
  let tol = 10.0 * @base.QL_EPSILON
  for i in 0..<10 {
    @testkit.assert_close_percent(a[i], (i + 1).to_double(), tol)
  }

  a.resize(5)
  assert_eq(a.length(), 5)
  for i in 0..<5 {
    @testkit.assert_close_percent(a[i], (i + 1).to_double(), tol)
  }

  a.resize(15)
  assert_eq(a.length(), 15)
  for i in 0..<5 {
    @testkit.assert_close_percent(a[i], (i + 1).to_double(), tol)
  }

  // D0052 value iterators allow observing writes through the original storage.
  let same_size_iter = a.iter()
  let shrink_iter = a.iter()
  a.resize(a.length())
  a[0] = 7.0
  assert_eq(same_size_iter.next(), a.iter().next())

  a.resize(10)
  assert_eq(a.length(), 10)
  a[0] = 8.0
  assert_eq(shrink_iter.next(), a.iter().next())
}

///|
fn array_for_operators() -> @linear_algebra.QlArray {
  @linear_algebra.QlArray::from_buffer([1.1, 2.2, 3.3])
}

///|
fn assert_array_close(
  actual : @linear_algebra.QlArray,
  expected : ArrayView[Double],
) -> Unit raise {
  assert_eq(actual.length(), expected.length())
  for i in 0..<actual.length() {
    @testkit.assert_close_percent(
      actual[i],
      expected[i],
      100.0 * @base.QL_EPSILON,
    )
  }
}

///|
test "array.cpp::testArrayOperators" {
  let a = array_for_operators()

  let positive = [1.1, 2.2, 3.3]
  assert_array_close(a.positive(), positive)
  assert_array_close(array_for_operators().positive(), positive)

  let negative = [-1.1, -2.2, -3.3]
  assert_array_close(-a, negative)
  assert_array_close(-array_for_operators(), negative)

  let array_sum = [2.2, 4.4, 6.6]
  assert_array_close(a + a, array_sum)
  assert_array_close(a + array_for_operators(), array_sum)
  assert_array_close(array_for_operators() + a, array_sum)
  assert_array_close(array_for_operators() + array_for_operators(), array_sum)

  let scalar_sum = [2.2, 3.3, 4.4]
  assert_array_close(a.add_scalar(1.1), scalar_sum)
  assert_array_close(array_for_operators().add_scalar(1.1), scalar_sum)
  assert_array_close(a.scalar_add(1.1), scalar_sum)
  assert_array_close(array_for_operators().scalar_add(1.1), scalar_sum)

  let array_difference = [0.0, 0.0, 0.0]
  assert_array_close(a - a, array_difference)
  assert_array_close(a - array_for_operators(), array_difference)
  assert_array_close(array_for_operators() - a, array_difference)
  assert_array_close(
    array_for_operators() - array_for_operators(),
    array_difference,
  )

  let right_scalar_difference = [0.0, 1.1, 2.2]
  let left_scalar_difference = [0.0, -1.1, -2.2]
  assert_array_close(a.sub_scalar(1.1), right_scalar_difference)
  assert_array_close(
    array_for_operators().sub_scalar(1.1),
    right_scalar_difference,
  )
  assert_array_close(a.scalar_sub(1.1), left_scalar_difference)
  assert_array_close(
    array_for_operators().scalar_sub(1.1),
    left_scalar_difference,
  )

  let array_product = [1.1 * 1.1, 2.2 * 2.2, 3.3 * 3.3]
  assert_array_close(a * a, array_product)
  assert_array_close(a * array_for_operators(), array_product)
  assert_array_close(array_for_operators() * a, array_product)
  assert_array_close(
    array_for_operators() * array_for_operators(),
    array_product,
  )

  let scalar_product = [1.1 * 1.1, 2.2 * 1.1, 3.3 * 1.1]
  assert_array_close(a.mul_scalar(1.1), scalar_product)
  assert_array_close(array_for_operators().mul_scalar(1.1), scalar_product)
  assert_array_close(a.scalar_mul(1.1), scalar_product)
  assert_array_close(array_for_operators().scalar_mul(1.1), scalar_product)

  let array_quotient = [1.0, 1.0, 1.0]
  assert_array_close(a / a, array_quotient)
  assert_array_close(a / array_for_operators(), array_quotient)
  assert_array_close(array_for_operators() / a, array_quotient)
  assert_array_close(
    array_for_operators() / array_for_operators(),
    array_quotient,
  )

  let right_scalar_quotient = [1.1 / 1.1, 2.2 / 1.1, 3.3 / 1.1]
  let left_scalar_quotient = [1.1 / 1.1, 1.1 / 2.2, 1.1 / 3.3]
  assert_array_close(a.div_scalar(1.1), right_scalar_quotient)
  assert_array_close(
    array_for_operators().div_scalar(1.1),
    right_scalar_quotient,
  )
  assert_array_close(a.scalar_div(1.1), left_scalar_quotient)
  assert_array_close(
    array_for_operators().scalar_div(1.1),
    left_scalar_quotient,
  )
}

///|
test "array incremental construction preserves rounding at each addition" {
  let a = @linear_algebra.QlArray::new(10, fill=0.1, increment=0.1)
  assert_eq(a[9], 0.9999999999999999)
}

///|
test "array shrink preserves iterator reads and limits the active prefix" {
  let a = @linear_algebra.QlArray::from_buffer([1.0, 2.0, 3.0])
  let before = a.iter()
  a.resize(2)
  a[0] = 7.0
  assert_eq(before.next(), Some(7.0))
  assert_eq(a.iter().to_array(), [7.0, 2.0])
  assert_eq(a.rev_iter().to_array(), [2.0, 7.0])
  assert_eq(a.front(), 7.0)
  assert_eq(a.back(), 2.0)
  assert_true((Some(a.get_checked(2)) catch { _ => None }) is None)
  assert_eq(a.copy().length(), 2)
  assert_eq(a.norm2(), 53.0.sqrt())
  assert_eq(a.dot_product(a), 53.0)
}

///|
test "dot_product rejects arrays with different lengths" {
  let left = @linear_algebra.QlArray::from_buffer([2.0])
  let right = @linear_algebra.QlArray::from_buffer([3.0, 4.0])
  let result = Ok(left.dot_product(right)) catch { error => Err(error) }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement(
        "arrays with different sizes (1, 2) cannot be multiplied",
      ),
    ),
  )
}
