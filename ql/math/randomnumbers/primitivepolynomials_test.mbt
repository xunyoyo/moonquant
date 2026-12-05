// Ported from QuantLib v1.44 ql/math/randomnumbers/primitivepolynomials.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002 Peter Jäckel "Monte Carlo Methods in Finance".
// All rights reserved.
//
// Permission to use, copy, modify, and distribute this software is freely
// granted, provided that this notice is preserved.

///|
test "primitive polynomial table matches the QuantLib v1.44 degree rows" {
  let table = @randomnumbers.primitive_polynomials()
  // Row lengths and rolling checksums of the C++ coefficients in source order.
  let expected : Array[(Int32, UInt64)] = [
    (2, 0UL),
    (2, 1UL),
    (3, 131073UL),
    (3, 131075UL),
    (7, 24769694872109063UL),
    (7, 18388197948566667282UL),
    (19, 459367041733885985UL),
    (17, 2031122641671553089UL),
    (49, 6190379227428421777UL),
    (61, 14426840880185868539UL),
    (177, 2484411857991369237UL),
    (145, 16255856363921736596UL),
    (631, 5376935882543859851UL),
    (757, 10856716995288371335UL),
    (1801, 4033110550756859893UL),
    (2049, 11653955195570503949UL),
    (7711, 9392651107039215151UL),
    (7777, 13275848243048416276UL),
  ]
  assert_eq(@randomnumbers.max_primitive_polynomial_degree, 18)
  assert_eq(table.length(), expected.length())
  for index, row in table {
    let (count, checksum) = expected[index]
    assert_eq(row.length(), count)
    assert_eq(row[row.length() - 1], -1L)
    let mut actual = 0UL
    for column in 0..<(row.length() - 1) {
      actual = actual * 131071UL + row[column].reinterpret_as_uint64()
    }
    assert_eq(actual, checksum)
  }
  assert_eq(table[0][0], 0L)
  assert_eq(table[17][0], 19L)
  assert_eq(table[17][7775], 131059L)
  assert_eq(table[0][1], -1L)
  assert_eq(table[1][1], -1L)
  assert_eq(table[2][2], -1L)
}

///|
test "primitive polynomial dimension limit rounds up to a complete degree" {
  let table = @randomnumbers.primitive_polynomials(max_dimension=3)
  assert_eq(table.length(), 3)
  assert_eq(table[0][1], -1L)
  assert_eq(table[1][1], -1L)
  assert_eq(table[2][2], -1L)

  let full_table = @randomnumbers.primitive_polynomials()
  let mut previous_limit = 0
  for index, row in full_table {
    let limit = previous_limit + row.length() - 1
    let first = @randomnumbers.primitive_polynomials(
      max_dimension=previous_limit + 1,
    )
    let last = @randomnumbers.primitive_polynomials(max_dimension=limit)
    assert_eq(first.length(), index + 1)
    assert_eq(last, first)
    assert_eq(first[index], row)
    previous_limit = limit
  }
  assert_eq(previous_limit, 21200)
}

///|
test "primitive polynomial dimension limit raises a requirement error" {
  let result : Result[Array[Array[Int64]], @base.QlError] = Ok(
    @randomnumbers.primitive_polynomials(max_dimension=21201),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement("primitive polynomial dimension exceeds 21200"),
    ),
  )
}

///|
test "primitive polynomial lookups are independent of caller mutations" {
  let table = @randomnumbers.primitive_polynomials()
  table[0][0] = 42L
  table[1] = []
  let subsequent = @randomnumbers.primitive_polynomials()
  assert_eq(subsequent[0][0], 0L)
  assert_eq(subsequent[1].length(), 2)
  assert_eq(subsequent[1][0], 1L)
  assert_eq(subsequent[1][1], -1L)
}
