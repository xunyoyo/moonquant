// Ported from QuantLib v1.44 ql/experimental/volatility/abcdatmvolcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "abcdatmvolcurve remains uncalculated after construction" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(start))
    let tenors = [
      @time.Period::new(1, @time.Years),
      @time.Period::new(2, @time.Years),
      @time.Period::new(3, @time.Years),
      @time.Period::new(4, @time.Years),
      @time.Period::new(5, @time.Years),
    ]
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      tenors,
      [
        @quotes.make_quote_handle(0.30),
        @quotes.make_quote_handle(0.27),
        @quotes.make_quote_handle(0.24),
        @quotes.make_quote_handle(0.21),
        @quotes.make_quote_handle(0.18),
      ],
    )
    assert_false(@observe.LazyObjectBehavior::is_calculated(curve))
    assert_true(curve.k().length() == 5)
    let initial_a = curve.a()
    assert_true(initial_a != 0.0)
  })
}

///|
test "abcdatmvolcurve k_at follows a rolled monthly time grid" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start))
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Months),
        @time.Period::new(2, @time.Months),
        @time.Period::new(3, @time.Months),
        @time.Period::new(4, @time.Months),
        @time.Period::new(5, @time.Months),
      ],
      [0.30, 0.27, 0.24, 0.21, 0.18].map(vol => @quotes.make_quote_handle(vol)),
    )
    let _ = curve.k()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 2, 1)))
    assert_true(curve.option_dates()[0] == @time.Date::new(2025, 3, 1))
    assert_true(curve.option_times()[0] == 28.0 / 365.0)
    let rolled_first_k = curve.k_at(28.0 / 365.0)
    let fresh = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Months),
        @time.Period::new(2, @time.Months),
        @time.Period::new(3, @time.Months),
        @time.Period::new(4, @time.Months),
        @time.Period::new(5, @time.Months),
      ],
      [0.30, 0.27, 0.24, 0.21, 0.18].map(vol => @quotes.make_quote_handle(vol)),
    )
    @testkit.assert_golden(
      rolled_first_k,
      fresh.k_at(28.0 / 365.0),
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "abcdatmvolcurve frozen interpolation survives a date roll" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let quote = @quotes.SimpleQuote::new(Some(0.30))
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Months),
        @time.Period::new(2, @time.Months),
        @time.Period::new(3, @time.Months),
        @time.Period::new(4, @time.Months),
        @time.Period::new(5, @time.Months),
      ],
      [
        @quotes.quote_handle(quote),
        @quotes.make_quote_handle(0.27),
        @quotes.make_quote_handle(0.24),
        @quotes.make_quote_handle(0.21),
        @quotes.make_quote_handle(0.18),
      ],
    )
    let initial_a = curve.a()
    @observe.LazyObjectBehavior::freeze(curve)
    quote.reset()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 2, 1)))
    let _ = curve.option_dates()
    @testkit.assert_golden(curve.a(), initial_a, atol=0.0, rtol=0.0)
  })
}

///|
test "abcdatmvolcurve k_at follows rolled one year node" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2023, 2, 28)
    @observe.Settings::set(evaluation_date=Some(start))
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Years),
        @time.Period::new(2, @time.Years),
        @time.Period::new(3, @time.Years),
        @time.Period::new(4, @time.Years),
        @time.Period::new(5, @time.Years),
      ],
      [0.30, 0.27, 0.24, 0.21, 0.18].map(vol => @quotes.make_quote_handle(vol)),
    )
    let _ = curve.k()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2023, 3, 1)))
    let rolled_first_k = curve.k_at(366.0 / 365.0)
    @testkit.assert_golden(rolled_first_k, curve.k()[0], atol=1.0e-12, rtol=0.0)
  })
}

///|
test "abcdatmvolcurve checked date access can recover from an invalid quote" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let quote = @quotes.SimpleQuote::new(Some(0.30))
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Years),
        @time.Period::new(2, @time.Years),
        @time.Period::new(3, @time.Years),
        @time.Period::new(4, @time.Years),
        @time.Period::new(5, @time.Years),
      ],
      [
        @quotes.quote_handle(quote),
        @quotes.make_quote_handle(0.27),
        @quotes.make_quote_handle(0.24),
        @quotes.make_quote_handle(0.21),
        @quotes.make_quote_handle(0.18),
      ],
    )
    let _ = curve.k()
    quote.reset()
    let failed = Ok(curve.max_date_checked()) catch { error => Err(error) }
    assert_true(failed is Err(_))
    quote.set_value(0.30)
    let recovered = Ok(curve.max_date_checked()) catch { error => Err(error) }
    assert_true(recovered is Ok(_))
    assert_true(curve.option_dates_checked().length() == 5)
    assert_true(curve.option_times_checked().length() == 5)
    assert_true(curve.option_tenors_in_interpolation_checked().length() == 5)
  })
}

///|
test "abcdatmvolcurve moving dates follow the evaluation date" {
  @observe.with_saved_settings(() => {
    let start = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(start))
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Years),
        @time.Period::new(2, @time.Years),
        @time.Period::new(3, @time.Years),
        @time.Period::new(4, @time.Years),
        @time.Period::new(5, @time.Years),
      ],
      [
        @quotes.make_quote_handle(0.30),
        @quotes.make_quote_handle(0.27),
        @quotes.make_quote_handle(0.24),
        @quotes.make_quote_handle(0.21),
        @quotes.make_quote_handle(0.18),
      ],
    )
    let initial_max_date = curve.max_date()
    @testkit.assert_golden(curve.option_times()[0], 1.0, atol=1.0e-14, rtol=0.0)
    @observe.Settings::set(evaluation_date=Some(start.add_days(1)))
    assert_true(curve.max_date() == initial_max_date.add_days(1))
    assert_true(curve.option_tenors_in_interpolation().length() == 10)
  })
}

///|
test "abcdatmvolcurve period arrays are copied by value" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let tenors = [
      @time.Period::new(1, @time.Years),
      @time.Period::new(2, @time.Years),
      @time.Period::new(3, @time.Years),
      @time.Period::new(4, @time.Years),
      @time.Period::new(5, @time.Years),
    ]
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      tenors,
      [
        @quotes.make_quote_handle(0.30),
        @quotes.make_quote_handle(0.27),
        @quotes.make_quote_handle(0.24),
        @quotes.make_quote_handle(0.21),
        @quotes.make_quote_handle(0.18),
      ],
    )
    tenors[0].mul_assign(2)
    let exposed_tenors = curve.option_tenors()
    exposed_tenors[0].mul_assign(2)
    assert_true(curve.option_tenors()[0].length() == 1)
  })
}

///|
test "abcdatmvolcurve coefficient accessors retain the last calculation" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let first = @quotes.SimpleQuote::new(Some(0.20))
    let second = @quotes.SimpleQuote::new(Some(0.22))
    let third = @quotes.SimpleQuote::new(Some(0.24))
    let fourth = @quotes.SimpleQuote::new(Some(0.21))
    let fifth = @quotes.SimpleQuote::new(Some(0.18))
    let curve = AbcdAtmVolCurve::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      [
        @time.Period::new(1, @time.Years),
        @time.Period::new(2, @time.Years),
        @time.Period::new(3, @time.Years),
        @time.Period::new(4, @time.Years),
        @time.Period::new(5, @time.Years),
      ],
      [
        @quotes.quote_handle(first),
        @quotes.quote_handle(second),
        @quotes.quote_handle(third),
        @quotes.quote_handle(fourth),
        @quotes.quote_handle(fifth),
      ],
    )
    let previous_a = curve.a()
    second.reset()
    @testkit.assert_golden(curve.a(), previous_a, atol=0.0, rtol=0.0)
  })
}
