// Supplemental tests for the G2 finite-difference operator.

///|
test "G2 splits discounting across configured directions and applies the mixed derivative" {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(ts => {
      @observe.Observable::node(ts)
    },
  )
  let rate = 0.04
  curve.link_to(Some(@yield.FlatForward::with_rate(date, rate, day_counter)))
  let sigma = 0.02
  let eta = 0.03
  let rho = -0.5
  let model = @twofactormodels.G2::new(curve, sigma~, eta~, rho~)
  let layout = @grid.FdmLinearOpLayout::new([3, 3])
  let mesher = @grid.UniformGridMesher::new(layout, [(-0.2, 0.2), (-0.1, 0.1)])
  let op : &@grid.FdmLinearOpComposite = @models.FdmG2Op::new(
    mesher, model, 1, 0,
  )
  op.set_time(0.0, 0.0)
  assert_eq(op.size(), 2)

  let x = mesher.locations(1)
  let y = mesher.locations(0)
  let ones = @linear_algebra.QlArray::new(layout.size(), fill=1.0)
  let xy = x.mul_checked(y)
  let mixed = op.apply_mixed(xy)
  let full = @grid.FdmLinearOp::apply(op, xy)
  let decomp = @grid.FdmLinearOp::to_matrix_decomp(op)
  assert_eq(decomp.length(), 3)
  let sparse_sum = @linear_algebra.prod(decomp[0], xy) +
    @linear_algebra.prod(decomp[1], xy) +
    @linear_algebra.prod(decomp[2], xy)
  assert_true(
    op.apply_direction(2, xy) == @linear_algebra.QlArray::new(layout.size()),
  )
  let step = -0.1
  assert_true(
    op.solve_splitting(2, xy, step) ==
    @linear_algebra.QlArray::new(layout.size()),
  )
  assert_true(op.preconditioner(xy, step) == op.solve_splitting(1, xy, step))
  for direction in [1, 0] {
    let discount = op.apply_direction(direction, ones)
    let solution = op.solve_splitting(direction, xy, step)
    let residual = solution +
      op.apply_direction(direction, solution).mul_scalar(step) -
      xy
    for i in 0..<layout.size() {
      assert_true((discount[i] + 0.5 * (x[i] + y[i] + rate)).abs() < 1.0e-11)
      assert_true(residual[i].abs() < 1.0e-12)
    }
  }
  for i in 0..<layout.size() {
    assert_true((mixed[i] - rho * sigma * eta).abs() < 1.0e-12)
    assert_true((full[i] - sparse_sum[i]).abs() < 1.0e-12)
  }
}
