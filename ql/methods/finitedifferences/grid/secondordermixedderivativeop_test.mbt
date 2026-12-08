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
  assert_eq(operator.apply(values)[5].abs() < 1.0e-12, true)

  let scaled = operator.mult(@linear_algebra.QlArray::new(9, fill=1.0))
  assert_eq(scaled.apply(values)[5].abs() < 1.0e-12, true)
  assert_eq(
    @linear_algebra.prod(operator.to_matrix(), values)[5].abs() < 1.0e-12,
    true,
  )

  let copied = operator.copy()
  assert_eq(copied.apply(values)[5].abs() < 1.0e-12, true)

  let assigned = SecondOrderMixedDerivativeOp::new(0, 1, mesher as &FdmMesher)
  assigned.assign(operator)
  assert_eq(assigned.apply(values)[5].abs() < 1.0e-12, true)

  let swapped = SecondOrderMixedDerivativeOp::new(0, 1, mesher as &FdmMesher)
  swapped.swap(operator)
  assert_eq(swapped.apply(values)[5].abs() < 1.0e-12, true)

  let linear_op = swapped as &FdmLinearOp
  assert_eq(FdmLinearOp::apply(linear_op, values)[5].abs() < 1.0e-12, true)
  assert_eq(
    @linear_algebra.prod(FdmLinearOp::to_matrix(linear_op), values)[5].abs() <
    1.0e-12,
    true,
  )
}

///|
test "second order mixed derivative maps all stencil slots on uniform and nonuniform grids" {
  let uniform_x = Predefined1dMesher::new([0.0, 1.0, 2.0])
  let uniform_y = Predefined1dMesher::new([-1.0, 0.0, 1.0])
  let uniform = FdmMesherComposite::two(
    uniform_x as &Fdm1dMesher,
    uniform_y as &Fdm1dMesher,
  )
  let nonuniform_x = Predefined1dMesher::new([0.0, 0.4, 2.0])
  let nonuniform_y = Predefined1dMesher::new([-2.0, -0.5, 1.0])
  let nonuniform = FdmMesherComposite::two(
    nonuniform_x as &Fdm1dMesher,
    nonuniform_y as &Fdm1dMesher,
  )

  let uniform_xy = uniform.locations(0).mul_checked(uniform.locations(1))
  let uniform_result = SecondOrderMixedDerivativeOp::new(
    0,
    1,
    uniform as &FdmMesher,
  ).apply(uniform_xy)
  for i in 0..<9 {
    assert_true((uniform_result[i] - 1.0).abs() < 1.0e-12)
  }

  let nonuniform_xy = nonuniform
    .locations(0)
    .mul_checked(nonuniform.locations(1))
  let nonuniform_result = SecondOrderMixedDerivativeOp::new(
    0,
    1,
    nonuniform as &FdmMesher,
  ).apply(nonuniform_xy)
  for i in 0..<9 {
    assert_true((nonuniform_result[i] - 1.0).abs() < 1.0e-12)
  }
}

///|
test "second order mixed derivative matches the asymmetric x squared y function inside the grid" {
  let x_mesher = Predefined1dMesher::new([0.0, 0.4, 2.0])
  let y_mesher = Predefined1dMesher::new([-2.0, -0.5, 1.0])
  let mesher = FdmMesherComposite::two(
    x_mesher as &Fdm1dMesher,
    y_mesher as &Fdm1dMesher,
  )
  let x = mesher.locations(0)
  let values = x.pow(2.0).mul_checked(mesher.locations(1))
  let result = SecondOrderMixedDerivativeOp::new(0, 1, mesher as &FdmMesher).apply(
    values,
  )
  assert_true((result[4] - 2.0 * x[4]).abs() < 1.0e-12)
}
