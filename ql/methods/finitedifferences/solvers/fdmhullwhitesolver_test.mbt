///|
fn solver_test_flat_curve(
  date : @time.Date,
  day_counter : @time.DayCounter,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    date, rate, day_counter,
  )
  handle.link_to(Some(curve))
  handle
}

///|
struct HullWhiteUnitPayoff {}

///|
impl @models.FdmInnerValueCalculator for HullWhiteUnitPayoff with fn innerValue(
  _self,
  _iter,
  _t,
) raise {
  1.0
}

///|
impl @models.FdmInnerValueCalculator for HullWhiteUnitPayoff with fn avgInnerValue(
  _self,
  _iter,
  _t,
) raise {
  1.0
}

///|
test "Hull-White solver prices a zero-coupon bond after linking and relinking" {
  let date = @time.Date::new(2024, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let mesher = @grid.FdmMesherComposite::one(
    @grid.Uniform1dMesher::new(-0.15, 0.15, 31),
  )
  let payoff = HullWhiteUnitPayoff::{ }
  let maturity = 0.5
  let desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    @models.FdmStepConditionComposite::new([], []),
    payoff,
    maturity,
    40,
    0,
  )
  let model = @observe.Handle::new(model => @observe.Observable::node(model))
  let solver = @solvers.FdmHullWhiteSolver::new(model, desc)
  let factor = -0.03
  let empty = Ok(solver.valueAt(factor)) catch { error => Err(error) }
  assert_true(empty is Err(@base.QlError::Failure("empty handle")))
  let a = 0.3
  let b = (1.0 - @math.exp(-a * maturity)) / a
  for rate in [0.04, 0.08] {
    let curve = solver_test_flat_curve(date, day_counter, rate)
    model.link_to(Some(@onefactormodels.HullWhite::new(curve, a~)))
    @testkit.assert_golden(
      solver.valueAt(factor),
      @math.exp(-rate * maturity - b * factor),
      atol=2.0e-5,
      rtol=0.0,
    )
  }
}
