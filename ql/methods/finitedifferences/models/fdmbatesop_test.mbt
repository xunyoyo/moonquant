// Supplemental tests for the Bates finite-difference operator.

///|
fn bates_test_process(
  lambda : Double,
) -> @heston.BatesProcess raise @base.QlError {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(ts => {
      @observe.Observable::node(ts)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(ts => {
      @observe.Observable::node(ts)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(date, 0.04, day_counter)),
  )
  dividend.link_to(Some(@yield.FlatForward::with_rate(date, 0.01, day_counter)))
  @heston.BatesProcess::new(
    risk_free,
    dividend,
    @quotes.make_quote_handle(100.0),
    0.04,
    1.0,
    0.04,
    0.2,
    0.0,
    lambda,
    0.75,
    0.5,
  )
}

///|
fn bates_test_mesher() -> @grid.UniformGridMesher raise @base.QlError {
  @grid.UniformGridMesher::new(@grid.FdmLinearOpLayout::new([3, 3]), [
    (0.0, 2.0),
    (0.04, 0.16),
  ])
}

///|
test "Bates applies Gaussian jumps to each variance row and preserves boundary order" {
  let mesher = bates_test_mesher()
  let lambda = 0.2
  let process = bates_test_process(lambda)
  let boundaries : @grid.FdmBoundaryConditionSet = [
    @grid.FdmDirichletBoundary::new(mesher, 8.0, 0, @legacy.Upper),
    @grid.FdmDirichletBoundary::new(mesher, 9.0, 0, @legacy.Upper),
  ]
  let op : &@grid.FdmLinearOpComposite = @models.FdmBatesOp::new(
    mesher, process, boundaries, 2,
  )
  let unbounded = @models.FdmBatesOp::new(mesher, process, [], 2)
  op.set_time(0.25, 0.5)
  unbounded.set_time(0.25, 0.5)
  assert_eq(op.size(), 2)
  let x = mesher.locations(0)
  let v = mesher.locations(1)
  let r = x.add_checked(v.mul_scalar(10.0))
  let mixed = op.apply_mixed(r)
  let unbounded_mixed = unbounded.apply_mixed(r)
  let full = @grid.FdmLinearOp::apply(op, r)
  let equity = op.apply_direction(0, r)
  let variance = op.apply_direction(1, r)
  // The two Hermite nodes produce shifts of 0.25 and 1.25 with equal weight.
  for i in 0..<r.length() {
    let low_shift = if x[i] + 0.25 > 2.0 { 9.0 } else { r[i] + 0.25 }
    let high_shift = if x[i] + 1.25 > 2.0 { 9.0 } else { r[i] + 1.25 }
    let expected_jump = lambda * (0.5 * (low_shift + high_shift) - r[i])
    assert_true((mixed[i] - expected_jump).abs() < 1.0e-12)
    assert_true((unbounded_mixed[i] - lambda * 0.75).abs() < 1.0e-12)
    assert_true((full[i] - equity[i] - variance[i] - mixed[i]).abs() < 1.0e-12)
  }
  let jump_mean = @math.exp(0.75 + 0.5 * 0.5 * 0.5) - 1.0
  let equity_center = 0.04 -
    0.01 -
    lambda * jump_mean -
    0.5 * v[4] -
    0.5 * 0.04 * r[4]
  assert_true((equity[4] - equity_center).abs() < 1.0e-12)
}

///|
test "Bates rejects unsupported boundaries during integration" {
  let mesher = bates_test_mesher()
  let boundary = @grid.FdmTimeDepDirichletBoundary::new(
    mesher,
    _ => 9.0,
    0,
    @legacy.Upper,
  )
  let op : &@grid.FdmLinearOpComposite = @models.FdmBatesOp::new(
    mesher,
    bates_test_process(0.0),
    [boundary],
    2,
  )
  op.set_time(0.25, 0.5)
  let r = @linear_algebra.QlArray::new(9, fill=1.0)
  let apply = Ok(@grid.FdmLinearOp::apply(op, r)) catch { error => Err(error) }
  let mixed = Ok(op.apply_mixed(r)) catch { error => Err(error) }
  for result in [apply, mixed] {
    assert_true(
      result
      is Err(
        @base.QlError::Requirement(
          "FdmBatesOp can only deal with Dirichlet boundary conditions.",
        ),
      ),
    )
  }
  let matrix = Ok(@grid.FdmLinearOp::to_matrix_decomp(op)) catch {
    error => Err(error)
  }
  assert_true(matrix is Err(@base.QlError::Failure("not implemented")))
}
