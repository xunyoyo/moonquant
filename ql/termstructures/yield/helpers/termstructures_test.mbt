// Ported from QuantLib v1.44 test-suite/termstructures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
struct TermStructureFixture {
  today : @time.Date
  settlement : @time.Date
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  curve : &@yield.YieldTermStructure
  dummy_curve : &@yield.YieldTermStructure
}

///|
fn term_structure_fixture() -> TermStructureFixture raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  // Fix the upstream wall-clock date to keep the fixture reproducible.
  let today = calendar.adjust(@time.Date::new(2024, 6, 10))
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, 2, @time.Days)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for
    (months, rate) in [
      (1, 4.581),
      (2, 4.573),
      (3, 4.557),
      (6, 4.496),
      (9, 4.490),
    ] {
    helpers.push(
      @helpers.DepositRateHelper::new(
        @quotes.Value(rate / 100.0),
        @time.Period::new(months, @time.Months),
        2,
        calendar,
        @time.ModifiedFollowing,
        true,
        day_counter,
      ),
    )
  }
  let currency : @currency.Currency = Default::default()
  let index = @indexes.IborIndex::new(
    "dummy",
    @time.Period::new(6, @time.Months),
    2,
    currency,
    calendar,
    @time.ModifiedFollowing,
    false,
    day_counter,
  )
  for
    (years, rate) in [(1, 4.54), (5, 4.99), (10, 5.47), (20, 5.89), (30, 5.96)] {
    helpers.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(rate / 100.0),
        @time.Period::new(years, @time.Years),
        calendar,
        @time.Annual,
        @time.Unadjusted,
        @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
        index,
      ),
    )
  }
  let curve = @piecewise.PiecewiseYieldCurve::new(
    settlement,
    helpers,
    day_counter,
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  let dummy_curve = @piecewise.PiecewiseYieldCurve::new(
    settlement,
    helpers,
    day_counter,
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  { today, settlement, calendar, day_counter, curve, dummy_curve, }
}

///|
test "termstructures.cpp::testReferenceChange" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let quote = @quotes.SimpleQuote::new(None)
    let curve = @yield.FlatForward::with_settlement_days(
      2,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @quotes.quote_handle(quote),
      vars.day_counter,
    )
    quote.set_value(0.03)
    let days = [10, 30, 60, 120, 360, 720]
    let expected = days.map(day => curve.discount(vars.today.add_days(day)))
    @observe.Settings::set(evaluation_date=Some(vars.today.add_days(30)))
    for i in 0..<days.length() {
      let calculated = curve.discount(vars.today.add_days(30 + days[i]))
      assert_true(@qlmath.close(expected[i], calculated))
    }
  })
}

///|
test "termstructures.cpp::testImplied" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let quote = @quotes.SimpleQuote::new(None)
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      2,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @quotes.quote_handle(quote),
      vars.day_counter,
    )
    let new_today = vars.today.add_period(@time.Period::new(3, @time.Years))
    let new_settlement = vars.calendar.advance(new_today, 2, @time.Days)
    let date = new_settlement.add_period(@time.Period::new(5, @time.Years))
    let implied : &@yield.YieldTermStructure = @yield.ImpliedTermStructure::new(
      test_yield_handle(curve),
      new_settlement,
    )
    for i in 1..<4 {
      quote.set_value(i.to_double() / 100.0)
      @testkit.assert_golden(
        curve.discount(new_settlement) * implied.discount(date),
        curve.discount(date),
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "termstructures.cpp::testImpliedObs" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let new_today = vars.today.add_period(@time.Period::new(3, @time.Years))
    let date = vars.calendar.advance(new_today, 2, @time.Days)
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let implied = @yield.ImpliedTermStructure::new(handle, date)
    let node = @observe.Observable::node(implied)
    let before = node.verify()
    handle.link_to(Some(vars.curve))
    assert_true(node.verify() > before)
  })
}

///|
test "termstructures.cpp::testFSpreaded" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let spreaded : &@yield.YieldTermStructure = @yield.ForwardSpreadedTermStructure::new(
      test_yield_handle(vars.curve),
      @quotes.make_quote_handle(0.01),
    )
    let date = @curvebase.TermStructure::reference_date(vars.curve).add_period(
      @time.Period::new(5, @time.Years),
    )
    let expected = vars.curve
      .forward_rate_dates(
        date,
        date,
        @curvebase.TermStructure::day_counter(vars.curve),
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    let actual = spreaded
      .forward_rate_dates(
        date,
        date,
        @curvebase.TermStructure::day_counter(spreaded),
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    @testkit.assert_golden(actual - 0.01, expected, atol=1.0e-10, rtol=0.0)
  })
}

///|
test "termstructures.cpp::testFSpreadedObs" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let quote = @quotes.SimpleQuote::new(Some(0.01))
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let curve = @yield.ForwardSpreadedTermStructure::new(
      handle,
      @quotes.quote_handle(quote),
    )
    let node = @observe.Observable::node(curve)
    let before = node.verify()
    handle.link_to(Some(vars.curve))
    assert_true(node.verify() > before)
    let before = node.verify()
    quote.set_value(0.005)
    assert_true(node.verify() > before)
  })
}

///|
test "termstructures.cpp::testZSpreaded" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let spreaded : &@yield.YieldTermStructure = @yield.ZeroSpreadedTermStructure::new(
      test_yield_handle(vars.curve),
      @quotes.make_quote_handle(0.01),
    )
    let date = @curvebase.TermStructure::reference_date(vars.curve).add_period(
      @time.Period::new(5, @time.Years),
    )
    let expected = vars.curve
      .zero_rate_date(
        date,
        vars.day_counter,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    let actual = spreaded
      .zero_rate_date(
        date,
        vars.day_counter,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    @testkit.assert_golden(actual - 0.01, expected, atol=1.0e-10, rtol=0.0)
  })
}

///|
test "termstructures.cpp::testZSpreadedObs" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let quote = @quotes.SimpleQuote::new(Some(0.01))
    let handle = test_yield_handle(vars.dummy_curve)
    let curve = @yield.ZeroSpreadedTermStructure::new(
      handle,
      @quotes.quote_handle(quote),
    )
    let node = @observe.Observable::node(curve)
    let before = node.verify()
    handle.link_to(Some(vars.curve))
    assert_true(node.verify() > before)
    let before = node.verify()
    quote.set_value(0.005)
    assert_true(node.verify() > before)
  })
}

///|
test "termstructures.cpp::testCreateWithNullUnderlying" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let curve = @yield.ZeroSpreadedTermStructure::new(
      handle,
      @quotes.make_quote_handle(0.01),
    )
    handle.link_to(Some(vars.curve))
    let _ = @curvebase.TermStructure::reference_date(curve)
  })
}

///|
test "termstructures.cpp::testLinkToNullUnderlying" {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let handle = test_yield_handle(vars.curve)
    let curve = @yield.ZeroSpreadedTermStructure::new(
      handle,
      @quotes.make_quote_handle(0.01),
    )
    let _ = @curvebase.TermStructure::reference_date(curve)
    handle.link_to(None)
  })
}

///|
fn check_forward_spread(
  factory : @interpolations.InterpolationFactory,
  day_offsets : Array[Int32],
  interpolation_day : Int32,
  linear : Bool,
  zero_rate : Bool,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let vars = term_structure_fixture()
    let dates = day_offsets.map(n => {
      vars.calendar.advance(vars.today, n, @time.Days)
    })
    let values = if day_offsets.length() == 2 {
      [0.02, 0.03]
    } else {
      [0.02, 0.03, 0.04]
    }
    let quotes = values.map(@quotes.make_quote_handle)
    let curve : &@yield.YieldTermStructure = @yield.InterpolatedPiecewiseForwardSpreadedTermStructure::new(
      test_yield_handle(vars.curve),
      quotes,
      dates,
      factory,
    )
    let date = vars.calendar.advance(vars.today, interpolation_day, @time.Days)
    let t = vars.day_counter.year_fraction(
      if linear {
        vars.settlement
      } else {
        vars.today
      },
      date,
    )
    if zero_rate {
      let times = dates.map(d => {
        vars.day_counter.year_fraction(vars.settlement, d)
      })
      let interpolation = @interpolations.BackwardFlat::interpolate(
        times, values,
      )
      let expected = vars.curve
        .zero_rate(
          t,
          @curvebase.Continuous,
          frequency=@time.NoFrequency,
          extrapolate=true,
        )
        .rate() +
        interpolation.primitive(t, allow_extrapolation=true) / t
      @testkit.assert_golden(
        curve
        .zero_rate(
          t,
          @curvebase.Continuous,
          frequency=@time.NoFrequency,
          extrapolate=true,
        )
        .rate(),
        expected,
        atol=1.0e-9,
        rtol=0.0,
      )
    } else {
      let spread = if linear {
        let t0 = vars.day_counter.year_fraction(vars.settlement, dates[0])
        let t1 = vars.day_counter.year_fraction(vars.settlement, dates[1])
        (0.03 - 0.02) / (t1 - t0) * (t - t0) + 0.02
      } else if day_offsets.length() == 2 {
        0.02
      } else {
        0.03
      }
      let expected = vars.curve
        .forward_rate_times(
          t,
          t,
          @curvebase.Continuous,
          frequency=@time.NoFrequency,
          extrapolate=true,
        )
        .rate() +
        spread
      @testkit.assert_golden(
        curve
        .forward_rate_times(
          t,
          t,
          @curvebase.Continuous,
          frequency=@time.NoFrequency,
          extrapolate=true,
        )
        .rate(),
        expected,
        atol=1.0e-9,
        rtol=0.0,
      )
    }
  })
}

///|
test "termstructures.cpp::testLinearInterpolationSpreadedForwardRate" {
  check_forward_spread(
    @interpolations.InterpolationFactory::without_update_flag((x, y) => {
      @interpolations.Linear::interpolate(x, y)
    }),
    [100, 150],
    120,
    true,
    false,
  )
}

///|
test "termstructures.cpp::testForwardFlatInterpolationSpreadedForwardRate" {
  check_forward_spread(
    @interpolations.InterpolationFactory::without_update_flag((x, y) => {
      @interpolations.ForwardFlat::interpolate(x, y)
    }),
    [75, 260],
    100,
    false,
    false,
  )
}

///|
test "termstructures.cpp::testBackwardFlatInterpolationSpreadedForwardRate" {
  check_forward_spread(
    @interpolations.InterpolationFactory::without_update_flag((x, y) => {
      @interpolations.BackwardFlat::interpolate(x, y)
    }),
    [100, 200, 300],
    110,
    false,
    false,
  )
}

///|
test "termstructures.cpp::testBackwardFlatInterpolationZeroRate" {
  check_forward_spread(
    @interpolations.InterpolationFactory::without_update_flag((x, y) => {
      @interpolations.BackwardFlat::interpolate(x, y)
    }),
    [100, 200, 300],
    110,
    false,
    true,
  )
}

///|
test "termstructures.cpp::testCompositeZeroYieldStructures" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2017, 11, 10)))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dates1 = [
      (2017, 11, 10),
      (2017, 11, 13),
      (2018, 2, 12),
      (2018, 5, 10),
      (2018, 8, 10),
      (2018, 11, 12),
      (2018, 12, 21),
      (2020, 1, 15),
      (2021, 3, 31),
      (2023, 2, 28),
      (2026, 12, 21),
      (2030, 1, 31),
      (2031, 2, 28),
      (2036, 3, 31),
      (2041, 2, 28),
      (2048, 2, 28),
      (2141, 12, 31),
    ].map(d => {
      let (y, m, day) = d
      @time.Date::new(y, m, day)
    })
    let rates1 = [
      0.0655823213132524, 0.0655823213132524, 0.0699455024156877, 0.0799107139233497,
      0.0813931951022577, 0.0841615820666691, 0.0501297919004145, 0.0823483583439658,
      0.0860720030924466, 0.0922887604375688, 0.10588902278996, 0.117021968693922,
      0.109824660896137, 0.109231572878364, 0.119218123236241, 0.128647300167664,
      0.0506086995288751,
    ]
    let dates2 = [
      (2017, 11, 10),
      (2017, 11, 13),
      (2017, 12, 11),
      (2018, 2, 12),
      (2018, 5, 10),
      (2022, 1, 31),
      (2023, 12, 7),
      (2025, 1, 31),
      (2028, 3, 31),
      (2033, 12, 7),
      (2038, 2, 1),
      (2046, 4, 2),
      (2051, 1, 2),
      (2141, 12, 31),
    ].map(d => {
      let (y, m, day) = d
      @time.Date::new(y, m, day)
    })
    let rates2 = [
      0.056656806197189, 0.056656806197189, 0.0419541633454473, 0.0286681050019797,
      0.0148840226959593, 0.0246680238374363, 0.0255349067810599, 0.0298907184711927,
      0.0263943927922053, 0.0291924526539802, 0.0270049276163556, 0.028775807327614,
      0.0293567711641792, 0.010518655099659,
    ]
    let curve1 = @yield.InterpolatedForwardCurve::new(
      dates1,
      rates1,
      dc,
      calendar~,
    )
    let curve2 = @yield.InterpolatedForwardCurve::new(
      dates2,
      rates2,
      dc,
      calendar~,
    )
    let compound : &@yield.YieldTermStructure = @yield.CompositeZeroYieldStructure::new(
      test_yield_handle(curve1),
      test_yield_handle(curve2),
      (x, y) => x - y,
    )
    let dates = [
      (2017, 11, 10),
      (2017, 12, 15),
      (2018, 6, 15),
      (2029, 9, 15),
      (2038, 9, 15),
      (2046, 3, 15),
      (2141, 12, 15),
    ]
    let expected = [
      0.00892551511527986, 0.0278755322562788, 0.0512001768603456, 0.0729941474263546,
      0.0778333309498459, 0.0828451659139004, 0.0503573807521742,
    ]
    for i in 0..<dates.length() {
      let (y, m, day) = dates[i]
      let actual = compound
        .zero_rate_date(@time.Date::new(y, m, day), dc, @curvebase.Continuous)
        .rate()
      @testkit.assert_golden(actual, expected[i], atol=1.0e-10, rtol=0.0)
    }
  })
}

///|
test "termstructures.cpp::testNullTimeToReference" {
  let dc = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    @time.Date::new(2023, 8, 30),
    0.02,
    dc,
  )
  let actual = curve
    .zero_rate_date(@time.Date::new(2023, 8, 31), dc, @curvebase.Continuous)
    .rate()
  @testkit.assert_golden(actual, 0.02, atol=1.0e-10, rtol=0.0)
}
