// Supplemental tests for the CIR finite-difference operator.

///|
test "CIR operator preserves directional and mixed coefficients" {
  let reference = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let equity = fdm_2d_test_process(reference, day_counter, 0.03, 0.2)
  let cir = @process_core.CoxIngersollRossProcess::new(
    0.4,
    0.1,
    x0=0.05,
    level=0.06,
  )
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([3, 3]),
    [(-1.0, 1.0), (0.02, 0.08)],
  )
  let op : &@grid.FdmLinearOpComposite = @models.FdmCIROp::new(
    mesher, cir, equity, 0.5, 1.0,
  )
  op.set_time(0.25, 0.75)
  assert_eq(op.size(), 2)
  let x = mesher.locations(0)
  let rates = mesher.locations(1)
  let rates_squared = rates.mul_checked(rates)
  let product = x.mul_checked(rates)
  let equity_values = op.apply_direction(0, x)
  let rates_values = op.apply_direction(1, rates_squared)
  let mixed_values = op.apply_mixed(product)
  assert_true((equity_values[4] - 0.02).abs() < 1.0e-12)
  assert_true((rates_values[4] - 0.0013375).abs() < 1.0e-12)
  assert_true((mixed_values[4] - 0.02).abs() < 1.0e-12)

  let matrices = @grid.FdmLinearOp::to_matrix_decomp(op)
  assert_eq(matrices.length(), 3)
  let from_matrices = @linear_algebra.prod(matrices[1], product) +
    @linear_algebra.prod(matrices[0], product) +
    @linear_algebra.prod(matrices[2], product)
  let applied = @grid.FdmLinearOp::apply(op, product)
  for i in 0..<product.length() {
    assert_true((applied[i] - from_matrices[i]).abs() < 1.0e-12)
  }
  let equity_solution = op.solve_splitting(0, product, -0.1)
  let rates_solution = op.solve_splitting(1, equity_solution, -0.1)
  assert_true(op.preconditioner(product, -0.1) == rates_solution)
  let bad_direction = Ok(op.apply_direction(2, product)) catch {
    error => Err(error)
  }
  assert_true(
    bad_direction is Err(@base.QlError::Failure("direction too large")),
  )
}

///|
test "CIR equity constructors accept Black-Scholes-Merton processes" {
  let reference = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let generalized = fdm_2d_test_process(reference, day_counter, 0.03, 0.2)
  let merton = @equity.BlackScholesMertonProcess::new(
    generalized.state_variable(),
    generalized.dividend_yield(),
    generalized.risk_free_rate(),
    generalized.black_volatility(),
  )
  let cir = @process_core.CoxIngersollRossProcess::new(0.4, 0.1, level=0.06)
  let mesher = fdm_2d_test_mesher()
  let op = @models.FdmCIROp::new(mesher, cir, merton, 0.5, 1.0)
  let reference_op = @models.FdmCIROp::new(mesher, cir, generalized, 0.5, 1.0)
  let equity = @models.FdmCIREquityPart::new(mesher, merton, 1.0)
  let mixed = @models.FdmCIRMixedPart::new(mesher, cir, merton, 0.5, 1.0)
  op.set_time(0.25, 0.75)
  reference_op.set_time(0.25, 0.75)
  equity.set_time(0.25, 0.75)
  mixed.set_time(0.25, 0.75)
  let values = mesher.locations(0).mul_checked(mesher.locations(1))
  assert_true(op.apply(values) == reference_op.apply(values))
  assert_true(equity.get_map().apply(values) == op.apply_direction(0, values))
  assert_true(mixed.get_map().apply(values) == op.apply_mixed(values))
}
