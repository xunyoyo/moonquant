///|
test "CIR solver transforms spot Greeks and follows both process handles" {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let cir = @process_core.CoxIngersollRossProcess::new(0.4, 0.1, level=0.06)
  let bs = solver_test_black_scholes_process(date, day_counter, 0.04, 0.2)
  let cir_handle = @observe.Handle::new(p => @observe.Observable::node(p))
  let bs_handle = @observe.Handle::new(p => @observe.Observable::node(p))
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([7, 5]),
    [(-0.5, 0.5), (0.02, 0.1)],
  )
  let payoff : TwoAssetSolverPayoff = { mesher, }
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    @models.FdmStepConditionComposite::new([], []),
    payoff,
    0.25,
    8,
    0,
  )
  let solver = @solvers.FdmCIRSolver::new(cir_handle, bs_handle, desc)
  let spot = 1.2
  let rate = 0.055
  let x = @math.ln(spot)
  let missing_cir = Ok(solver.valueAt(spot, rate)) catch { error => Err(error) }
  assert_true(missing_cir is Err(@base.QlError::Failure("empty handle")))
  cir_handle.link_to(Some(cir))
  let missing_bs = Ok(solver.valueAt(spot, rate)) catch { error => Err(error) }
  assert_true(missing_bs is Err(@base.QlError::Failure("empty handle")))
  bs_handle.link_to(Some(bs))

  let op : &@grid.FdmLinearOpComposite = @models.FdmCIROp::new(
    mesher, cir, bs, 1.0, 1.0,
  )
  let direct = @solvers.Fdm2DimSolver::new(
    desc,
    @solvers.FdmSchemeDesc::hundsdorfer(),
    op,
  )
  let value = solver.valueAt(spot, rate)
  let dx = direct.derivativeX(x, rate)
  assert_eq(value, direct.interpolateAt(x, rate))
  assert_eq(solver.thetaAt(spot, rate), direct.thetaAt(x, rate))
  assert_eq(solver.deltaAt(spot, rate), dx / spot)
  assert_eq(
    solver.gammaAt(spot, rate),
    (direct.derivativeXX(x, rate) - dx) / (spot * spot),
  )

  let other_cir = @process_core.CoxIngersollRossProcess::new(
    0.8,
    0.16,
    level=0.08,
  )
  cir_handle.link_to(Some(other_cir))
  let after_cir = solver.valueAt(spot, rate)
  assert_true((after_cir - value).abs() > 1.0e-6)
  bs_handle.link_to(
    Some(solver_test_black_scholes_process(date, day_counter, 0.04, 0.4)),
  )
  assert_true((solver.valueAt(spot, rate) - after_cir).abs() > 1.0e-6)
}
