///|
priv struct RelinkDerivedCurve {
  core : YieldTermStructureBase
  derived : DerivedYieldTermStructureBase
}

///|
impl @observe.Observable for RelinkDerivedCurve with fn node(self) {
  self.core.term_structure().node
}

///|
impl @curvebase.TermStructure for RelinkDerivedCurve with fn base(self) {
  self.derived.term_structure()
}

///|
impl @curvebase.TermStructure for RelinkDerivedCurve with fn max_date(self) {
  DerivedYieldTermStructure::max_date(self)
}

///|
impl @curvebase.TermStructure for RelinkDerivedCurve with fn day_counter(self) {
  derived_term_structure_day_counter(self)
}

///|
impl @curvebase.TermStructure for RelinkDerivedCurve with fn reference_date(
  self,
) {
  relative_term_structure_reference_date(self)
}

///|
impl @curvebase.TermStructure for RelinkDerivedCurve with fn settlement_days(
  self,
) {
  relative_term_structure_settlement_days(self)
}

///|
impl @curvebase.TermStructure for RelinkDerivedCurve with fn calendar(self) {
  relative_term_structure_calendar(self)
}

///|
impl YieldTermStructure for RelinkDerivedCurve with fn yield_base(self) {
  self.core
}

///|
impl DerivedYieldTermStructure for RelinkDerivedCurve with fn derived_base(self) {
  self.derived
}

///|
impl RelativeDerivedYieldTermStructure for RelinkDerivedCurve

///|
fn relink_derived(
  handle : @observe.Handle[&YieldTermStructure],
  base_date : @time.Date,
) -> RelinkDerivedCurve raise @base.QlError {
  let core = YieldTermStructureBase::with_reference_date(base_date)
  { core, derived: DerivedYieldTermStructureBase::new(handle, core), }
}

///|
fn relink_curve_handle() -> @observe.Handle[&YieldTermStructure] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
fn flat_relink_curve(
  reference : @time.Date,
  extrapolate : Bool,
) -> &YieldTermStructure raise @base.QlError {
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = FlatForward::with_rate(reference, 0.03, counter)
  @curvebase.TermStructure::enable_extrapolation(curve, enabled=extrapolate)
  curve
}

///|
test "relative derived properties dispatch through term structure" {
  let reference = @time.Date::new(2025, 1, 2)
  let base_date = reference.add_days(3)
  let original = InterpolatedSimpleZeroCurve::new(
    [reference, reference.add_days(365)],
    [0.02, 0.03],
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let upstream = relink_curve_handle()
  upstream.link_to(Some(original))
  let derived = relink_derived(upstream, base_date)
  let curve : &@curvebase.TermStructure = derived
  assert_true(curve.reference_date() == reference)
  assert_true(curve.reference_date() != base_date)
  assert_eq(curve.time_from_reference(reference.add_days(365)), 1.0)
  assert_true(max_date_checked(derived) == reference.add_days(365))
  upstream.reset()
  assert_true(curve.max_date() == @time.Date::max_date())
  assert_true(
    (Ok(max_date_checked(derived)) catch { error => Err(error) })
    is Err(Failure("empty handle")),
  )
}

///|
test "relative derived update refreshes jump times after reference date moves" {
  @observe.with_saved_settings(fn() raise {
    let first_evaluation_date = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(first_evaluation_date))
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let original = FlatForward::with_settlement_days_rate(
      0, calendar, 0.03, counter,
    )
    let original_reference = @curvebase.TermStructure::reference_date(original)
    let upstream = relink_curve_handle()
    upstream.link_to(Some(original))
    let jump_date = @time.Date::new(2025, 1, 6)
    let derived_base = YieldTermStructureBase::with_reference_date(
      original_reference,
      day_counter=counter,
      jumps=[@quotes.make_quote_handle(0.98)],
      jump_dates=[jump_date],
    )
    let derived = {
      core: derived_base,
      derived: DerivedYieldTermStructureBase::new(upstream, derived_base),
    }
    assert_eq(derived_base.jump_times()[0], 4.0 / 365.0)

    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 3)))
    @curvebase.TermStructure::update(original)
    RelativeDerivedYieldTermStructure::update(derived)

    assert_eq(derived_base.jump_times()[0], 3.0 / 365.0)
  })
}

///|
test "empty derived curve retains the last queried extrapolation flag" {
  let reference = @time.Date::new(2025, 1, 2)
  let prohibited = flat_relink_curve(reference, false)
  let allowed = flat_relink_curve(reference, true)
  let upstream = relink_curve_handle()
  upstream.link_to(Some(allowed))
  let curve : &@curvebase.TermStructure = relink_derived(upstream, reference)
  assert_true(curve.allows_extrapolation())
  upstream.link_to(Some(prohibited))
  upstream.reset()
  assert_true(curve.allows_extrapolation())
  upstream.link_to(Some(prohibited))
  assert_false(curve.allows_extrapolation())
  upstream.link_to(Some(allowed))
  upstream.reset()
  assert_false(curve.allows_extrapolation())
}

///|
test "extrapolation changes reach downstream curves after a curve relink" {
  let reference = @time.Date::new(2025, 1, 2)
  let prohibited = flat_relink_curve(reference, false)
  let allowed = flat_relink_curve(reference, true)
  let upstream = relink_curve_handle()
  upstream.link_to(Some(prohibited))
  let derived = relink_derived(upstream, reference)
  let first = relink_curve_handle()
  first.link_to(Some(derived))
  let downstream : &@curvebase.TermStructure = relink_derived(first, reference)
  let second = relink_curve_handle()
  second.link_to(Some(allowed))
  let composite : &@curvebase.TermStructure = CompositeZeroYieldStructure::new(
    first,
    second,
    (a, b) => a + b,
  )
  assert_false(composite.allows_extrapolation())
  assert_false(downstream.allows_extrapolation())

  upstream.link_to(Some(allowed))
  assert_true(composite.allows_extrapolation())
  assert_true(downstream.allows_extrapolation())

  first.link_to(Some(prohibited))
  second.link_to(Some(allowed))
  @curvebase.TermStructure::enable_extrapolation(prohibited)
  upstream.link_to(Some(allowed), register_as_observer=false)
  assert_true(composite.allows_extrapolation())
}

///|
priv struct RelinkObservable {
  node : @observe.Node
  value : Int32
}

///|
impl @observe.Observable for RelinkObservable with fn node(self) {
  self.node
}

///|
test "handle relink callback sees committed state before link returns" {
  let handle : @observe.Handle[RelinkObservable] = @observe.Handle::new(item => {
    item.node
  })
  let object = { node: @observe.Node::new(), value: 17, }
  let observed = []
  ignore(
    handle.add_on_relink(fn(register) {
      let value = if handle.empty() {
        None
      } else {
        Some(handle.get().value) catch {
          _ => None
        }
      }
      observed.push((register, value))
    }),
  )
  handle.link_to(Some(object))
  assert_eq(observed, [(true, Some(17))])
  handle.link_to(Some(object))
  assert_eq(observed, [(true, Some(17))])
  handle.link_to(Some(object), register_as_observer=false)
  handle.reset()
  assert_eq(observed, [(true, Some(17)), (false, Some(17)), (true, None)])
  handle.clear_on_relink()
  handle.link_to(Some(object))
  assert_eq(observed.length(), 3)
}
