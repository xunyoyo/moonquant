///|
suberror MissingSpread {
  MissingSpread(Int32)
}

///|
test "composite zero callback errors become failures with their original message" {
  let reference = @time.Date::new(2025, 1, 2)
  let original = flat_relink_curve(reference, true)
  let first = relink_curve_handle()
  let second = relink_curve_handle()
  first.link_to(Some(original))
  second.link_to(Some(original))
  let callback_error : Error = MissingSpread(17)
  let combine = fn(_a : Double, _b : Double) -> Double raise MissingSpread {
    raise MissingSpread(17)
  }
  let composite = CompositeZeroYieldStructure::new(first, second, (a, b) => {
    combine(a, b)
  })
  let curve : &YieldTermStructure = composite
  let result = Ok(curve.discount(reference.add_days(365))) catch {
    error => Err(error)
  }
  match result {
    Err(@base.Failure(message)) =>
      assert_eq(message, callback_error.to_string())
    _ => fail("expected a callback failure")
  }
  second.reset()
  assert_true(composite.max_date_checked() == @time.Date::max_date())
  assert_eq(
    composite
    .day_counter_checked()
    .year_fraction(reference, reference.add_days(365)),
    1.0,
  )
  ignore(composite.calendar_checked())
  first.reset()
  assert_true(
    @curvebase.TermStructure::max_date(composite) == @time.Date::max_date(),
  )
  assert_true(
    @curvebase.TermStructure::day_counter(composite).equal(
      @curvebase.TermStructure::base(composite).day_counter(),
    ),
  )
  assert_true(
    @curvebase.TermStructure::calendar(composite).equal(
      @curvebase.TermStructure::base(composite).calendar(),
    ),
  )
  assert_true(
    (Ok(composite.max_date_checked()) catch { error => Err(error) })
    is Err(Failure("empty handle")),
  )
  assert_true(
    (Ok(composite.day_counter_checked()) catch { error => Err(error) })
    is Err(Failure("empty handle")),
  )
  assert_true(
    (Ok(composite.calendar_checked()) catch { error => Err(error) })
    is Err(Failure("empty handle")),
  )
}

///|
test "ordinary curve update refreshes composite extrapolation with both inputs linked" {
  let reference = @time.Date::new(2025, 1, 2)
  let original : &YieldTermStructure = InterpolatedSimpleZeroCurve::new(
    [reference, reference.add_days(365)],
    [0.02, 0.03],
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let first = relink_curve_handle()
  let second = relink_curve_handle()
  first.link_to(Some(original))
  second.link_to(Some(flat_relink_curve(reference, true)))
  let composite : &@curvebase.TermStructure = CompositeZeroYieldStructure::new(
    first,
    second,
    (a, b) => a + b,
  )
  assert_false(composite.allows_extrapolation())
  @curvebase.TermStructure::enable_extrapolation(original)
  assert_true(composite.allows_extrapolation())
  @curvebase.TermStructure::update(original)
  assert_true(composite.allows_extrapolation())
}

///|
test "empty composite input preserves its last queried extrapolation flag" {
  let reference = @time.Date::new(2025, 1, 2)
  let prohibited = flat_relink_curve(reference, false)
  let allowed = flat_relink_curve(reference, true)
  let first = relink_curve_handle()
  let second = relink_curve_handle()
  first.link_to(Some(prohibited))
  second.link_to(Some(allowed))
  let composite = CompositeZeroYieldStructure::new(first, second, (a, b) => {
    a + b
  })
  let curve : &@curvebase.TermStructure = composite
  assert_false(curve.allows_extrapolation())
  first.link_to(Some(allowed))
  composite.update()
  second.reset()
  assert_false(curve.allows_extrapolation())
  second.link_to(Some(allowed))
  assert_true(curve.allows_extrapolation())
  second.link_to(Some(prohibited))
  composite.update()
  first.reset()
  assert_true(curve.allows_extrapolation())
}

///|
test "nested composite computes extrapolation from current inputs" {
  let reference = @time.Date::new(2025, 1, 2)
  let prohibited = flat_relink_curve(reference, false)
  let allowed = flat_relink_curve(reference, true)

  let inner_first = relink_curve_handle()
  let inner_second = relink_curve_handle()
  inner_first.link_to(Some(prohibited))
  inner_second.link_to(Some(allowed))
  let inner = CompositeZeroYieldStructure::new(inner_first, inner_second, (a, b) => {
    a + b
  })
  let outer_second = relink_curve_handle()
  let outer_first = relink_curve_handle()
  outer_second.link_to(Some(allowed))
  outer_first.link_to(Some(inner))
  let outer = CompositeZeroYieldStructure::new(outer_first, outer_second, (a, b) => {
    a + b
  })

  assert_false(@curvebase.TermStructure::allows_extrapolation(outer))
  assert_false(@curvebase.TermStructure::allows_extrapolation(inner))
  inner_first.link_to(Some(allowed))
  assert_true(@curvebase.TermStructure::allows_extrapolation(outer))
  assert_true(@curvebase.TermStructure::allows_extrapolation(inner))
}

///|
test "both update interfaces preserve current extrapolation through nested curves" {
  let date = @time.Date::new(2025, 1, 2)
  let dates = [date, date.add_days(365)]
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let sources : Array[&YieldTermStructure] = [
    FlatForward::with_rate(date, 0.03, counter),
    InterpolatedSimpleZeroCurve::new(dates, [0.02, 0.03], counter),
    InterpolatedZeroCurve::new(dates, [0.02, 0.03], counter),
    InterpolatedForwardCurve::new(dates, [0.02, 0.03], counter),
    InterpolatedDiscountCurve::new(dates, [1.0, 0.97], counter),
  ]
  for source in sources {
    let upstream = relink_curve_handle()
    upstream.link_to(Some(source))
    let derived = relink_derived(upstream, date)
    let derived_handle = relink_curve_handle()
    derived_handle.link_to(Some(derived))
    let allowed = relink_curve_handle()
    allowed.link_to(Some(flat_relink_curve(date, true)))
    let inner = CompositeZeroYieldStructure::new(derived_handle, allowed, (a, b) => {
      a + b
    })
    let inner_handle = relink_curve_handle()
    inner_handle.link_to(Some(inner))
    let outer = CompositeZeroYieldStructure::new(inner_handle, allowed, (a, b) => {
      a + b
    })
    let flags = fn() {
      [
        @curvebase.TermStructure::allows_extrapolation(outer),
        @curvebase.TermStructure::allows_extrapolation(inner),
        @curvebase.TermStructure::allows_extrapolation(derived),
        @curvebase.TermStructure::allows_extrapolation(source),
      ]
    }
    assert_eq(flags(), [false, false, false, false])
    @curvebase.TermStructure::enable_extrapolation(source)
    assert_eq(flags(), [true, true, true, true])
    @curvebase.TermStructure::update(source)
    assert_eq(flags(), [true, true, true, true])
    @curvebase.TermStructure::disable_extrapolation(source)
    assert_eq(flags(), [false, false, false, false])
    YieldTermStructure::update(source)
    assert_eq(flags(), [false, false, false, false])
  }
}

///|
priv struct FailingFixingIndex {
  node : @observe.Node
}

///|
impl @observe.Observable for FailingFixingIndex with fn node(self) {
  self.node
}

///|
impl @curvebase.Index for FailingFixingIndex with fn name(_) {
  "TEST"
}

///|
impl @curvebase.Index for FailingFixingIndex with fn fixing_calendar(_) {
  @time.Calendar::new()
}

///|
impl @curvebase.Index for FailingFixingIndex with fn is_valid_fixing_date(_, _) {
  true
}

///|
impl @curvebase.Index for FailingFixingIndex with fn fixing(
  _,
  _,
  forecast_todays_fixing?,
) {
  ignore(forecast_todays_fixing)
  @base.ql_fail("missing fixing")
}

///|
test "forward fixing and composite quote preserve fixing failures" {
  let index = FailingFixingIndex::{ node: @observe.Node::new(), }
  let date = @time.Date::new(2025, 1, 2)
  let forward = @quotes.ForwardValueQuote::new(index, date)
  let quote : &@quotes.Quote = forward
  assert_true(
    (Ok(quote.value()) catch { error => Err(error) })
    is Err(@base.Failure("missing fixing")),
  )
  let composite : &@quotes.Quote = @quotes.CompositeQuote::new(
    @quotes.quote_handle(quote),
    @quotes.make_quote_handle(1.0),
    (a, b) => a + b,
  )
  assert_true(
    (Ok(composite.value()) catch { error => Err(error) })
    is Err(@base.Failure("missing fixing")),
  )
}

///|
fn assert_quote_update_extrapolation(
  date : @time.Date,
  source : &YieldTermStructure,
  notify : (Double) -> Unit raise,
  bounded~ : Bool,
  unchanged? : () -> Unit,
) -> Unit raise {
  let first = relink_curve_handle()
  let second = relink_curve_handle()
  first.link_to(Some(source))
  second.link_to(Some(flat_relink_curve(date, true)))
  let derived = relink_derived(first, date)
  let composite = CompositeZeroYieldStructure::new(first, second, (a, b) => {
    a + b
  })
  let inner = relink_curve_handle()
  inner.link_to(Some(composite))
  let outer = CompositeZeroYieldStructure::new(inner, second, (a, b) => a + b)
  let outer_derived : &@curvebase.TermStructure = relink_derived(inner, date)
  assert_false(@curvebase.TermStructure::allows_extrapolation(composite))
  assert_false(outer_derived.allows_extrapolation())
  @curvebase.TermStructure::enable_extrapolation(source)
  if unchanged is Some(set_same_quote) {
    set_same_quote()
    assert_true(@curvebase.TermStructure::allows_extrapolation(derived))
    assert_true(@curvebase.TermStructure::allows_extrapolation(composite))
  }
  assert_true(@curvebase.TermStructure::allows_extrapolation(outer))
  notify(0.001)
  if bounded {
    let discount = Ok(YieldTermStructure::discount_time(outer, 2.0)) catch {
      error => Err(error)
    }
    assert_true(discount is Ok(value) && value.is_finite())
  }
  assert_true(@curvebase.TermStructure::allows_extrapolation(outer))
  assert_true(outer_derived.allows_extrapolation())
  assert_true(@curvebase.TermStructure::allows_extrapolation(source))
  assert_true(@curvebase.TermStructure::allows_extrapolation(derived))
  assert_true(@curvebase.TermStructure::allows_extrapolation(composite))
  assert_true(@curvebase.TermStructure::allows_extrapolation(outer))
  @curvebase.TermStructure::disable_extrapolation(source)
  notify(0.002)
  assert_false(@curvebase.TermStructure::allows_extrapolation(derived))
  assert_false(@curvebase.TermStructure::allows_extrapolation(composite))
  assert_false(@curvebase.TermStructure::allows_extrapolation(outer))
  assert_false(outer_derived.allows_extrapolation())
  if bounded {
    let discount = Ok(YieldTermStructure::discount_time(outer, 2.0)) catch {
      error => Err(error)
    }
    assert_true(discount is Err(@base.Requirement(_)))
  }
}

///|
test "jump quote changes and relinks preserve nested extrapolation update order" {
  let date = @time.Date::new(2025, 1, 2)
  let dates = [date, date.add_days(365)]
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let constructors : Array[
    (Array[@observe.Handle[&@quotes.Quote]]) -> &YieldTermStructure raise,
  ] = [
    jumps => {
      InterpolatedSimpleZeroCurve::new(dates, [0.02, 0.03], counter, jumps~)
    },
    jumps => InterpolatedDiscountCurve::new(dates, [1.0, 0.97], counter, jumps~),
    jumps => InterpolatedForwardCurve::new(dates, [0.02, 0.03], counter, jumps~),
    jumps => InterpolatedZeroCurve::new(dates, [0.02, 0.03], counter, jumps~),
  ]
  for construct in constructors {
    let quote = @quotes.SimpleQuote::new(Some(0.98))
    let jump = @quotes.quote_handle(quote)
    let source = construct([jump, jump])
    assert_quote_update_extrapolation(
      date,
      source,
      change => quote.set_value(0.98 + change),
      bounded=true,
      unchanged=() => quote.set_value(0.98),
    )
    let relink_jump = @quotes.make_quote_handle(0.98)
    let relink_source = construct([relink_jump, relink_jump])
    assert_quote_update_extrapolation(
      date,
      relink_source,
      change => {
        let node = @observe.Observable::node(relink_jump)
        let verified = node.verification_count()
        relink_jump.link_to(Some(@quotes.SimpleQuote::new(Some(0.98 + change))))
        assert_eq(node.verification_count(), verified)
      },
      bounded=true,
    )
  }
}

///|
test "fixed and moving flat forward quote changes refresh extrapolation on query" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(date))
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let fixed_quote = @quotes.SimpleQuote::new(Some(0.02))
    let fixed = FlatForward::new(date, @quotes.quote_handle(fixed_quote))
    let moving_quote = @quotes.SimpleQuote::new(Some(0.03))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let moving = FlatForward::with_settlement_days(
      0,
      calendar,
      @quotes.quote_handle(moving_quote),
      counter,
    )
    assert_quote_update_extrapolation(
      date,
      fixed,
      change => fixed_quote.set_value(0.02 + change),
      bounded=false,
      unchanged=() => fixed_quote.set_value(0.02),
    )
    assert_quote_update_extrapolation(
      date,
      moving,
      change => moving_quote.set_value(0.03 + change),
      bounded=false,
      unchanged=() => moving_quote.set_value(0.03),
    )
  })
}

///|
test "quote registration leaves direct curve consumers on the pull path" {
  let date = @time.Date::new(2025, 1, 2)
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let forward = @quotes.SimpleQuote::new(Some(0.02))
  let forward_handle = @quotes.quote_handle(forward)
  let flat = FlatForward::new(date, forward_handle)
  let jump = @quotes.SimpleQuote::new(Some(0.98))
  let jump_handle = @quotes.quote_handle(jump)
  let simple = InterpolatedSimpleZeroCurve::new(
    [date, date.add_days(365)],
    [0.02, 0.03],
    counter,
    jumps=[jump_handle],
  )
  let forward_node = @observe.Observable::node(forward_handle)
  let jump_node = @observe.Observable::node(jump_handle)
  assert_eq(forward_node.verification_count(), 0UL)
  assert_eq(jump_node.verification_count(), 0UL)
  let maturity = date.add_days(365)
  let flat_before = flat.discount(maturity)
  let simple_before = YieldTermStructure::discount(simple, maturity)
  assert_eq(forward_node.verification_count(), 1UL)
  assert_eq(jump_node.verification_count(), 1UL)
  forward.set_value(0.03)
  jump.set_value(0.97)
  assert_eq(forward_node.verification_count(), 1UL)
  assert_eq(jump_node.verification_count(), 1UL)
  assert_true(flat.discount(maturity) < flat_before)
  assert_true(YieldTermStructure::discount(simple, maturity) < simple_before)
}
