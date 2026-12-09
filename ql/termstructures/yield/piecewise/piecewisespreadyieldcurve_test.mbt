///|
priv struct SpreadPillarHelper {
  base : @termstructures.BootstrapHelperBase
}

///|
impl @observe.Observable for SpreadPillarHelper with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for SpreadPillarHelper with fn base(self) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for SpreadPillarHelper with fn implied_quote(
  self,
) raise @base.QlError {
  guard self.base.term_structure_ is Some(structure) &&
    @yield.as_yield_term_structure(structure) is Some(curve) else {
    @base.ql_fail("helper needs a yield term structure")
  }
  @yield.YieldTermStructure::discount(curve, self.base.pillar_date_)
}

///|
test "piecewise spread discounts calibrate over a relinked base curve" {
  let reference = @time.Date::new(2021, 1, 1)
  let pillar = @time.Date::new(2022, 1, 1)
  let two_years = @time.Date::new(2023, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  for global in [false, true] {
    let base_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.RelinkableHandle::new(
      @observe.Observable::node,
    )
    let first = @yield.FlatForward::with_rate(reference, 0.02, day_counter)
    @curvebase.TermStructure::enable_extrapolation(first)
    base_curve.link_to(Some(first))

    let helper = @termstructures.BootstrapHelperBase::new(@quotes.Value(0.95))
    helper.set_pillar_date(pillar)
    let instruments : Array[@piecewise.DiscountHelper] = [
      SpreadPillarHelper::{ base: helper, },
    ]
    let curve = if global {
      @piecewise.PiecewiseSpreadYieldCurve::new_with_global_bootstrap(
        base_curve,
        instruments,
        bootstrap=@piecewise.GlobalBootstrap::new(),
      )
    } else {
      @piecewise.PiecewiseSpreadYieldCurve::new(base_curve, instruments)
    }
    assert_eq(@curvebase.TermStructure::reference_date(curve), reference)
    assert_eq(curve.max_date(), pillar)
    assert_eq(curve.dates(), [reference, pillar])
    assert_eq(curve.times(), [0.0, 1.0])
    assert_true(
      (curve.multi_curve_bootstrap_contributor() is Some(_)) == global,
    )
    assert_true(
      physical_equal(
        @observe.Observable::node(curve.base_curve()),
        @observe.Observable::node(base_curve),
      ),
    )

    let base_discount = @yield.YieldTermStructure::discount(first, pillar)
    let spread = curve.data()[1]
    assert_true((spread - 0.95 / base_discount).abs() < 1.0e-10)
    assert_eq(curve.nodes(), [(reference, 1.0), (pillar, spread)])
    let discount = @yield.YieldTermStructure::discount(curve, two_years)
    assert_true((discount - 0.95 * 0.95).abs() < 1.0e-10)

    let second = @yield.FlatForward::with_rate(reference, 0.03, day_counter)
    base_curve.link_to(Some(second))
    assert_false(@curvebase.TermStructure::allows_extrapolation(curve))
    let base_discount = @yield.YieldTermStructure::discount(second, pillar)
    assert_true((curve.data()[1] - 0.95 / base_discount).abs() < 1.0e-10)
    let discount = @yield.YieldTermStructure::discount(curve, pillar)
    assert_true((discount - 0.95).abs() < 1.0e-10)
  }
}
