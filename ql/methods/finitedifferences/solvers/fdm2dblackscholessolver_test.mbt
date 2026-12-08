///|
fn solver_test_black_scholes_process(
  date : @time.Date,
  day_counter : @time.DayCounter,
  rate : Double,
  volatility : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let dividend = solver_test_flat_curve(date, day_counter, 0.01)
  let risk_free = solver_test_flat_curve(date, day_counter, rate)
  let vol = @observe.Handle::new(term_structure => {
    @observe.Observable::node(term_structure)
  })
  let term_structure : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    date,
    @time.Calendar::new(),
    volatility,
    day_counter,
  )
  vol.link_to(Some(term_structure))
  let local_vol = @observe.Handle::new(surface => {
    @observe.Observable::node(surface)
  })
  let surface : &@equityfx.LocalVolTermStructure = @equityfx.LocalConstantVol::new(
    date,
    0.8 * volatility,
    day_counter,
  )
  local_vol.link_to(Some(surface))
  @equity.GeneralizedBlackScholesProcess::with_local_volatility(
    @quotes.make_quote_handle(1.0),
    dividend,
    risk_free,
    vol,
    local_vol,
  )
}

///|
struct TwoAssetSolverPayoff {
  mesher : @grid.UniformGridMesher
}

///|
impl @models.FdmInnerValueCalculator for TwoAssetSolverPayoff with fn innerValue(
  self,
  iter,
  _t,
) raise {
  let x = self.mesher.location(iter, 0)
  let y = self.mesher.location(iter, 1)
  x * x + y * y * 2.0 + x * y
}

///|
impl @models.FdmInnerValueCalculator for TwoAssetSolverPayoff with fn avgInnerValue(
  self,
  iter,
  t,
) raise {
  @models.FdmInnerValueCalculator::innerValue(self, iter, t)
}

///|
test "2D Black-Scholes solver transforms Greeks to spot and follows both handles" {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let px = solver_test_black_scholes_process(date, day_counter, 0.04, 0.2)
  let py = solver_test_black_scholes_process(date, day_counter, 0.05, 0.3)
  let p1 = @observe.Handle::new(p => @observe.Observable::node(p))
  let p2 = @observe.Handle::new(p => @observe.Observable::node(p))
  p1.link_to(Some(px))
  p2.link_to(Some(py))
  let mesher = @grid.UniformGridMesher::new(
    @grid.FdmLinearOpLayout::new([5, 7]),
    [(-0.5, 0.5), (-0.9, 0.9)],
  )
  let payoff : TwoAssetSolverPayoff = { mesher, }
  let maturity = 0.4
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    @models.FdmStepConditionComposite::new([], []),
    payoff,
    maturity,
    8,
    0,
  )
  let correlation = -0.35
  let solver = @solvers.Fdm2dBlackScholesSolver::new(
    p1,
    p2,
    correlation,
    desc,
    local_vol=true,
  )
  let u = 1.2
  let v = 0.8
  let x = @math.ln(u)
  let y = @math.ln(v)
  let op : &@grid.FdmLinearOpComposite = @models.Fdm2dBlackScholesOp::new(
    mesher,
    px,
    py,
    correlation,
    maturity,
    local_vol=true,
  )
  let direct = @solvers.Fdm2DimSolver::new(
    desc,
    @solvers.FdmSchemeDesc::hundsdorfer(),
    op,
  )
  let original = solver.valueAt(u, v)
  assert_eq(original, direct.interpolateAt(x, y))
  assert_eq(solver.thetaAt(u, v), direct.thetaAt(x, y))
  let dx = direct.derivativeX(x, y)
  let dy = direct.derivativeY(x, y)
  assert_eq(solver.deltaXat(u, v), dx / u)
  assert_eq(solver.deltaYat(u, v), dy / v)
  assert_eq(solver.gammaXat(u, v), (direct.derivativeXX(x, y) - dx) / (u * u))
  assert_eq(solver.gammaYat(u, v), (direct.derivativeYY(x, y) - dy) / (v * v))
  assert_eq(solver.gammaXYat(u, v), direct.derivativeXY(x, y) / (u * v))
  p1.link_to(
    Some(solver_test_black_scholes_process(date, day_counter, 0.04, 0.4)),
  )
  let after_p1 = solver.valueAt(u, v)
  assert_true((after_p1 - original).abs() > 1.0e-4)
  p2.link_to(
    Some(solver_test_black_scholes_process(date, day_counter, 0.05, 0.5)),
  )
  assert_true((solver.valueAt(u, v) - after_p1).abs() > 1.0e-4)
}
