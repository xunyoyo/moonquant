// Ported from QuantLib v1.44 ql/methods/finitedifferences/tridiagonaloperator.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/tridiagonaloperator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
test "tridiagonal operator review regressions" {
  let a = @tridiagonal.TridiagonalOperator::identity(2)
  let b = @tridiagonal.TridiagonalOperator::identity(2)
  let sum = a + b
  let input = @linear_algebra.QlArray::from_iter([2.0, 3.0].iter())
  let output = sum.apply_to(input)
  assert_eq(output[0], 4.0)
  assert_eq(output[1], 6.0)

  let low = @linear_algebra.QlArray::from_iter([666666666.6666666, 0.0].iter())
  let diagonal = @linear_algebra.QlArray::from_iter(
    [1.0, -1000000000.0, 1.0].iter(),
  )
  let high = @linear_algebra.QlArray::from_iter([0.0, 333333333.3333333].iter())
  let cancellation = @tridiagonal.TridiagonalOperator::from_diagonals(
    low, diagonal, high,
  )
  let ones = @linear_algebra.QlArray::new(3, fill=1.0)
  let cancellation_output = cancellation.apply_to(ones)
  assert_eq(cancellation_output[1], 0.0)

  let identity = @tridiagonal.TridiagonalOperator::identity(2)
  let rhs = @linear_algebra.QlArray::from_iter([2.0, 3.0].iter())
  let result = @linear_algebra.QlArray::from_iter([0.0, 0.0, 99.0].iter())
  identity.solve_for_into(rhs, result)
  assert_eq(result[0], 2.0)
  assert_eq(result[1], 3.0)
  assert_eq(result[2], 99.0)
}
