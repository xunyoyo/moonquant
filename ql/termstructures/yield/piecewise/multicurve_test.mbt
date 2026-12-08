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
