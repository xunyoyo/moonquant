// Ported from QuantLib v1.44 test-suite/sofrfutures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Roy Zywina
// Copyright (C) 2018 StatPro Italia srl

///|
fn with_sofr_fixings(f : (@indexes.OvernightIndex) -> Unit raise) -> Unit raise {
  let index = @ibor.Sofr::new().as_overnight_index()
  let name = @curvebase.Index::name(index)
  let manager = @curvebase.IndexManager::instance()
  let saved = if manager.has_history(name) {
    Some(manager.get_history(name))
  } else {
    None
  }
  defer (match saved {
    Some(history) => manager.set_history(name, history)
    None => @curvebase.Index::clear_fixings(index)
  })
  @curvebase.Index::clear_fixings(index)
  f(index)
}

///|
fn sofr_futures_bootstrap(
  today : @time.Date,
  quotes : ArrayView[(@time.Frequency, @time.Month, Int32, Double)],
) -> @piecewise.PiecewiseYieldCurve raise @base.QlError {
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for row in quotes {
    let (frequency, month, year, price) = row
    helpers.push(
      @helpers.SofrFutureRateHelper::new(
        @quotes.Value(price),
        month,
        year,
        frequency,
      ),
    )
  }
  @piecewise.PiecewiseYieldCurve::new(
    today,
    helpers,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::Linear,
  )
}

///|
test "sofrfutures.cpp::testBootstrap" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2018, 10, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    with_sofr_fixings(index => {
      let fixings = [
        (1, 0.0222),
        (2, 0.022),
        (3, 0.022),
        (4, 0.0218),
        (5, 0.0216),
        (9, 0.0215),
        (10, 0.0215),
        (11, 0.0217),
        (12, 0.0218),
        (15, 0.0221),
        (16, 0.0218),
        (17, 0.0218),
        (18, 0.0219),
        (19, 0.0219),
        (22, 0.0218),
        (23, 0.0217),
        (24, 0.0218),
        (25, 0.0219),
      ]
      for row in fixings {
        let (day, rate) = row
        @curvebase.Index::add_fixing(
          index,
          @time.Date::new(2018, 10, day),
          rate,
        )
      }
      let curve = sofr_futures_bootstrap(today, [
        (@time.Monthly, @time.October, 2018, 97.8175),
        (@time.Monthly, @time.November, 2018, 97.770),
        (@time.Monthly, @time.December, 2018, 97.685),
        (@time.Monthly, @time.January, 2019, 97.595),
        (@time.Monthly, @time.February, 2019, 97.590),
        (@time.Monthly, @time.March, 2019, 97.525),
        (@time.Quarterly, @time.March, 2019, 97.440),
        (@time.Quarterly, @time.June, 2019, 97.295),
        (@time.Quarterly, @time.September, 2019, 97.220),
        (@time.Quarterly, @time.December, 2019, 97.170),
        (@time.Quarterly, @time.March, 2020, 97.160),
        (@time.Quarterly, @time.June, 2020, 97.165),
        (@time.Quarterly, @time.September, 2020, 97.175),
      ])
      let sofr = @ibor.Sofr::new(forwarding=test_yield_handle(curve)).as_overnight_index()
      let convexity = @quotes.SimpleQuote::new(None)
      let future = @forwards.OvernightIndexFuture::new(
        sofr,
        @time.Date::new(2019, 3, 20),
        @time.Date::new(2019, 6, 19),
        convexity_adjustment=@quotes.quote_handle(convexity),
      )
      for adjustment in [0.0, 0.1] {
        convexity.set_value(adjustment)
        let expected_price = 100.0 * (1.0 - (0.0256 + adjustment))
        @testkit.assert_golden(
          @valuation.Instrument::npv(future),
          expected_price,
          atol=1.0e-9,
          rtol=0.0,
        )
      }
    })
  })
}

///|
test "sofrfutures.cpp::testBootstrapWithJuneteenth" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 6, 27)
    @observe.Settings::set(evaluation_date=Some(today))
    with_sofr_fixings(index => {
      for day in [18, 20, 21, 24, 25, 26, 27] {
        @curvebase.Index::add_fixing(index, @time.Date::new(2024, 6, day), 0.02)
      }
      let curve = sofr_futures_bootstrap(today, [
        (@time.Quarterly, @time.June, 2024, 97.220),
        (@time.Quarterly, @time.September, 2024, 97.170),
        (@time.Quarterly, @time.December, 2024, 97.160),
        (@time.Quarterly, @time.March, 2025, 97.165),
        (@time.Quarterly, @time.June, 2025, 97.175),
      ])
      let sofr = @ibor.Sofr::new(forwarding=test_yield_handle(curve)).as_overnight_index()
      let future = @forwards.OvernightIndexFuture::new(
        sofr,
        @time.Date::new(2024, 6, 19),
        @time.Date::new(2024, 9, 18),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(future),
        97.220,
        atol=1.0e-9,
        rtol=0.0,
      )
    })
  })
}

///|
test "sofrfutures.cpp::testCompoundedRateWithHolidayMaturity" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 6, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    with_sofr_fixings(_ => {
      let curve = @yield.FlatForward::new(
        today,
        @quotes.make_quote_handle(0.0),
        day_counter=@daycounters.Actual360::new().to_day_counter(),
      )
      let sofr = @ibor.Sofr::new(forwarding=test_yield_handle(curve)).as_overnight_index()
      let value_date = @time.Date::new(2024, 6, 17)
      let maturity_date = @time.Date::new(2024, 6, 19) // Juneteenth
      let previous_fixing = 0.03
      let todays_fixing = 0.09
      @curvebase.Index::add_fixing(sofr, value_date, previous_fixing)
      @curvebase.Index::add_fixing(sofr, today, todays_fixing)
      let future = @forwards.OvernightIndexFuture::new(
        sofr, value_date, maturity_date,
      )
      let dc = @indexes.InterestRateIndex::day_counter(sofr)
      let compound_factor = (
          1.0 + previous_fixing * dc.year_fraction(value_date, today)
        ) *
        (1.0 + todays_fixing * dc.year_fraction(today, maturity_date))
      let expected_rate = (compound_factor - 1.0) /
        dc.year_fraction(value_date, maturity_date)
      let expected_price = 100.0 * (1.0 - expected_rate)
      @testkit.assert_golden(
        @valuation.Instrument::npv(future) - expected_price,
        0.0,
        atol=1.0e-12,
        rtol=0.0,
      )
    })
  })
}

///|
test "sofrfutures.cpp::testPillarDates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 3, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let price = @quotes.make_quote_handle(99.0)
    let index = @ibor.Sofr::new().as_overnight_index()
    let value_date = @time.Date::new(2024, 3, 20)
    let maturity_date = @time.Date::new(2024, 6, 20)
    let default_helper = @helpers.OvernightIndexFutureRateHelper::new(
      price, value_date, maturity_date, index,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(default_helper),
      maturity_date,
    )
    let maturity_helper = @helpers.OvernightIndexFutureRateHelper::new(
      price,
      value_date,
      maturity_date,
      index,
      pillar=@termstructures.MaturityDate,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(maturity_helper),
      maturity_date,
    )
    let custom = @time.Date::new(2024, 4, 20)
    let custom_helper = @helpers.OvernightIndexFutureRateHelper::new(
      price,
      value_date,
      maturity_date,
      index,
      pillar=@termstructures.CustomDate,
      custom_pillar_date=custom,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(custom_helper),
      custom,
    )
    let bad_custom = @time.Date::new(2024, 7, 20)
    let failure = Ok(
      @helpers.OvernightIndexFutureRateHelper::new(
        price,
        value_date,
        maturity_date,
        index,
        pillar=@termstructures.CustomDate,
        custom_pillar_date=bad_custom,
      ),
    ) catch {
      error => Err(error)
    }
    guard failure is Err(error) else {
      fail("expected custom pillar after maturity to raise QlError")
    }
    assert_true(error.message().contains("after end of reference period"))
    let sofr_custom = @time.Date::new(2024, 7, 15)
    let sofr_helper = @helpers.SofrFutureRateHelper::new(
      @quotes.ExistingHandle(price),
      @time.June,
      2024,
      @time.Quarterly,
      pillar=@termstructures.CustomDate,
      custom_pillar_date=sofr_custom,
    )
    assert_eq(
      @termstructures.BootstrapHelper::pillar_date(sofr_helper),
      sofr_custom,
    )
  })
}

///|
test "sofrfutures.cpp::testOvernightIndexFutureRateHelperNotification" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2018, 10, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    let helper = @helpers.OvernightIndexFutureRateHelper::new(
      @quotes.make_quote_handle(97.52),
      @time.Date::new(2019, 3, 20),
      @time.Date::new(2019, 6, 19),
      @ibor.Sofr::new().as_overnight_index(),
    )
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      [helper as &@termstructures.BootstrapHelper],
      @daycounters.Actual360::new().to_day_counter(),
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(helper))
    let before = flag.verify()
    let _ = curve.nodes()
    assert_eq(flag.verify(), before)
  })
}

///|
test "sofrfutures.cpp::testHelperFuture" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2018, 10, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    let helper = @helpers.SofrFutureRateHelper::new(
      @quotes.Value(97.8175),
      @time.October,
      2018,
      @time.Monthly,
    )
    // The concrete return type guarantees the non-null future required in C++.
    let future = helper.future()
    assert_eq(future.value_date(), @time.Date::new(2018, 10, 1))
    assert_eq(future.maturity_date(), @time.Date::new(2018, 11, 1))
    assert_eq(
      future.value_date(),
      @termstructures.BootstrapHelper::earliest_date(helper),
    )
    assert_eq(
      @curvebase.Index::name(future.overnight_index()),
      @curvebase.Index::name(@ibor.Sofr::new()),
    )
  })
}
