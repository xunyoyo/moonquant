///|
struct BatesSolverPayoff {
  mesher : @grid.UniformGridMesher
}

///|
impl @models.FdmInnerValueCalculator for BatesSolverPayoff with fn innerValue(
  self,
  iter,
  _t,
) raise {
  let x = self.mesher.location(iter, 0)
  let v = self.mesher.location(iter, 1)
  x * x + x * v + v
}

///|
impl @models.FdmInnerValueCalculator for BatesSolverPayoff with fn avgInnerValue(
  self,
  iter,
  t,
) raise {
  @models.FdmInnerValueCalculator::innerValue(self, iter, t)
}

///|
test "Bates solver transforms Greeks and recalculates after handle changes" {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free = solver_test_flat_curve(date, day_counter, 0.04)
  let dividends = solver_test_flat_curve(date, day_counter, 0.01)
  let spot = @quotes.make_quote_handle(1.0)
  let process = @observe.Handle::new((p : @heston_hybrid.BatesProcess) => {
    // BatesProcess forwards its observable node to its Heston process.
    @observe.Observable::node(p.heston)
  })
  let quanto = @observe.Handle::new(q => @observe.Observable::node(q))
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([7, 5]),
    [(-0.5, 0.5), (0.02, 0.10)],
  )
  let payoff : BatesSolverPayoff = { mesher, }
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    @models.FdmStepConditionComposite::new([], []),
    payoff,
    0.25,
    8,
    0,
  )
  let solver = @solvers.FdmBatesSolver::new(
    process,
    desc,
    quanto_helper=Some(quanto),
  )
  let s = 1.2
  let v = 0.055
  let x = @math.ln(s)
  let empty = Ok(solver.valueAt(s, v)) catch { error => Err(error) }
  assert_true(empty is Err(@base.QlError::Failure("empty handle")))
  let bates = @heston_hybrid.BatesProcess::new(
    risk_free, dividends, spot, 0.04, 1.0, 0.04, 0.2, -0.3, 0.25, -0.12, 0.2,
  )
  process.link_to(Some(bates))
  let op : &@grid.FdmLinearOpComposite = @models.FdmBatesOp::new(
    mesher,
    bates,
    [],
    12,
  )
  let direct = @solvers.Fdm2DimSolver::new(
    desc,
    @solvers.FdmSchemeDesc::hundsdorfer(),
    op,
  )
  let unadjusted = solver.valueAt(s, v)
  let dx = direct.derivativeX(x, v)
  assert_eq(unadjusted, direct.interpolateAt(x, v))
  assert_eq(solver.deltaAt(s, v), dx / s)
  assert_eq(solver.gammaAt(s, v), (direct.derivativeXX(x, v) - dx) / (s * s))
  assert_eq(solver.thetaAt(s, v), direct.thetaAt(x, v))

  let foreign = solver_test_flat_curve(date, day_counter, 0.02)
  let fx_vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    date,
    @time.Calendar::new(),
    0.15,
    day_counter,
  )
  let helper = @models.FdmQuantoHelper::new(
    risk_free.get(),
    foreign.get(),
    fx_vol,
    0.35,
    1.0,
  )
  quanto.link_to(Some(helper))
  let quanto_op : &@grid.FdmLinearOpComposite = @models.FdmBatesOp::new(
    mesher,
    bates,
    [],
    12,
    quanto_helper=Some(helper),
  )
  let adjusted = @solvers.Fdm2DimSolver::new(
    desc,
    @solvers.FdmSchemeDesc::hundsdorfer(),
    quanto_op,
  )
  assert_true((solver.valueAt(s, v) - unadjusted).abs() > 1.0e-6)
  assert_eq(solver.valueAt(s, v), adjusted.interpolateAt(x, v))
  quanto.reset()
  assert_eq(solver.valueAt(s, v), unadjusted)

  let relinked = @heston_hybrid.BatesProcess::new(
    risk_free, dividends, spot, 0.04, 1.0, 0.04, 0.2, -0.3, 0.5, -0.12, 0.2,
  )
  process.link_to(Some(relinked))
  assert_true((solver.valueAt(s, v) - unadjusted).abs() > 1.0e-6)
}
