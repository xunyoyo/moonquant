// Supplemental tests for the Hull-White finite-difference operator.

///|
test "Hull-White averages endpoint short rates and splits along the configured axis" {
  let reference = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(yield_curve => {
      @observe.Observable::node(yield_curve)
    },
  )
  curve.link_to(
    Some(@yield.FlatForward::with_rate(reference, 0.04, day_counter)),
  )
  let a = 0.3
  let sigma = 0.1
  let model = @onefactormodels.HullWhite::new(curve, a~, sigma~)
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([2, 3]),
    [(0.0, 1.0), (-0.1, 0.1)],
  )
  let op : &@grid.FdmLinearOpComposite = @models.FdmHullWhiteOp::new(
    mesher, model, 1,
  )
  let t1 = 0.25
  let t2 = 0.9
  op.set_time(t1, t2)
  let shift1 = sigma * (1.0 - @math.exp(-a * t1)) / a
  let shift2 = sigma * (1.0 - @math.exp(-a * t2)) / a
  let phi = 0.04 + 0.25 * (shift1 * shift1 + shift2 * shift2)
  let x = mesher.locations(1)
  let ones = @linear_algebra.QlArray::new(6, fill=1.0)
  let zero = @linear_algebra.QlArray::new(6)
  let discounted = @grid.FdmLinearOp::apply(op, ones)
  let drift = @grid.FdmLinearOp::apply(op, x)
  for i in 0..<6 {
    assert_true((discounted[i] + x[i] + phi).abs() < 1.0e-12)
    assert_true((drift[i] + (a + x[i] + phi) * x[i]).abs() < 1.0e-12)
  }
  let quadratic = x.mul_checked(x)
  let diffused = @grid.FdmLinearOp::apply(op, quadratic)
  assert_true((diffused[2] - sigma * sigma).abs() < 1.0e-12)
  assert_eq(op.size(), 1)
  assert_true(op.apply_mixed(x) == zero)
  assert_true(op.apply_direction(0, x) == zero)
  assert_true(op.solve_splitting(0, x, -0.1) == zero)
  assert_true(op.apply_direction(1, quadratic) == diffused)
  let decomp = @grid.FdmLinearOp::to_matrix_decomp(op)
  assert_eq(decomp.length(), 1)
  let sparse = @linear_algebra.prod(decomp[0], quadratic)
  let solution = op.solve_splitting(1, quadratic, -0.1)
  let residual = solution -
    op.apply_direction(1, solution).mul_scalar(0.1) -
    quadratic
  for i in 0..<6 {
    assert_true((sparse[i] - diffused[i]).abs() < 1.0e-12)
    assert_true(residual[i].abs() < 1.0e-12)
  }
  assert_true(op.preconditioner(quadratic, -0.1) == solution)
}
