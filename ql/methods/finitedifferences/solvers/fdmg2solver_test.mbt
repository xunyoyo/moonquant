///|
struct G2UnitPayoff {}

///|
impl @models.FdmInnerValueCalculator for G2UnitPayoff with fn innerValue(
  _self,
  _iter,
  _t,
) raise {
  1.0
}

///|
impl @models.FdmInnerValueCalculator for G2UnitPayoff with fn avgInnerValue(
  _self,
  _iter,
  _t,
) raise {
  1.0
}

///|
test "G2 solver prices a zero-coupon bond after model and curve relinks" {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([19, 23]),
    [(-0.12, 0.12), (-0.18, 0.18)],
  )
  let maturity = 0.5
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    @models.FdmStepConditionComposite::new([], []),
    G2UnitPayoff::{ },
    maturity,
    32,
    0,
  )
  let handle = @observe.Handle::new(g2 => @observe.Observable::node(g2))
  let solver = @solvers.FdmG2Solver::new(handle, desc)
  let x = -0.018
  let y = 0.037
  let empty = Ok(solver.valueAt(x, y)) catch { error => Err(error) }
  assert_true(empty is Err(@base.QlError::Failure("empty handle")))
  for rate in [0.04, 0.08] {
    let curve = solver_test_flat_curve(date, day_counter, rate)
    let model = @twofactormodels.G2::new(
      curve,
      a=0.12,
      sigma=0.02,
      b=0.35,
      eta=0.015,
    )
    handle.link_to(Some(model))
    @testkit.assert_golden(
      solver.valueAt(x, y),
      model.discount_bond_xy(0.0, maturity, x, y),
      atol=2.0e-5,
      rtol=0.0,
    )
    curve.link_to(
      Some(@yield.FlatForward::with_rate(date, rate + 0.01, day_counter)),
    )
    @testkit.assert_golden(
      solver.valueAt(x, y),
      model.discount_bond_xy(0.0, maturity, x, y),
      atol=2.0e-5,
      rtol=0.0,
    )
  }
}
