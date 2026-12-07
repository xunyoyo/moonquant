// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/secondordermixedderivativeop.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/secondordermixedderivativeop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
test "second order mixed derivative vanishes for x on the upper d0 side" {
  let x_mesher = Predefined1dMesher::new([0.0, 1.0, 2.0])
  let y_mesher = Predefined1dMesher::new([0.0, 1.0, 3.0])
  let mesher = FdmMesherComposite::two(
    x_mesher as &Fdm1dMesher,
    y_mesher as &Fdm1dMesher,
  )
  let values = @linear_algebra.QlArray::from_iter(
    [0.0, 1.0, 2.0, 0.0, 1.0, 2.0, 0.0, 1.0, 2.0].iter(),
  )
  let operator = SecondOrderMixedDerivativeOp::new(0, 1, mesher as &FdmMesher)
  assert_eq(operator.apply(values)[5], 0.0)

  let scaled = operator.mult(@linear_algebra.QlArray::new(9, fill=1.0))
  assert_eq(scaled.apply(values)[5], 0.0)
  assert_eq(@linear_algebra.prod(operator.to_matrix(), values)[5], 0.0)

  let copied = operator.copy()
  assert_eq(copied.apply(values)[5], 0.0)

  let assigned = SecondOrderMixedDerivativeOp::new(0, 1, mesher as &FdmMesher)
  assigned.assign(operator)
  assert_eq(assigned.apply(values)[5], 0.0)

  let swapped = SecondOrderMixedDerivativeOp::new(0, 1, mesher as &FdmMesher)
  swapped.swap(operator)
  assert_eq(swapped.apply(values)[5], 0.0)

  let linear_op = swapped as &FdmLinearOp
  assert_eq(FdmLinearOp::apply(linear_op, values)[5], 0.0)
  assert_eq(
    @linear_algebra.prod(FdmLinearOp::to_matrix(linear_op), values)[5],
    0.0,
  )
}
