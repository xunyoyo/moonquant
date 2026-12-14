// Ported from QuantLib v1.44 test-suite/fdmlinearop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2009, 2010, 2015 Klaus Spanderen

///|
fn fdm_linear_op_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(c => @observe.Observable::node(c))
  handle.link_to(Some(curve))
  handle
}

///|
test "Heston Hull-White decomposition, splitting, and correlation bounds" {
  let today = @time.Date::new(2004, 3, 28)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, 0.05, dc),
  )
  let dividend = @yield.FlatForward::with_rate(today, 0.02, dc)
  let heston = @heston.HestonProcess::new(
    risk_free,
    fdm_linear_op_yield_handle(dividend),
    @quotes.make_quote_handle(100.0),
    0.04,
    1.0,
    0.03,
    0.4,
    -0.6,
  )
  let hw = @rates.HullWhiteProcess::new(risk_free, 0.1, 0.02)
  let layout = @grid.FdmLinearOpLayout::new([3, 4, 3])
  let mesher = @grid.UniformGridMesher::new(layout, [
    (3.8, 5.0),
    (0.0, 0.12),
    (-0.1, 0.1),
  ])
  let invalid = Ok(@models.FdmHestonHullWhiteOp::new(mesher, heston, hw, 0.81)) catch {
    error => Err(error)
  }
  guard invalid
    is Err(
      @base.QlError::Requirement("correlation matrix has negative eigenvalues"),
    ) else {
    fail(
      "expected a non-positive-semidefinite correlation matrix to be rejected",
    )
  }
  let op = @models.FdmHestonHullWhiteOp::new(mesher, heston, hw, 0.8)
  op.set_time(0.25, 0.75)
  assert_eq(op.size(), 3)
  let values = mesher
    .locations(0)
    .mul_checked(mesher.locations(1).add_checked(mesher.locations(2)))
  let parts = op.to_matrix_decomp()
  assert_eq(parts.length(), 4)
  let mixed = op.apply_mixed(values)
  let variances = mesher.locations(1)
  let sparse_mixed = @linear_algebra.prod(parts[3], values)
  for i in 0..<values.length() {
    let expected = -0.6 * 0.4 * variances[i] + 0.8 * 0.02 * variances[i].sqrt()
    @testkit.assert_golden(mixed[i], expected, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(sparse_mixed[i], mixed[i], atol=1.0e-12, rtol=0.0)
  }
  let mut combined = sparse_mixed
  for direction in 0..<3 {
    let component = @linear_algebra.prod(parts[direction], values)
    combined = combined + component
    let applied = op.apply_direction(direction, values)
    let solved = op.solve_splitting(direction, values, -0.01)
    let residual = solved -
      op.apply_direction(direction, solved).mul_scalar(0.01) -
      values
    for i in 0..<values.length() {
      @testkit.assert_golden(component[i], applied[i], atol=1.0e-12, rtol=0.0)
      @testkit.assert_golden(residual[i], 0.0, atol=1.0e-12, rtol=0.0)
    }
  }
  let applied = op.apply(values)
  for i in 0..<values.length() {
    @testkit.assert_golden(combined[i], applied[i], atol=1.0e-12, rtol=0.0)
  }
  assert_true(
    op.preconditioner(values, -0.01) == op.solve_splitting(0, values, -0.01),
  )
  let invalid_apply = Ok(op.apply_direction(3, values)) catch {
    error => Err(error)
  }
  assert_true(
    invalid_apply is Err(@base.QlError::Failure("direction too large")),
  )
  let invalid_solve = Ok(op.solve_splitting(3, values, -0.01)) catch {
    error => Err(error)
  }
  assert_true(
    invalid_solve is Err(@base.QlError::Failure("direction too large")),
  )

  let hw_model = @onefactormodels.HullWhite::new(risk_free, a=0.1, sigma=0.02)
  let equity = @models.FdmHestonHullWhiteEquityPart::new(
    mesher, hw_model, dividend,
  )
  equity.set_time(0.25, 0.75)
  let map = equity.get_map()
  let original = map.apply(values)
  map.base().set_diag(0, 500.0)
  assert_true(equity.get_map().apply(values) == original)
}
