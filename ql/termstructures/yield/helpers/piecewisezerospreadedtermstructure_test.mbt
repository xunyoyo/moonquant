// Ported from QuantLib v1.44 test-suite/piecewisezerospreadedtermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 StatPro Italia srl

///|
struct ZeroSpreadFixture {
  calendar : @time.Calendar
  today : @time.Date
  settlement_date : @time.Date
  day_counter : @time.DayCounter
  curve : &@yield.YieldTermStructure
  handle : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn zero_spread_fixture() -> ZeroSpreadFixture raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let today = @time.Date::new(2009, 6, 9)
  let settlement_date = calendar.advance(today, 2, @time.Days)
  @observe.Settings::set(evaluation_date=Some(today))
  let days = [13, 41, 75, 165, 256, 345, 524, 703]
  let dates = [settlement_date]
  for n in days {
    dates.push(calendar.advance(today, n, @time.Days))
  }
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.InterpolatedZeroCurve::new(
    dates,
    [0.035, 0.035, 0.033, 0.034, 0.034, 0.036, 0.037, 0.039, 0.040],
    day_counter,
  )
  let handle = test_yield_handle(curve)
  { calendar, today, settlement_date, day_counter, curve, handle, }
}

///|
fn ZeroSpreadFixture::dates(
  self : ZeroSpreadFixture,
  offsets : ArrayView[(Int32, @time.TimeUnit)],
) -> Array[@time.Date] raise @base.QlError {
  offsets.map(offset => self.calendar.advance(self.today, offset.0, offset.1))
}

///|
fn test_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn zero_spread_rate(
  curve : &@yield.YieldTermStructure,
  t : Double,
) -> Double raise @base.QlError {
  curve.zero_rate(t, @curvebase.Continuous).rate()
}

///|
test "piecewisezerospreadedtermstructure.cpp::testFlatInterpolationLeft" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(8, @time.Months), (15, @time.Months)])
    let quotes = [0.02, 0.03].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
    )
    let date = vars.calendar.advance(vars.today, 6, @time.Months)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.02
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testFlatInterpolationRight" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(8, @time.Months), (15, @time.Months)])
    let quotes = [0.02, 0.03].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
    )
    @curvebase.TermStructure::enable_extrapolation(curve)
    let date = vars.calendar.advance(vars.today, 20, @time.Months)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.03
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testLinearInterpolationMultipleSpreads" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([
      (90, @time.Days),
      (150, @time.Days),
      (30, @time.Months),
      (40, @time.Months),
    ])
    let quotes = [0.02, 0.02, 0.035, 0.04].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
    )
    let date = vars.calendar.advance(vars.today, 120, @time.Days)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.02
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testForwardFlatInterpolation" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(75, @time.Days), (260, @time.Days)])
    let quotes = [0.02, 0.03].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
      interpolator=@interpolations.InterpolationFactory::with_update_flag((
        x,
        y,
        update,
      ) => @interpolations.ForwardFlat::interpolate(x, y, update~)),
    )
    let date = vars.calendar.advance(vars.today, 100, @time.Days)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.02
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testBackwardFlatInterpolation" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([
      (100, @time.Days),
      (200, @time.Days),
      (300, @time.Days),
    ])
    let quotes = [0.02, 0.03, 0.04].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
      interpolator=@interpolations.InterpolationFactory::with_update_flag((
        x,
        y,
        update,
      ) => @interpolations.BackwardFlat::interpolate(x, y, update~)),
    )
    let date = vars.calendar.advance(vars.today, 110, @time.Days)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.03
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testDefaultInterpolation" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(75, @time.Days), (160, @time.Days)])
    let quotes = [0.02, 0.02].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
    )
    let date = vars.calendar.advance(vars.today, 100, @time.Days)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.02
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testSetInterpolationFactory" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([
      (8, @time.Months),
      (15, @time.Months),
      (25, @time.Months),
    ])
    let quotes = [0.02, 0.03, 0.01].map(@quotes.make_quote_handle)
    let cubic = @interpolations.Cubic::new(
      approximation=@interpolations.Spline,
      monotonic=false,
    )
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
      interpolator=@interpolations.InterpolationFactory::with_update_flag((
        x,
        y,
        update,
      ) => cubic.interpolate(x, y, update~)),
    )
    let date = vars.calendar.advance(vars.today, 11, @time.Months)
    let t = vars.day_counter.year_fraction(vars.today, date)
    let expected = zero_spread_rate(vars.curve, t) + 0.026065770863
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testLinearInterpolation" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(100, @time.Days), (150, @time.Days)])
    let quotes = [0.02, 0.03].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
    )
    let date = vars.calendar.advance(vars.today, 120, @time.Days)
    let slope = (0.03 - 0.02) /
      vars.day_counter.year_fraction(dates[0], dates[1])
    let expected = slope * vars.day_counter.year_fraction(dates[0], date) +
      0.054
    let t = vars.day_counter.year_fraction(vars.settlement_date, date)
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      expected,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testMaxDate" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(8, @time.Months), (15, @time.Months)])
    let quotes = [0.02, 0.03].map(@quotes.make_quote_handle)
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
    )
    let expected = @curvebase.TermStructure::max_date(vars.curve)
    assert_eq(
      @curvebase.TermStructure::max_date(curve),
      if expected < dates[1] {
        expected
      } else {
        dates[1]
      },
    )
  })
}

///|
test "piecewisezerospreadedtermstructure.cpp::testQuoteChanging" {
  @observe.with_saved_settings(() => {
    let vars = zero_spread_fixture()
    let dates = vars.dates([(100, @time.Days), (150, @time.Days)])
    let spread2 = @quotes.SimpleQuote::new(Some(0.03))
    let quotes = [
      @quotes.make_quote_handle(0.02),
      @quotes.quote_handle(spread2),
    ]
    let curve = @yield.InterpolatedPiecewiseZeroSpreadedTermStructure::new(
      vars.handle,
      quotes,
      dates,
      interpolator=@interpolations.InterpolationFactory::with_update_flag((
        x,
        y,
        update,
      ) => @interpolations.BackwardFlat::interpolate(x, y, update~)),
    )
    let date = vars.calendar.advance(vars.today, 120, @time.Days)
    let t = vars.day_counter.year_fraction(vars.settlement_date, date)
    let base_rate = zero_spread_rate(vars.curve, t)
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      base_rate + 0.03,
      atol=1.0e-9,
      rtol=0.0,
    )
    spread2.set_value(0.025)
    @testkit.assert_golden(
      zero_spread_rate(curve, t),
      base_rate + 0.025,
      atol=1.0e-9,
      rtol=0.0,
    )
  })
}
