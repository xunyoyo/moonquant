///|
test "Extended OU updates drift at the midpoint and splits only its own direction" {
  let axis = @grid.Uniform1dMesher::new(0.0, 2.0, 3)
  let mesher = @grid.FdmMesherComposite::two(axis, axis)
  let process = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
    0.5,
    0.5,
    0.0,
    t => {
      if t == 1.5 {
        @base.ql_fail("mean level unavailable")
      } else {
        1.0 + t
      }
    },
  )
  let curve = @yield.FlatForward::with_rate(
    @time.Date::new(2026, 1, 1),
    0.125,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let op : &@grid.FdmLinearOpComposite = @finitedifferences.FdmExtendedOrnsteinUhlenbeckOp::new(
    mesher,
    process,
    curve,
    [],
    direction=1,
  )
  let x = mesher.locations(1)
  let values = x.mul_checked(x)
  let zero = @linear_algebra.QlArray::new(values.length())
  assert_eq(op.size(), 2)
  assert_true(@grid.FdmLinearOp::apply(op, values) == zero)
  op.set_time(0.25, 0.75)
  let applied = @grid.FdmLinearOp::apply(op, values)
  // At x=1, L(x²) = 0.25 + 2*0.5*(1.5 - 1) - 0.125.
  assert_true((applied[4] - 0.625).abs() < 1.0e-13)
  assert_true(op.apply_direction(1, values) == applied)
  assert_true(op.apply_direction(0, values) == zero)
  assert_true(op.apply_mixed(values) == zero)

  let matrices = @grid.FdmLinearOp::to_matrix_decomp(op)
  assert_eq(matrices.length(), 1)
  let product = @linear_algebra.prod(matrices[0], values)
  assert_true(product.sub_checked(applied).norm2() < 1.0e-13)

  let dt = -0.125
  let solution = op.solve_splitting(1, values, dt)
  assert_true(op.preconditioner(values, dt) == solution)
  let residual = solution
    .add_checked(@grid.FdmLinearOp::apply(op, solution).mul_scalar(dt))
    .sub_checked(values)
  assert_true(residual.norm2() < 1.0e-13)
  let unchanged = op.solve_splitting(0, values, dt)
  assert_true(unchanged == values)
  unchanged[0] = 42.0
  assert_eq(values[0], 0.0)

  op.set_time(0.75, 1.25)
  let refreshed = @grid.FdmLinearOp::apply(op, values)
  assert_true((refreshed[4] - 1.125).abs() < 1.0e-13)
  let update = Ok(op.set_time(1.25, 1.75)) catch { err => Err(err) }
  assert_true(update is Err(@base.QlError::Failure("mean level unavailable")))
  assert_true(@grid.FdmLinearOp::apply(op, values) == refreshed)
}
