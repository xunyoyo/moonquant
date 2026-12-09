///|
priv struct MultiCurveBootstrapTestHelper {
  base : @termstructures.BootstrapHelperBase
}

///|
impl @observe.Observable for MultiCurveBootstrapTestHelper with fn node(self) {
  self.base.node
}

///|
impl @termstructures.BootstrapHelper for MultiCurveBootstrapTestHelper with fn base(
  self,
) {
  self.base
}

///|
impl @termstructures.BootstrapHelper for MultiCurveBootstrapTestHelper with fn implied_quote(
  self,
) raise @base.QlError {
  guard self.base.term_structure_ is Some(structure) else {
    @base.ql_fail("helper has no term structure")
  }
  guard @yield.as_yield_term_structure(structure) is Some(curve) else {
    @base.ql_fail("helper needs a yield term structure")
  }
  @yield.YieldTermStructure::discount(curve, self.base.pillar_date_)
}

///|
fn make_bootstrapped_curve_helper(
  date : @time.Date,
  discount : Double,
) -> &@termstructures.BootstrapHelper raise @base.QlError {
  let base = @termstructures.BootstrapHelperBase::new(@quotes.Value(discount))
  base.set_pillar_date(date)
  MultiCurveBootstrapTestHelper::{ base, }
}

///|
test "iterative piecewise curve is rejected by bootstrapped multi-curve add" {
  let reference_date = @time.Date::new(2020, 1, 1)
  let helper = make_bootstrapped_curve_helper(@time.Date::new(2021, 1, 1), 0.95)
  let interpolator = @piecewise.StandardBootstrapInterpolator::LogLinear
  let curve = @piecewise.PiecewiseYieldCurve::new(
    reference_date,
    [helper],
    @daycounters.Actual365Fixed::new().to_day_counter(),
    traits=Discount,
    interpolator~,
  )
  let internal_handle = @observe.RelinkableHandle::new(
    @observe.Observable::node,
  )
  let multicurve = @piecewise.MultiCurve::new()
  let result = Ok(multicurve.add_bootstrapped_curve(internal_handle, curve)) catch {
    error => Err(error)
  }
  let message = match result {
    Err(@base.QlError::Requirement(message)) => message
    _ => ""
  }
  assert_eq(
    message, "curve does not provide a valid multi curve bootstrap contributor",
  )
  assert_true(internal_handle.empty())
}

///|
test "global piecewise curves join and calibrate through multi-curve handles" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2020, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let pillar = @time.Date::new(2021, 1, 1)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let bootstrap = @piecewise.GlobalBootstrap::new()
    let curve = @piecewise.PiecewiseYieldCurve::new_with_global_bootstrap(
      reference_date,
      [make_bootstrapped_curve_helper(pillar, 0.95)],
      day_counter,
      traits=Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
      bootstrap~,
    )
    let calendar : &@time.CalendarImpl = @time.NullCalendar::new()
    let moving = @piecewise.PiecewiseYieldCurve::new_with_settlement_days_global_bootstrap(
      0,
      @time.Calendar::new(implementation=Some(calendar)),
      [make_bootstrapped_curve_helper(pillar, 0.97)],
      day_counter,
      traits=ZeroYield,
      interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
      bootstrap~,
    )
    let multicurve = @piecewise.MultiCurve::new()
    let curves = [(curve, 0.95), (moving, 0.97)]
    let added = curves.map(entry => {
      let (curve, quote) = entry
      let internal_handle = @observe.RelinkableHandle::new(
        @observe.Observable::node,
      )
      let external_handle = multicurve.add_bootstrapped_curve(
        internal_handle, curve,
      )
      assert_true(curve.multi_curve_bootstrap_contributor() is Some(_))
      let node = @observe.Observable::node(curve)
      assert_true(
        physical_equal(@observe.Observable::node(internal_handle.get()), node),
      )
      let external_curve = external_handle.get()
      assert_true(
        physical_equal(@observe.Observable::node(external_curve), node),
      )
      (external_curve, quote)
    })
    for entry in added {
      let (curve, quote) = entry
      let discount = @yield.YieldTermStructure::discount(curve, pillar)
      assert_true((discount - quote).abs() < 1.0e-10)
    }
  })
}

///|
priv struct MultiCurveTestCurve {
  yield_base : @yield.YieldTermStructureBase
  rate : @observe.LazyObject[Double]
}

///|
impl @observe.Observable for MultiCurveTestCurve with fn node(self) {
  @observe.Observable::node(self.rate)
}

///|
impl @curvebase.TermStructure for MultiCurveTestCurve with fn base(self) {
  self.yield_base.term_structure()
}

///|
impl @curvebase.TermStructure for MultiCurveTestCurve with fn max_date(_) {
  @time.Date::max_date()
}

///|
impl @yield.YieldTermStructure for MultiCurveTestCurve with fn yield_base(self) {
  self.yield_base
}

///|
impl @yield.YieldTermStructure for MultiCurveTestCurve with fn discount_impl(
  self,
  time,
) raise @base.QlError {
  let rate = @base.ql_wrap(() => self.rate.get())
  1.0 / (1.0 + rate * time)
}

///|
fn make_multicurve_test_curve(
  today : @time.Date,
  quote : @observe.Handle[&@quotes.Quote],
) -> MultiCurveTestCurve raise @base.QlError {
  let rate = @observe.LazyObject::new_with_initial(0.0, fn() raise {
    @base.ql_wrap(() => @quotes.Quote::value(quote.get()))
  })
  @observe.Observable::node(rate).register_with(
    @observe.Observable::node(quote),
  )
  {
    yield_base: @yield.YieldTermStructureBase::with_reference_date(today),
    rate,
  }
}

///|
fn multicurve_test_curves() -> (
  @quotes.SimpleQuote,
  MultiCurveTestCurve,
  MultiCurveTestCurve,
  @observe.Handle[&@yield.YieldTermStructure],
  @observe.Handle[&@yield.YieldTermStructure],
) raise @base.QlError {
  let today = @time.Date::new(2026, 1, 1)
  let quote_a = @quotes.SimpleQuote::new(Some(0.02))
  let quote_b = @quotes.SimpleQuote::new(Some(0.04))
  let curve_a = make_multicurve_test_curve(today, @quotes.quote_handle(quote_a))
  let curve_b = make_multicurve_test_curve(today, @quotes.quote_handle(quote_b))
  let internal_a = @observe.RelinkableHandle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  let internal_b = @observe.RelinkableHandle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  let multicurve = MultiCurve::new()
  let external_a = multicurve.add_non_bootstrapped_curve(internal_a, curve_a)
  let external_b = multicurve.add_non_bootstrapped_curve(internal_b, curve_b)
  (quote_a, curve_a, curve_b, external_a, external_b)
}

///|
test "multi-curve inputs recalculate every member" {
  let (quote_a, curve_a, curve_b, _, _) = multicurve_test_curves()
  ignore(@base.ql_wrap(() => curve_a.rate.get()))
  ignore(@base.ql_wrap(() => curve_b.rate.get()))
  let calculations_a_before = @observe.LazyObject::calculation_count(
    curve_a.rate,
  )
  let calculations_b_before = @observe.LazyObject::calculation_count(
    curve_b.rate,
  )
  quote_a.set_value(0.03)
  ignore(@base.ql_wrap(() => curve_a.rate.get()))
  ignore(@base.ql_wrap(() => curve_b.rate.get()))
  assert_eq(
    @observe.LazyObject::calculation_count(curve_a.rate),
    calculations_a_before + 1UL,
  )
  assert_eq(
    @observe.LazyObject::calculation_count(curve_b.rate),
    calculations_b_before + 1UL,
  )
}

///|
test "multi-curve external handles observe shared input changes" {
  let (quote_a, _, _, external_a, external_b) = multicurve_test_curves()
  let observer_a = @observe.Observable::node(external_a)
  let observer_b = @observe.Observable::node(external_b)
  let revision_a = observer_a.verify()
  let revision_b = observer_b.verify()
  quote_a.set_value(0.03)
  assert_true(observer_a.verify() > revision_a)
  assert_true(observer_b.verify() > revision_b)
}

///|
test "multi-curve invalidation has no recursive observer cycle" {
  let (quote_a, curve_a, curve_b, external_a, external_b) = multicurve_test_curves()
  ignore(@base.ql_wrap(() => curve_a.rate.get()))
  ignore(@base.ql_wrap(() => curve_b.rate.get()))
  quote_a.set_value(0.03)
  ignore(external_a.get())
  ignore(external_b.get())
  assert_true(@base.ql_wrap(() => curve_a.rate.get()) > 0.0)
  assert_true(@base.ql_wrap(() => curve_b.rate.get()) > 0.0)
}
