// Ported from QuantLib v1.44 test-suite/ultimateforwardtermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Marcin Rybacki

///|
struct UltimateForwardFixture {
  settlement : @time.Date
  day_counter : @time.DayCounter
  curve_handle : @observe.Handle[&@yield.YieldTermStructure]
  curve : &@yield.YieldTermStructure
  ufr_handle : @observe.Handle[&@quotes.Quote]
  llfr_handle : @observe.Handle[&@quotes.Quote]
  first_smoothing_point : @time.Period
  alpha : Double
}

///|
fn ultimate_forward_fixture() -> UltimateForwardFixture raise @base.QlError {
  let settlement_days = 2
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.SimpleDayCounter::new().to_day_counter()
  let tenor = @time.Period::new(6, @time.Months)
  let today = @time.Date::new(2019, 3, 29)
  @observe.Settings::set(evaluation_date=Some(today))
  let settlement = calendar.advance(today, settlement_days, @time.Days)
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let index = @indexes.IborIndex::new(
    "FTK_IDX",
    tenor,
    settlement_days,
    @currencies.eur_currency(),
    calendar,
    @time.Unadjusted,
    false,
    day_counter,
    forwarding=curve_handle,
  )
  let tenors = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 12, 15, 20, 25, 30, 40, 50]
  let rates = [
    -0.00315, -0.00205, -0.00144, -0.00068, 0.00014, 0.00103, 0.00194, 0.00288, 0.00381,
    0.00471, 0.0063, 0.00808, 0.00973, 0.01035, 0.01055, 0.0103, 0.0103,
  ]
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for i in 0..<tenors.length() {
    helpers.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(rates[i]),
        @time.Period::new(tenors[i], @time.Years),
        calendar,
        @time.Annual,
        @time.Unadjusted,
        day_counter,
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
  @curvebase.TermStructure::enable_extrapolation(curve)
  curve_handle.link_to(Some(curve))
  let simple = @curvebase.InterestRate::from_rate(
    0.023,
    day_counter,
    @curvebase.Compounded,
    @time.Annual,
  )
  let ufr_rate = simple
    .equivalent_rate(@curvebase.Continuous, @time.Annual, 1.0)
    .rate()
  let ufr_quote = @quotes.SimpleQuote::new(Some(ufr_rate))
  let llfr_handle = @quotes.make_quote_handle(
    calculate_llfr(curve, settlement, day_counter),
  )
  let ufr_handle = @quotes.quote_handle(ufr_quote)
  {
    settlement,
    day_counter,
    curve_handle,
    curve,
    ufr_handle,
    llfr_handle,
    first_smoothing_point: @time.Period::new(20, @time.Years),
    alpha: 0.1,
  }
}

///|
fn calculate_llfr(
  curve : &@yield.YieldTermStructure,
  settlement : @time.Date,
  day_counter : @time.DayCounter,
) -> Double raise @base.QlError {
  let cutoff_date = settlement.add_period(@time.Period::new(20, @time.Years))
  let cutoff = @curvebase.TermStructure::time_from_reference(curve, cutoff_date)
  let weights = [(25.0, 1.0), (30.0, 0.5), (40.0, 0.25), (50.0, 0.125)]
  let mut weighted = 0.0
  for (maturity, weight) in weights {
    weighted += weight *
      @yield.YieldTermStructure::forward_rate_times(
        curve,
        cutoff,
        maturity,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
        extrapolate=true,
      ).rate()
  }
  ignore(day_counter)
  8.0 / 15.0 * weighted
}

///|
fn ufr_curve(
  vars : UltimateForwardFixture,
  rounding_digits? : Int32,
  compounding~ : @curvebase.Compounding = @curvebase.Compounded,
  frequency~ : @time.Frequency = @time.Annual,
) -> @yield.UltimateForwardTermStructure raise @base.QlError {
  @yield.UltimateForwardTermStructure::new(
    vars.curve_handle,
    vars.llfr_handle,
    vars.ufr_handle,
    vars.first_smoothing_point,
    vars.alpha,
    rounding_digits?,
    compounding~,
    frequency~,
  )
}

///|
test "ultimateforwardtermstructure.cpp::testDutchCentralBankRates" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let curve = ufr_curve(vars)
    let tenors = [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
    let expected = [
      0.00477, 0.01004, 0.01223, 0.01433, 0.01589, 0.01702, 0.01785, 0.01849, 0.01899,
      0.01939,
    ]
    for i in 0..<tenors.length() {
      let maturity = vars.settlement.add_period(
        @time.Period::new(tenors[i], @time.Years),
      )
      let actual = @yield.YieldTermStructure::zero_rate_date(
        curve,
        maturity,
        vars.day_counter,
        @curvebase.Compounded,
        frequency=@time.Annual,
      ).rate()
      @testkit.assert_golden(actual, expected[i], atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
test "ultimateforwardtermstructure.cpp::testDutchCentralBankRatesWithRounding" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let curve = ufr_curve(vars, rounding_digits=3)
    let tenors = [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
    let expected = [
      0.005, 0.01, 0.012, 0.014, 0.016, 0.017, 0.018, 0.018, 0.019, 0.019,
    ]
    for i in 0..<tenors.length() {
      let maturity = vars.settlement.add_period(
        @time.Period::new(tenors[i], @time.Years),
      )
      let actual = @yield.YieldTermStructure::zero_rate_date(
        curve,
        maturity,
        vars.day_counter,
        @curvebase.Compounded,
        frequency=@time.Annual,
      ).rate()
      @testkit.assert_golden(actual, expected[i], atol=1.0e-12, rtol=0.0)
    }
  })
}

///|
test "ultimateforwardtermstructure.cpp::testDutchCentralBankRatesWithRoundingAndContinuousCompounding" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let curve = ufr_curve(
      vars,
      rounding_digits=5,
      compounding=@curvebase.Continuous,
      frequency=@time.NoFrequency,
    )
    let tenors = [10, 20, 30, 40, 50, 60, 70, 80, 90, 100]
    let expected = [
      0.00477, 0.01002, 0.01211, 0.01417, 0.01571, 0.01683, 0.01766, 0.01829, 0.01878,
      0.01917,
    ]
    for i in 0..<tenors.length() {
      let maturity = vars.settlement.add_period(
        @time.Period::new(tenors[i], @time.Years),
      )
      let actual = @yield.YieldTermStructure::zero_rate_date(
        curve,
        maturity,
        vars.day_counter,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      ).rate()
      @testkit.assert_golden(actual, expected[i], atol=1.0e-12, rtol=0.0)
    }
  })
}

///|
test "ultimateforwardtermstructure.cpp::testExtrapolatedForward" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let llfr = @quotes.SimpleQuote::new(Some(0.0125))
    let llfr_handle = @quotes.quote_handle(llfr)
    let curve = @yield.UltimateForwardTermStructure::new(
      vars.curve_handle,
      llfr_handle,
      vars.ufr_handle,
      vars.first_smoothing_point,
      vars.alpha,
    )
    let cutoff_date = vars.settlement.add_period(vars.first_smoothing_point)
    let cutoff = @curvebase.TermStructure::time_from_reference(
      curve, cutoff_date,
    )
    let tenors = [20, 30, 40, 50, 60, 70, 80, 90, 100]
    for tenor in tenors {
      let maturity = vars.settlement.add_period(
        @time.Period::new(tenor, @time.Years),
      )
      let time = @curvebase.TermStructure::time_from_reference(curve, maturity)
      let actual = @yield.YieldTermStructure::forward_rate_times(
        curve,
        cutoff,
        time,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
        extrapolate=true,
      ).rate()
      let delta = time - cutoff
      let beta = (1.0 - @math.exp(-vars.alpha * delta)) / (vars.alpha * delta)
      let ufr = vars.ufr_handle.get().value()
      let expected = ufr + (0.0125 - ufr) * beta
      // Preserve the upstream predicate, including its NaN behavior at delta = 0.
      assert_false((actual - expected).abs() > 1.0e-10)
    }
  })
}

///|
test "ultimateforwardtermstructure.cpp::testZeroRateAtFirstSmoothingPoint" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let llfr = @quotes.make_quote_handle(0.0125)
    let curve = @yield.UltimateForwardTermStructure::new(
      vars.curve_handle,
      llfr,
      vars.ufr_handle,
      vars.first_smoothing_point,
      vars.alpha,
    )
    let cutoff_date = vars.settlement.add_period(vars.first_smoothing_point)
    let cutoff = @curvebase.TermStructure::time_from_reference(
      curve, cutoff_date,
    )
    let actual = @yield.YieldTermStructure::zero_rate(
      curve,
      cutoff,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
      extrapolate=true,
    ).rate()
    let expected = @yield.YieldTermStructure::zero_rate(
      vars.curve,
      cutoff,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
      extrapolate=true,
    ).rate()
    @testkit.assert_golden(actual, expected, atol=1.0e-10, rtol=0.0)
  })
}

///|
test "ultimateforwardtermstructure.cpp::testThatInspectorsEqualToBaseCurve" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let curve = ufr_curve(vars)
    assert_true(
      @time.DayCounter::equal(
        curve.day_counter_checked(),
        @curvebase.TermStructure::day_counter(vars.curve),
      ),
    )
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      @curvebase.TermStructure::reference_date(vars.curve),
    )
    assert_true(
      @curvebase.TermStructure::max_date(curve) !=
      @curvebase.TermStructure::max_date(vars.curve),
    )
    assert_true(
      @curvebase.TermStructure::max_time(curve) !=
      @curvebase.TermStructure::max_time(vars.curve),
    )
  })
}

///|
test "ultimateforwardtermstructure.cpp::testExceptionWhenFspLessOrEqualZero" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let zero = Ok(
      @yield.UltimateForwardTermStructure::new(
        vars.curve_handle,
        vars.llfr_handle,
        vars.ufr_handle,
        @time.Period::new(0, @time.Years),
        vars.alpha,
      ),
    ) catch {
      error => Err(error)
    }
    let negative = Ok(
      @yield.UltimateForwardTermStructure::new(
        vars.curve_handle,
        vars.llfr_handle,
        vars.ufr_handle,
        @time.Period::new(-1, @time.Years),
        vars.alpha,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(zero is Err(@base.QlError::Requirement(_)))
    assert_true(negative is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "ultimateforwardtermstructure.cpp::testObservability" {
  @observe.with_saved_settings(() => {
    let vars = ultimate_forward_fixture()
    let llfr = @quotes.SimpleQuote::new(Some(0.0125))
    let llfr_handle = @quotes.quote_handle(llfr)
    let ufr = @quotes.SimpleQuote::new(Some(0.02))
    let ufr_handle = @quotes.quote_handle(ufr)
    let curve = @yield.UltimateForwardTermStructure::new(
      vars.curve_handle,
      llfr_handle,
      ufr_handle,
      vars.first_smoothing_point,
      vars.alpha,
    )
    let node = @observe.Observable::node(curve)
    let before = node.verify()
    llfr.set_value(0.012)
    assert_true(node.verify() > before)
    let before = node.verify()
    ufr.set_value(0.019)
    assert_true(node.verify() > before)
  })
}
