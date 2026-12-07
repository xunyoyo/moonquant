// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/ninepointlinearop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
test "nine-point coefficients and reflected columns remain independent" {
  let layout = FdmLinearOpLayout::new([3, 3])
  let mesher = UniformGridMesher::new(layout, [(0.0, 2.0), (0.0, 2.0)])
  let op = NinePointLinearOp::new(0, 1, mesher)
  op.set_coefficient(1, 0, 2.0)
  op.set_coefficient(7, 0, 3.0)
  op.set_coefficient(3, 0, 7.0)
  let input = @linear_algebra.QlArray::from_buffer([1, 2, 3, 4, 5, 6, 7, 8, 9])
  let expected = @linear_algebra.QlArray::from_buffer([
    38, 0, 0, 0, 0, 0, 0, 0, 0,
  ])
  assert_true(op.apply(input) == expected)
  assert_true(@linear_algebra.prod(op.to_matrix(), input) == expected)
  let scaled = op.mult(@linear_algebra.QlArray::new(9, fill=2.0))
  assert_true(scaled.apply(input) == expected.mul_scalar(2.0))

  let diagonal_op = NinePointLinearOp::new(0, 1, mesher)
  for i in 0..<9 {
    diagonal_op.set_coefficient(4, i, 1.0)
  }
  let longer_multiplier = @linear_algebra.QlArray::new(10, fill=2.0)
  longer_multiplier[9] = 7.0
  let diagonal_matrix = diagonal_op.mult(longer_multiplier).to_matrix()
  for i in 0..<9 {
    assert_eq(diagonal_matrix.values.get((i, i)).unwrap_or(0.0), 2.0)
  }

  let copy = op.copy()
  copy.set_coefficient(1, 0, 0.0)
  assert_true(op.apply(input) == expected)
  op.assign(scaled)
  scaled.set_coefficient(1, 0, 0.0)
  assert_true(op.apply(input) == expected.mul_scalar(2.0))
}
