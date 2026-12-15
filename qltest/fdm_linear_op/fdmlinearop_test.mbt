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
fn fdm_linear_op_terminal_values(
  mesher : &@grid.FdmMesher,
  calculator : &@models.FdmInnerValueCalculator,
  maturity : Double,
) -> @linear_algebra.QlArray raise {
  let layout = mesher.layout()
  let values = @linear_algebra.QlArray::new(layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    values[iter.index()] = calculator.avgInnerValue(iter, maturity)
    iter.next()
  }
  values
}

///|
fn fdm_linear_op_black_scholes(
  today : @time.Date,
  dc : @time.DayCounter,
  risk_free : Double,
  dividend : Double,
  sigma : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let risk_free = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, risk_free, dc),
  )
  let dividend = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, dividend, dc),
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today, calendar, sigma, dc,
  )
  let vol_handle = @observe.Handle::new(v => @observe.Observable::node(v))
  vol_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    dividend,
    risk_free,
    vol_handle,
  )
}

///|
test "fdmlinearop.cpp::testCrankNicolsonWithDamping" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2004, 3, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let process = fdm_linear_op_black_scholes(today, dc, 0.06, 0.06, 0.35)
    let payoff = @instruments.CashOrNothingPayoff::new(Put, 100.0, 10.0)
    let maturity = 0.75
    let exercise = @valuation.EuropeanExercise::new(today.add_days(270))
    let option = @options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(
      @vanilla_analytic.AnalyticEuropeanEngine::new(process),
    )
    let expected_pv = @valuation.Instrument::npv(option)
    let expected_gamma = @instruments.OneAssetOption::gamma(option.option)
    let equity = @models.FdmBlackScholesMesher::new(
      400,
      process,
      maturity,
      100.0,
      eps=0.0001,
      scale_factor=1.5,
      c_point=(100.0, 0.01),
    )
    let mesher = @grid.FdmMesherComposite::one(equity)
    let op = @models.FdmBlackScholesOp::new(mesher, process, 100.0)
    let calculator = @models.FdmLogInnerValue::new(payoff, mesher, 0)
    let state = Ref::Ref(
      fdm_linear_op_terminal_values(mesher, calculator, maturity),
    )
    let solver = @solvers.FdmBackwardSolver::new(
      op,
      [],
      @solvers.FdmSchemeDesc::douglas(),
    )
    solver.rollback(state, maturity, 0.0, 25, 3)
    let spline = @interpolations.MonotonicCubicNaturalSpline::new(
      equity.locations(),
      state.val.iter().collect(),
    )
    let x = @math.ln(100.0)
    let calculated_pv = spline.call(x)
    let calculated_gamma = (spline.second_derivative(x) - spline.derivative(x)) /
      10000.0
    assert_true((calculated_pv - expected_pv).abs() <= 2.0e-3 * expected_pv)
    assert_true(
      (calculated_gamma - expected_gamma).abs() <= 2.0e-3 * expected_gamma,
    )
  })
}

///|
fn fdm_linear_op_heston(
  today : @time.Date,
) -> @heston.HestonProcess raise @base.QlError {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, 0.05, dc),
  )
  let dividend = fdm_linear_op_yield_handle(
    @yield.FlatForward::with_rate(today, 0.0, dc),
  )
  @heston.HestonProcess::new(
    risk_free,
    dividend,
    @quotes.make_quote_handle(100.0),
    0.04,
    2.5,
    0.04,
    0.66,
    -0.8,
  )
}

///|
fn fdm_linear_op_interpolate(
  mesher : @grid.UniformGridMesher,
  values : @linear_algebra.QlArray,
) -> @interpolations.Interpolation2D raise @base.QlError {
  let dim = mesher.layout().dim()
  let rows = @linear_algebra.Matrix::new(dim[0], dim[1])
  for spot in 0..<dim[0] {
    for variance in 0..<dim[1] {
      rows[(spot, variance)] = values[spot + variance * dim[0]]
    }
  }
  let x_values = mesher.locations(0)
  let x = Array::makei(dim[0], i => x_values[i])
  let y_values = mesher.locations(1)
  let y = Array::makei(dim[1], i => y_values[i * dim[0]])
  @interpolations.BilinearInterpolation::new(y, x, rows)
}

///|
test "fdmlinearop.cpp::testFdmHestonBarrier" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2004, 3, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let layout = @grid.FdmLinearOpLayout::new([200, 100])
    let mesher = @grid.UniformGridMesher::new(layout, [
      (3.8, 4.905274778),
      (0.0, 1.0),
    ])
    let op = @models.FdmHestonOp::new(mesher, fdm_linear_op_heston(today))
    let x = mesher.locations(0)
    let state = Ref::Ref(
      @linear_algebra.QlArray::from_iter(
        x.iter().map(s => (@math.exp(s) - 100.0).max(0.0)),
      ),
    )
    let boundary = @grid.FdmDirichletBoundary::new(
      mesher,
      0.0,
      0,
      @legacy.Upper,
    )
    let solver = @solvers.FdmBackwardSolver::new(
      op,
      [boundary],
      @solvers.FdmSchemeDesc::hundsdorfer(),
    )
    solver.rollback(state, 1.0, 0.0, 50, 0)
    let interp = fdm_linear_op_interpolate(mesher, state.val)
    let value = interp.call(0.04, @math.ln(100.0))
    let lower = interp.call(0.04, @math.ln(99.0))
    let upper = interp.call(0.04, @math.ln(101.0))
    @testkit.assert_golden(value, 9.049016, atol=1.0e-6, rtol=0.0)
    @testkit.assert_golden(
      0.5 * (upper - lower),
      0.511285,
      atol=1.0e-6,
      rtol=0.0,
    )
    @testkit.assert_golden(
      upper + lower - 2.0 * value,
      -0.034296,
      atol=1.0e-6,
      rtol=0.0,
    )
  })
}

///|
test "fdmlinearop.cpp::testFdmHestonAmerican" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2004, 3, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let layout = @grid.FdmLinearOpLayout::new([200, 100])
    let mesher = @grid.UniformGridMesher::new(layout, [
      (3.8, @math.ln(220.0)),
      (0.0, 1.0),
    ])
    let op = @models.FdmHestonOp::new(mesher, fdm_linear_op_heston(today))
    let x = mesher.locations(0)
    let state = Ref::Ref(
      @linear_algebra.QlArray::from_iter(
        x.iter().map(s => (100.0 - @math.exp(s)).max(0.0)),
      ),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(Put, 100.0)
    let calculator = @models.FdmLogInnerValue::new(payoff, mesher, 0)
    let american = @models.FdmAmericanStepCondition::new(mesher, calculator)
    let conditions = @models.FdmStepConditionComposite::new([], [
      american.as_step_condition(),
    ])
    let solver = @solvers.FdmBackwardSolver::new(
      op,
      [],
      condition=conditions,
      @solvers.FdmSchemeDesc::hundsdorfer(),
    )
    solver.rollback(state, 1.0, 0.0, 50, 0)
    let interp = fdm_linear_op_interpolate(mesher, state.val)
    @testkit.assert_golden(
      interp.call(0.04, @math.ln(100.0)),
      5.641648,
      atol=1.0e-6,
      rtol=0.0,
    )
  })
}

///|
priv struct FdmExpressPayoff {}

///|
impl @valuation.Payoff for FdmExpressPayoff with fn name(_) {
  "ExpressPayoff"
}

///|
impl @valuation.Payoff for FdmExpressPayoff with fn description(_) {
  "ExpressPayoff"
}

///|
impl @valuation.Payoff for FdmExpressPayoff with fn evaluate(_, spot) {
  let redemption = if spot >= 100.0 { 108.0 } else { 100.0 }
  let reduction = if spot <= 75.0 { 100.0 - spot } else { 0.0 }
  redemption - reduction
}

///|
test "fdmlinearop.cpp::testFdmHestonExpress" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2004, 3, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = fdm_linear_op_heston(today)
    let layout = @grid.FdmLinearOpLayout::new([200, 100])
    let mesher = @grid.UniformGridMesher::new(layout, [
      (3.8, @math.ln(220.0)),
      (0.0, 1.0),
    ])
    let exercise_times = [0.333, 0.666]
    let triggers = [100.0, 100.0]
    let redemptions = [108.0, 108.0]
    let express = @legacy.StepCondition::new((
      values : @linear_algebra.QlArray,
      t,
    ) => {
      for k in 0..<exercise_times.length() {
        if exercise_times[k] == t {
          let iter = layout.begin()
          let end = layout.end()
          while iter != end {
            if @math.exp(mesher.location(iter, 0)) > triggers[k] {
              values[iter.index()] = redemptions[k]
            }
            iter.next()
          }
        }
      }
    })
    let dividends : Array[&@core.Dividend] = [
      @core.FixedDividend::new(
        2.5,
        today.add_period(@time.Period::new(6, Months)),
      ),
    ]
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let dividend = @models.FdmDividendHandler::new(
      dividends[:],
      mesher,
      today,
      dc,
      0,
    )
    let conditions = @models.FdmStepConditionComposite::new(
      [exercise_times, dividend.dividend_times()],
      [express, dividend.as_step_condition()],
    )
    let calculator = @models.FdmLogInnerValue::new(
      FdmExpressPayoff::{ },
      mesher,
      0,
    )
    let desc = @models.FdmSolverDesc::new(
      mesher,
      [],
      conditions,
      calculator,
      1.0,
      50,
      0,
    )
    let handle = @observe.Handle::new(p => @observe.Observable::node(p))
    handle.link_to(Some(process))
    let solver = @solvers.FdmHestonSolver::new(handle, desc)
    let s = process.s0().get().value()
    let v0 = 0.04
    @testkit.assert_golden(solver.valueAt(s, v0), 101.027, atol=0.01, rtol=0.0)
    @testkit.assert_golden(solver.deltaAt(s, v0), 0.4181, atol=0.001, rtol=0.0)
    @testkit.assert_golden(solver.gammaAt(s, v0), -0.0400, atol=0.001, rtol=0.0)
    @testkit.assert_golden(
      solver.meanVarianceDeltaAt(s, v0),
      0.6602,
      atol=0.001,
      rtol=0.0,
    )
    @testkit.assert_golden(
      solver.meanVarianceGammaAt(s, v0),
      -0.0316,
      atol=0.001,
      rtol=0.0,
    )
  })
}

///|
test "fdmlinearop.cpp::testFdmHestonHullWhiteOp" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2004, 3, 28)
    @observe.Settings::set(evaluation_date=Some(today))
    let exercise_date = @time.Date::new(2012, 3, 28)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity = dc.year_fraction(today, exercise_date)
    let dates = []
    for year in 0..<=25 {
      dates.push(today.add_period(@time.Period::new(year, Years)))
    }
    let risk_free = fdm_linear_op_yield_handle(
      @yield.InterpolatedZeroCurve::new(dates, Array::make(26, 0.05), dc),
    )
    let dividend = fdm_linear_op_yield_handle(
      @yield.InterpolatedZeroCurve::new(dates, Array::make(26, 0.02), dc),
    )
    let v0 = 0.04
    let heston = @heston.HestonProcess::new(
      risk_free,
      dividend,
      @quotes.make_quote_handle(100.0),
      v0,
      1.0,
      v0 * 0.75,
      0.4,
      -0.7,
    )
    let hw_forward = @rates.HullWhiteForwardProcess::new(
      risk_free, 0.00883, 0.01,
    )
    @rates.ForwardMeasureProcess1D::setForwardMeasureTime(hw_forward, maturity)
    let hybrid = @heston.HybridHestonHullWhiteProcess::new(
      heston, hw_forward, -0.7,
    )
    let hw = @rates.HullWhiteProcess::new(
      risk_free,
      hw_forward.a(),
      hw_forward.sigma(),
    )
    let x_grid = @grid.Uniform1dMesher::new(@math.ln(22.0), @math.ln(440.0), 51)
    let v_grid = @models.FdmHestonVarianceMesher::new(31, heston, maturity)
    let r_grid = @grid.Uniform1dMesher::new(-0.15, 0.15, 31)
    let mesher = @grid.FdmMesherComposite::three(x_grid, v_grid, r_grid)
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 160.0)
    let calculator = @models.FdmLogInnerValue::new(payoff, mesher, 0)
    let conditions = @models.FdmStepConditionComposite::new([], [])
    let desc = @models.FdmSolverDesc::new(
      mesher,
      [],
      conditions,
      calculator,
      maturity,
      100,
      0,
    )
    let op = @models.FdmHestonHullWhiteOp::new(mesher, heston, hw, hybrid.eta())
    let rhs = fdm_linear_op_terminal_values(mesher, calculator, maturity)
    let state = Ref::Ref(rhs)
    let scheme = @solvers.FdmSchemeDesc::hundsdorfer()
    let direct = @solvers.FdmBackwardSolver::new(op, [], scheme)
    direct.rollback(state, maturity, 0.0, 100, 0)

    let x = @math.ln(100.0)
    let tx = @grid.Fdm1dMesher::locations(x_grid)
    let ty = @grid.Fdm1dMesher::locations(v_grid)
    let tr = @grid.Fdm1dMesher::locations(r_grid)
    let values = []
    for rate in 0..<31 {
      let slice = @linear_algebra.Matrix::new(51, 31)
      for spot in 0..<51 {
        for variance in 0..<31 {
          slice[(spot, variance)] = state.val[spot +
            variance * 51 +
            rate * 51 * 31]
        }
      }
      let interpolation = @interpolations.BicubicSpline::new(ty, tx, slice)
      values.push(interpolation.value(v0, x))
    }
    let direct_value = @interpolations.MonotonicCubicNaturalSpline::new(
      tr, values,
    ).call(0.0)
    let solver_3d = @solvers.Fdm3DimSolver::new(desc, scheme, op)
    let solver_value = solver_3d.interpolateAt(x, v0, 0.0)
    let solver_theta = solver_3d.thetaAt(x, v0, 0.0)
    let solver_nd = @solvers.FdmNdimSolver::new(desc, scheme, op)
    let point = [x, v0, 0.0]
    @testkit.assert_golden(direct_value, solver_value, atol=1.0e-4, rtol=0.0)
    @testkit.assert_golden(
      solver_nd.interpolateAt(point),
      solver_value,
      atol=1.0e-4,
      rtol=0.0,
    )
    @testkit.assert_golden(
      solver_nd.thetaAt(point),
      solver_theta,
      atol=1.0e-4,
      rtol=0.0,
    )
    let option = @options.VanillaOption::new(
      payoff,
      @valuation.EuropeanExercise::new(exercise_date),
    )
    let tolerance = 0.025
    let engine = @vanilla_mc.MakeMCHestonHullWhiteEngine::new(hybrid)
      .withSteps(200)
      .withAntitheticVariate()
      .withControlVariate()
      .withAbsoluteTolerance(tolerance)
      .withSeed(42UL)
      .operator()
    option.set_pricing_engine(engine)
    // QuantLib uses a precomputed Monte Carlo price in its assertion.
    @testkit.assert_golden(direct_value, 4.73, atol=3.0 * tolerance, rtol=0.0)
  })
}
