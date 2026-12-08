// Ported from QuantLib v1.44 test-suite/nthorderderivativeop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
fn derivative_matrix(
  direction : Int32,
  order : Int32,
  points : Int32,
  mesher : &@grid.FdmMesher,
) -> @linear_algebra.SparseMatrix raise @base.QlError {
  @grid.FdmLinearOp::to_matrix(
    @grid.NthOrderDerivativeOp::new(direction, order, points, mesher),
  )
}

///|
fn coefficient(
  matrix : @linear_algebra.SparseMatrix,
  row : Int32,
  column : Int32,
) -> Double {
  matrix.values.get((row, column)).unwrap_or(0.0)
}

///|
priv struct HestonGridSetup {
  alpha : Double
  density : Double
  cell_average : Bool
  midpoint : Bool
  points : Int32
  time_grid : Int32
  equity_grid : Int32
  variance_grid : Int32
  scheme : @fdm_solvers.FdmSchemeDesc
}

///|
priv struct HestonNthOrderOp {
  rows : Array[Array[(Int32, Double)]]
  preconditioner_op : @grid.TripleBandLinearOp
}

///|
fn derivative_rows(
  matrix : @linear_algebra.SparseMatrix,
) -> Array[Array[(Int32, Double)]] {
  let rows = Array::makei(matrix.rows, _ => [])
  for (row, column), value in matrix.values {
    rows[row].push((column, value))
  }
  for row in rows {
    row.sort_by((left, right) => left.0.compare(right.0))
  }
  rows
}

///|
fn HestonNthOrderOp::new(
  points : Int32,
  process : @heston.HestonProcess,
  mesher : @grid.FdmMesherComposite,
) -> HestonNthOrderOp raise {
  let layout = mesher.layout()
  let count = layout.size()
  let equity_count = layout.dim()[0]
  let variance = mesher.locations(1)
  let theta = process.theta()
  let sigma = process.sigma()
  let rho = process.rho()
  let kappa = process.kappa()
  let dx = derivative_matrix(0, 1, points, mesher) |> derivative_rows
  let dxx = derivative_matrix(0, 2, points, mesher) |> derivative_rows
  let dv = derivative_matrix(1, 1, points, mesher) |> derivative_rows
  let dvv = derivative_matrix(1, 2, points, mesher) |> derivative_rows
  let rows = Array::makei(count, row => {
    let v = variance[row]
    let x = row % equity_count
    let half_v = if x == 0 || x == equity_count - 1 { 0.0 } else { 0.5 * v }
    let coefficients : Map[Int32, Double] = {}
    let mixed : Map[Int32, Double] = {}
    for (column, weight) in dx[row] {
      coefficients[column] = (0.5 * theta - half_v) * weight
      for (target, variance_weight) in dv[column] {
        mixed[target] = weight * variance_weight
      }
    }
    for (column, weight) in dxx[row] {
      coefficients[column] = coefficients.get(column).unwrap_or(0.0) +
        half_v * weight
    }
    for (column, weight) in dv[row] {
      for (target, equity_weight) in dx[column] {
        mixed[target] = mixed.get(target).unwrap_or(0.0) +
          weight * equity_weight
      }
    }
    for column, weight in mixed {
      coefficients[column] = coefficients.get(column).unwrap_or(0.0) +
        0.5 * rho * sigma * (v * weight)
    }
    for (column, weight) in dvv[row] {
      coefficients[column] = coefficients.get(column).unwrap_or(0.0) +
        0.5 * sigma * sigma * (v * weight)
    }
    for (column, weight) in dv[row] {
      coefficients[column] = coefficients.get(column).unwrap_or(0.0) +
        kappa * ((theta - v) * weight)
    }
    let entries = coefficients.iter().collect()
    entries.sort_by((left, right) => left.0.compare(right.0))
    entries
  })
  let preconditioner_op = @grid.SecondDerivativeOp::new(0, mesher).mult(
    @linear_algebra.QlArray::new(count, fill=0.5 * theta),
  )
  { rows, preconditioner_op, }
}

///|
impl @grid.FdmLinearOp for HestonNthOrderOp with fn apply(self, values) {
  let result = @linear_algebra.QlArray::new(self.rows.length())
  for row, entries in self.rows {
    let mut value = 0.0
    for (column, weight) in entries {
      value += weight * values[column]
    }
    result[row] = value
  }
  result
}

///|
impl @grid.FdmLinearOpComposite for HestonNthOrderOp with fn size(_) {
  2
}

///|
impl @grid.FdmLinearOpComposite for HestonNthOrderOp with fn set_time(_, _, _) {
  ()
}

///|
impl @grid.FdmLinearOpComposite for HestonNthOrderOp with fn apply_mixed(_, _) {
  @base.ql_fail("operator splitting is not supported")
}

///|
impl @grid.FdmLinearOpComposite for HestonNthOrderOp with fn apply_direction(
  _,
  _,
  _,
) {
  @base.ql_fail("operator splitting is not supported")
}

///|
impl @grid.FdmLinearOpComposite for HestonNthOrderOp with fn solve_splitting(
  _,
  _,
  _,
  _,
) {
  @base.ql_fail("operator splitting is not supported")
}

///|
impl @grid.FdmLinearOpComposite for HestonNthOrderOp with fn preconditioner(
  self,
  values,
  dt,
) {
  self.preconditioner_op.solve_splitting(values, dt, b=1.0)
}

///|
fn heston_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn heston_price_report(
  setup : HestonGridSetup,
  strikes : Array[Double],
) -> @linear_algebra.QlArray raise {
  let today = @time.Date::new(2018, 5, 2)
  let maturity = @time.Date::new(2019, 5, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let term = day_counter.year_fraction(today, maturity)
  let risk_free = @yield.FlatForward::with_rate(today, 0.05, day_counter)
  let dividend = @yield.FlatForward::with_rate(today, 0.0, day_counter)
  let spot = 100.0
  let volatility = 0.2
  let v0 = volatility * volatility
  let process = @heston.HestonProcess::new(
    heston_curve_handle(risk_free),
    heston_curve_handle(dividend),
    @quotes.make_quote_handle(spot),
    v0,
    1.0,
    v0,
    0.2,
    -0.75,
  )
  let std_dev = volatility * term.sqrt()
  let discount = @yield.YieldTermStructure::discount(risk_free, maturity)
  let growth = @yield.YieldTermStructure::discount(dividend, maturity) /
    discount
  let log_spot = @core_math.ln(spot)
  let variance_shift = 0.5 * volatility * volatility * term
  let errors = @linear_algebra.QlArray::new(strikes.length())
  for index, strike in strikes {
    let special_point = @core_math.ln(strike / growth) + variance_shift
    let equity_mesher = @grid.Concentrating1dMesher::new(
      log_spot - setup.alpha * std_dev,
      log_spot + setup.alpha * std_dev,
      setup.equity_grid,
      c_point=special_point,
      density=setup.density,
    )
    let equity_grid = @grid.Fdm1dMesher::locations(equity_mesher).copy()
    if setup.midpoint {
      for i in 0..<(equity_grid.length() - 1) {
        if equity_grid[i] < special_point && equity_grid[i + 1] >= special_point {
          let offset = special_point -
            0.5 * (equity_grid[i + 1] - equity_grid[i]) -
            equity_grid[i]
          for j in 0..<equity_grid.length() {
            equity_grid[j] += offset
          }
          break
        }
      }
    }
    let variance_mesher = @fdm_models.FdmHestonVarianceMesher::new(
      setup.variance_grid,
      process,
      1.0,
    )
    let mesher = @grid.FdmMesherComposite::two(
      @grid.Predefined1dMesher::new(equity_grid),
      variance_mesher,
    )
    let grid = mesher.locations(0)
    let terminal_spots = grid
      .sub_scalar(variance_shift)
      .exp()
      .mul_scalar(growth)
    let layout = mesher.layout()
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, strike)
    let rhs = @linear_algebra.QlArray::new(layout.size())
    let point = layout.begin()
    while point != layout.end() {
      let row = point.index()
      let previous = layout.neighbourhood(point, 0, -1)
      let next = layout.neighbourhood(point, 0, 1)
      let x = point.coordinates()[0]
      rhs[row] = if x != 0 &&
        x != setup.equity_grid - 1 &&
        setup.cell_average &&
        (
          (terminal_spots[row] < strike && terminal_spots[next] >= strike) ||
          (terminal_spots[previous] < strike && terminal_spots[row] >= strike)
        ) {
        let lower = 0.5 * (grid[previous] + grid[row])
        let upper = 0.5 * (grid[next] + grid[row])
        @integrals.Integrator::call(
          @integrals.GaussLobattoIntegral::new(1000, 1.0e-12),
          location => {
            @valuation.Payoff::evaluate(
              payoff,
              @core_math.exp(location - variance_shift) * growth,
            )
          },
          lower,
          upper,
        ) /
        (upper - lower)
      } else {
        @valuation.Payoff::evaluate(payoff, terminal_spots[row])
      }
      point.next()
    }

    let op = HestonNthOrderOp::new(setup.points, process, mesher)
    let solver = @fdm_solvers.FdmBackwardSolver::new(op, [], setup.scheme)
    let rolled_back = @ref.Ref::new(rhs)
    solver.rollback(rolled_back, term, 0.0, setup.time_grid, 1)
    rolled_back.val.mul_scalar_assign(discount)
    let values = @linear_algebra.Matrix::from_iter(
      setup.variance_grid,
      setup.equity_grid,
      rolled_back.val.iter(),
    )
    let interpolation = @interpolations.BicubicSpline::new(
      equity_grid,
      @grid.Fdm1dMesher::locations(variance_mesher),
      values,
    )
    let fdm_price = interpolation.value(log_spot, v0)
    let engine = @vanilla_heston.AnalyticHestonEngine::new(
      @equity.HestonModel::new(process),
      integration_order=192,
    )
    errors[index] = engine.price_vanilla_payoff_at_date(payoff, maturity) -
      fdm_price
  }
  errors
}

///|
priv struct FdmMispricingCostFunction {
  setup : HestonGridSetup
  strikes : Array[Double]
}

///|
impl @optimization.CostFunction for FdmMispricingCostFunction with fn values(
  self,
  point,
) {
  let setup = { ..self.setup, alpha: point[0], density: point[1], }
  heston_price_report(setup, self.strikes) catch {
    _ => @linear_algebra.QlArray::new(2, fill=1000.0)
  }
}

///|
test "nthorderderivativeop.cpp::testHigherOrderHestonOptionPricing" {
  let strikes = [50.0, 75.0, 90.0, 100.0, 110.0, 125.0, 150.0, 200.0]
  let initial = {
    alpha: 3.87773,
    density: 0.043847,
    cell_average: true,
    midpoint: false,
    points: 5,
    time_grid: 21,
    equity_grid: 20,
    variance_grid: 11,
    scheme: @fdm_solvers.FdmSchemeDesc::crank_nicolson(),
  }
  let cost = FdmMispricingCostFunction::{ setup: initial, strikes, }
  let problem = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
    initial_value=@linear_algebra.QlArray::from_iter(
      [initial.alpha, initial.density].iter(),
    ),
  )
  ignore(
    @optimization.LevenbergMarquardt::new().minimize(
      problem,
      @optimization.EndCriteria::new(400, 40, 1.0e-4, 1.0e-4, 1.0e-4),
    ),
  )
  let calibrated = problem.current_value()
  let optimal = {
    ..initial,
    alpha: calibrated[0],
    density: calibrated[1],
    equity_grid: initial.equity_grid / 2,
  }
  let coarse = heston_price_report(optimal, strikes)
  let fine = heston_price_report(initial, strikes)
  let coarse_rms = (coarse.dot_product(coarse) / coarse.length().to_double()).sqrt()
  let fine_rms = (fine.dot_product(fine) / fine.length().to_double()).sqrt()
  let convergence = @core_math.ln(coarse_rms / fine_rms) * @base.M_LOG2E
  assert_true(
    convergence >= 3.6,
    msg="Expected order 4.0 (tolerance 0.4), measured \{convergence}",
  )
}

///|
fn heston_price_quality(h : Double) -> Double raise {
  let setup = {
    alpha: 5.50966,
    density: 0.0130581,
    cell_average: true,
    midpoint: false,
    points: 5,
    time_grid: 401,
    equity_grid: (1.0 / h).to_int(),
    variance_grid: 21,
    scheme: @fdm_solvers.FdmSchemeDesc::crank_nicolson(),
  }
  heston_price_report(setup, [100.0])[0].abs()
}

///|
test "nthorderderivativeop.cpp::testHigherOrderAndRichardsonExtrapolation" {
  let h = 1.0 / 25.0
  let n1 = heston_price_quality(h)
  let n3 = @solvers1d.RichardsonExtrapolation::new(
      heston_price_quality,
      h,
      order=4.0,
    )
    .evaluate_known_order(t=2.0)
    .abs()
  let convergence = @core_math.ln(n1 / n3) * @base.M_LOG2E
  assert_true(
    convergence >= 4.9,
    msg="Expected order 5.0 (tolerance 0.1), measured \{convergence}",
  )
}

///|
test "nthorderderivativeop.cpp::testSparseMatrixApply" {
  let sm = @linear_algebra.SparseMatrix::new(5, 7)
  assert_eq(sm.rows, 5)
  assert_eq(sm.columns, 7)
  sm.set(1, 3, 3.0)
  let x = @linear_algebra.QlArray::new(7, increment=1.0)
  let y = @linear_algebra.prod(sm, x)
  assert_true(@math.close_enough(y[0], 0.0))
  assert_true(@math.close_enough(y[1], 9.0))
  assert_true(@math.close_enough(y[2], 0.0))
  assert_true(@math.close_enough(y[3], 0.0))
  assert_true(@math.close_enough(y[4], 0.0))
}

///|
test "nthorderderivativeop.cpp::testFirstOrder2PointsApply" {
  let mesher = @grid.Uniform1dMesher::new(0.0, 1.0, 6)
  let composite = @grid.FdmMesherComposite::one(mesher)
  let op = @grid.NthOrderDerivativeOp::new(0, 1, 3, composite)
  let y = @grid.FdmLinearOp::apply(
    op,
    @linear_algebra.QlArray::new(6, increment=1.0),
  )
  for i in 0..<6 {
    assert_true(@math.close_enough(y[i], 5.0))
  }
}

///|
test "nthorderderivativeop.cpp::testFirstOrder3PointsOnUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Uniform1dMesher::new(0.0, 1.0, 6),
  )
  let m = derivative_matrix(0, 1, 3, mesher)
  let scale = 5.0
  assert_true(@math.close_enough(coefficient(m, 2, 1), -0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 2, 0), 0.0))
  assert_true(coefficient(m, 2, 2) < 42.0 * @base.QL_EPSILON)
  assert_true(@math.close_enough(coefficient(m, 2, 3), 0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 2, 4), 0.0))
  assert_true(@math.close_enough(coefficient(m, 2, 5), 0.0))
  assert_true(@math.close_enough(coefficient(m, 0, 0), -1.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 1), 2.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 2), -0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 3), 0.0))
  assert_true(@math.close_enough(coefficient(m, 0, 4), 0.0))
  assert_true(@math.close_enough(coefficient(m, 0, 5), 0.0))
  assert_true(@math.close_enough(coefficient(m, 5, 0), 0.0))
  assert_true(@math.close_enough(coefficient(m, 5, 1), 0.0))
  assert_true(@math.close_enough(coefficient(m, 5, 2), 0.0))
  assert_true(@math.close_enough(coefficient(m, 5, 3), 0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 4), -2.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 5), 1.5 * scale))
}

///|
test "nthorderderivativeop.cpp::testFirstOrder5PointsOnUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Uniform1dMesher::new(0.0, 2.0, 6),
  )
  let m = derivative_matrix(0, 1, 5, mesher)
  let scale = 2.5
  assert_true(@math.close_enough(coefficient(m, 2, 0), scale / 12.0))
  assert_true(@math.close_enough(coefficient(m, 2, 1), -2.0 / 3.0 * scale))
  assert_true(coefficient(m, 2, 2) < 42.0 * @base.QL_EPSILON)
  assert_true(@math.close_enough(coefficient(m, 2, 3), 2.0 / 3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 2, 4), -scale / 12.0))
  assert_true(@math.close_enough(coefficient(m, 2, 5), 0.0))
  assert_true(@math.close_enough(coefficient(m, 0, 0), -25.0 / 12.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 1), 4.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 2), -3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 3), 4.0 / 3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 4), -0.25 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 5), 0.0))
  assert_true(@math.close_enough(coefficient(m, 1, 0), -0.25 * scale))
  assert_true(@math.close_enough(coefficient(m, 1, 1), -5.0 / 6.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 1, 2), 3.0 / 2.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 1, 3), -0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 1, 4), 1.0 / 12.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 1, 5), 0.0))
  assert_true(@math.close_enough(coefficient(m, 4, 5), 0.25 * scale))
  assert_true(@math.close_enough(coefficient(m, 4, 4), 5.0 / 6.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 4, 3), -3.0 / 2.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 4, 2), 0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 4, 1), -1.0 / 12.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 4, 0), 0.0))
  assert_true(@math.close_enough(coefficient(m, 5, 1), 0.25 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 2), -4.0 / 3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 3), 3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 4), -4.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 5), 25.0 / 12.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 5, 0), 0.0))
}

///|
test "nthorderderivativeop.cpp::testFirstOrder2PointsOnUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Uniform1dMesher::new(0.0, 0.6, 4),
  )
  let m = derivative_matrix(0, 1, 2, mesher)
  let scale = 5.0
  assert_true(@math.close_enough(coefficient(m, 0, 0), -scale))
  assert_true(@math.close_enough(coefficient(m, 0, 1), scale))
  assert_true(@math.close_enough(coefficient(m, 0, 2), 0.0))
  assert_true(@math.close_enough(coefficient(m, 0, 3), 0.0))
  assert_true(@math.close_enough(coefficient(m, 1, 0), -scale))
  assert_true(@math.close_enough(coefficient(m, 1, 1), scale))
  assert_true(@math.close_enough(coefficient(m, 1, 2), 0.0))
  assert_true(@math.close_enough(coefficient(m, 1, 3), 0.0))
  assert_true(@math.close_enough(coefficient(m, 2, 0), 0.0))
  assert_true(@math.close_enough(coefficient(m, 2, 1), -scale))
  assert_true(@math.close_enough(coefficient(m, 2, 2), scale))
  assert_true(@math.close_enough(coefficient(m, 2, 3), 0.0))
  assert_true(@math.close_enough(coefficient(m, 3, 0), 0.0))
  assert_true(@math.close_enough(coefficient(m, 3, 1), 0.0))
  assert_true(@math.close_enough(coefficient(m, 3, 2), -scale))
  assert_true(@math.close_enough(coefficient(m, 3, 3), scale))
}

///|
test "nthorderderivativeop.cpp::testFirstOrder2PointsOn2DimUniformGrid" {
  let x_grid = 4
  let mesher = @grid.FdmMesherComposite::two(
    @grid.Uniform1dMesher::new(0.0, 1.0, x_grid),
    @grid.Uniform1dMesher::new(0.0, 0.4, 3),
  )
  let matrix = derivative_matrix(1, 1, 2, mesher)
  let layout = @grid.FdmMesher::layout(mesher)
  let iter = layout.begin()
  let end = layout.end()
  let ddx = 1.0 / 0.2
  while iter != end {
    let row = iter.index()
    let iy = iter.coordinates()[1]
    if iy == 0 {
      assert_true(@math.close_enough(coefficient(matrix, row, row), -ddx))
      assert_true(
        @math.close_enough(coefficient(matrix, row, row + x_grid), ddx),
      )
      assert_true(
        @math.close_enough(coefficient(matrix, row, row + 2 * x_grid), 0.0),
      )
    } else if iy == 1 {
      assert_true(
        @math.close_enough(coefficient(matrix, row, row - x_grid), -ddx),
      )
      assert_true(@math.close_enough(coefficient(matrix, row, row), ddx))
      assert_true(
        @math.close_enough(coefficient(matrix, row, row + 2 * x_grid), 0.0),
      )
    } else {
      assert_true(
        @math.close_enough(coefficient(matrix, row, row - 2 * x_grid), 0.0),
      )
      assert_true(
        @math.close_enough(coefficient(matrix, row, row - x_grid), -ddx),
      )
      assert_true(@math.close_enough(coefficient(matrix, row, row), ddx))
    }
    iter.next()
  }
}

///|
test "nthorderderivativeop.cpp::testFirstOrder4PointsOnUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Uniform1dMesher::new(0.0, 0.6, 4),
  )
  let m = derivative_matrix(0, 1, 4, mesher)
  let scale = 5.0
  assert_true(@math.close_enough(coefficient(m, 0, 0), -11.0 / 6.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 1), 3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 0, 2), -1.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 2, 3), scale / 3.0))
  assert_true(@math.close_enough(coefficient(m, 1, 0), -scale / 3.0))
  assert_true(@math.close_enough(coefficient(m, 1, 1), -0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 1, 2), scale))
  assert_true(@math.close_enough(coefficient(m, 1, 3), -scale / 6.0))
  assert_true(@math.close_enough(coefficient(m, 2, 0), scale / 6.0))
  assert_true(@math.close_enough(coefficient(m, 2, 1), -scale))
  assert_true(@math.close_enough(coefficient(m, 2, 2), 0.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 2, 3), scale / 3.0))
  assert_true(@math.close_enough(coefficient(m, 3, 0), -scale / 3.0))
  assert_true(@math.close_enough(coefficient(m, 3, 1), 1.5 * scale))
  assert_true(@math.close_enough(coefficient(m, 3, 2), -3.0 * scale))
  assert_true(@math.close_enough(coefficient(m, 3, 3), 11.0 / 6.0 * scale))
}

///|
test "nthorderderivativeop.cpp::testSecondOrder3PointsNonUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Predefined1dMesher::new([0.5, 1.0, 2.0, 4.0]),
  )
  let m = derivative_matrix(0, 2, 3, mesher)
  let expected = [
    [8.0 / 3.0, -4.0, 4.0 / 3.0, 0.0],
    [8.0 / 3.0, -4.0, 4.0 / 3.0, 0.0],
    [0.0, 2.0 / 3.0, -1.0, 1.0 / 3.0],
    [0.0, 2.0 / 3.0, -1.0, 1.0 / 3.0],
  ]
  for i in 0..<4 {
    for j in 0..<4 {
      assert_true(@math.close_enough(coefficient(m, i, j), expected[i][j]))
    }
  }
}

///|
test "nthorderderivativeop.cpp::testSecondOrder4PointsNonUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Predefined1dMesher::new([0.5, 1.0, 2.0, 4.0, 8.0]),
  )
  let m = derivative_matrix(0, 2, 4, mesher)
  let expected = [
    [88.0 / 21.0, -140.0 / 21.0, 56.0 / 21.0, -4.0 / 21.0, 0.0],
    [64.0 / 21.0, -98.0 / 21.0, 35.0 / 21.0, -1.0 / 21.0, 0.0],
    [16.0 / 21.0, -2.0 / 3.0, -1.0 / 3.0, 5.0 / 21.0, 0.0],
    [0.0, 4.0 / 21.0, -1.0 / 6.0, -1.0 / 12.0, 5.0 / 84.0],
    [0.0, -20.0 / 21.0, 11.0 / 6.0, -13.0 / 12.0, 17.0 / 84.0],
  ]
  for i in 0..<5 {
    for j in 0..<5 {
      assert_true(@math.close_enough(coefficient(m, i, j), expected[i][j]))
    }
  }
}

///|
test "nthorderderivativeop.cpp::testThirdOrder4PointsUniformGrid" {
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Uniform1dMesher::new(0.0, 0.6, 4),
  )
  let m = derivative_matrix(0, 3, 4, mesher)
  for i in 0..<4 {
    assert_true(@math.close_enough(coefficient(m, i, 0), -125.0))
    assert_true(@math.close_enough(coefficient(m, i, 1), 375.0))
    assert_true(@math.close_enough(coefficient(m, i, 2), -375.0))
    assert_true(@math.close_enough(coefficient(m, i, 3), 125.0))
  }
}

///|
test "nthorderderivativeop.cpp::testCompareFirstDerivativeOpNonUniformGrid" {
  let points = @linear_algebra.QlArray::new(7, increment=0.1).exp()
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Predefined1dMesher::new(points.iter().collect()),
  )
  let first = @grid.FirstDerivativeOp::new(0, mesher).to_matrix()
  let nth = derivative_matrix(0, 1, 3, mesher)
  for i in 1..<6 {
    for j in 0..<7 {
      assert_true(
        (coefficient(first, i, j) - coefficient(nth, i, j)).abs() < 1.0e-12,
      )
    }
  }
}

///|
test "nthorderderivativeop.cpp::testCompareFirstDerivativeOp2dUniformGrid" {
  let n = 5
  let m = 6
  let mesher = @grid.FdmMesherComposite::two(
    @grid.Uniform1dMesher::new(0.0, 0.6, n),
    @grid.Uniform1dMesher::new(0.0, 1.6, m),
  )
  let first = @grid.FirstDerivativeOp::new(0, mesher).to_matrix()
  let nth = derivative_matrix(0, 1, 3, mesher)
  for k in 0..<m {
    for i in 1..<(n - 1) {
      let row = k * n + i
      for j in 0..<(n * m) {
        assert_true(
          (coefficient(first, row, j) - coefficient(nth, row, j)).abs() <
          1.0e-12,
        )
      }
    }
  }
  let first = @grid.FirstDerivativeOp::new(1, mesher).to_matrix()
  let nth = derivative_matrix(1, 1, 3, mesher)
  for i in n..<(n * (m - 1)) {
    for j in 0..<(n * m) {
      assert_true(
        (coefficient(first, i, j) - coefficient(nth, i, j)).abs() < 1.0e-12,
      )
    }
  }
}

///|
test "nthorderderivativeop.cpp::testMixedSecondOrder9PointsOnUniformGrid" {
  let n = 5
  let axis = @grid.Uniform1dMesher::new(0.0, 0.6, n)
  let mesher = @grid.FdmMesherComposite::two(axis, axis)
  let dx = derivative_matrix(0, 1, 3, mesher)
  let dy = derivative_matrix(1, 1, 3, mesher)
  let mixed = @grid.SecondOrderMixedDerivativeOp::new(0, 1, mesher).to_matrix()
  for i in 1..<(n - 1) {
    for j in 1..<(n - 1) {
      let row = i * n + j
      for k in 1..<(n - 1) {
        for l in 1..<(n - 1) {
          let column = k * n + l
          let mut product = 0.0
          for q in 0..<(n * n) {
            product += coefficient(dx, row, q) * coefficient(dy, q, column)
          }
          assert_true(
            (coefficient(mixed, row, column) - product).abs() < 1.0e-12,
          )
        }
      }
    }
  }
}
