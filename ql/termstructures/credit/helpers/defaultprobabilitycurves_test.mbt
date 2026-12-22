// Ported from QuantLib v1.44 test-suite/defaultprobabilitycurves.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008, 2009 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
fn cds_test_discount_curve(
  today : @time.Date,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(
    Some(
      @yield.FlatForward::with_rate(
        today,
        0.06,
        @daycounters.Actual360::new().to_day_counter(),
      ),
    ),
  )
  handle
}

///|
fn cds_spread_helpers(
  today : @time.Date,
  quotes : Array[Double],
  tenors : Array[Int32],
  settlement_days~ : Int32 = 1,
) -> Array[&@termstructures.BootstrapHelper] raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let discount_curve = cds_test_discount_curve(today)
  let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for i in 0..<quotes.length() {
    let helper = SpreadCdsHelper::new(
      @quotes.Value(quotes[i]),
      @time.Period::new(tenors[i], @time.Years),
      settlement_days,
      calendar,
      @time.Quarterly,
      @time.Following,
      @time.TwentiethIMM,
      day_counter,
      0.4,
      discount_curve,
    )
    let erased : &@termstructures.BootstrapHelper = helper
    helpers.push(erased)
  }
  helpers
}

///|
fn cds_upfront_helpers(
  today : @time.Date,
  quotes : Array[Double],
  tenors : Array[Int32],
) -> Array[&@termstructures.BootstrapHelper] raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let discount_curve = cds_test_discount_curve(today)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let last_day_counter = @daycounters.Actual360::new(include_last_day=true).to_day_counter()
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for i in 0..<quotes.length() {
    let helper = UpfrontCdsHelper::new(
      @quotes.Value(quotes[i]),
      0.05,
      @time.Period::new(tenors[i], @time.Years),
      1,
      calendar,
      @time.Quarterly,
      @time.ModifiedFollowing,
      @time.CDS,
      day_counter,
      0.4,
      discount_curve,
      last_period_day_counter=last_day_counter,
    )
    let erased : &@termstructures.BootstrapHelper = helper
    helpers.push(erased)
  }
  helpers
}

///|
fn assert_cds_spread_bootstrap(
  today : @time.Date,
  traits : @credit_term.DefaultCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
) -> Unit raise {
  let quotes = [0.005, 0.006, 0.007, 0.009]
  let tenors = [1, 2, 3, 5]
  let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let helpers = cds_spread_helpers(today, quotes, tenors)
  let curve = @credit_term.PiecewiseDefaultCurve::new(
    today,
    helpers,
    day_counter,
    traits~,
    interpolator~,
  )
  ignore(curve.data())
  for helper in helpers {
    let error = helper.quote_error() catch {
      error => {
        assert_true(false, msg=error.message())
        0.0
      }
    }
    assert_true(error.abs() <= 1.0e-6, msg=error.to_string())
  }
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(curve))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let discount = cds_test_discount_curve(today)
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(include_todays_cash_flows=Some(true))
    let protection_start = today.add_days(1)
    for i, years in tenors {
      let tenor = @time.Period::new(years, @time.Years)
      let start = calendar.adjust(protection_start, convention=@time.Following)
      let schedule = @schedules.Schedule::new(
        start,
        today.add_period(tenor),
        @time.Period::from_frequency(@time.Quarterly),
        calendar,
        @time.Following,
        @time.Unadjusted,
        @time.TwentiethIMM,
        false,
      )
      let cds = @credit_inst.CreditDefaultSwap::new(
        @base.Buyer,
        1.0,
        quotes[i],
        schedule,
        @time.Following,
        day_counter,
        protection_start~,
      )
      cds.set_pricing_engine(
        @credit_engine.MidPointCdsEngine::new(probability, 0.4, discount),
      )
      @testkit.assert_golden(cds.fairSpread(), quotes[i], atol=1.0e-6, rtol=0.0)
    }
  })
}

///|
fn assert_cds_upfront_bootstrap(
  today : @time.Date,
  traits : @credit_term.DefaultCurveTraits,
  interpolator : &@piecewise.BootstrapInterpolator,
) -> Unit raise {
  let quotes = [0.01, 0.02, 0.04, 0.06]
  let tenors = [2, 3, 5, 7]
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let helpers = cds_upfront_helpers(today, quotes, tenors)
  let curve = @credit_term.PiecewiseDefaultCurve::new(
    today,
    helpers,
    @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
    traits~,
    interpolator~,
  )
  ignore(curve.data())
  for helper in helpers {
    let error = helper.quote_error() catch {
      error => {
        assert_true(false, msg=error.message())
        0.0
      }
    }
    assert_true(error.abs() <= 1.0e-6, msg=error.to_string())
  }
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(curve))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let discount = cds_test_discount_curve(today)
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(include_todays_cash_flows=Some(true))
    let protection_start = today.add_days(1)
    for i, years in tenors {
      let tenor = @time.Period::new(years, @time.Years)
      let end_date = @credit_inst.cdsMaturity(today, tenor, @time.CDS)
      let schedule = @schedules.Schedule::new(
        protection_start,
        end_date,
        @time.Period::from_frequency(@time.Quarterly),
        calendar,
        @time.ModifiedFollowing,
        @time.Unadjusted,
        @time.CDS,
        false,
      )
      let upfront_date = calendar.advance(
        today,
        3,
        @time.Days,
        convention=@time.ModifiedFollowing,
      )
      let cds = @credit_inst.CreditDefaultSwap::with_upfront(
        @base.Buyer,
        1.0,
        quotes[i],
        0.05,
        schedule,
        @time.ModifiedFollowing,
        day_counter,
        protection_start~,
        upfront_date~,
        last_period_day_counter=@daycounters.Actual360::new(
          include_last_day=true,
        ).to_day_counter(),
      )
      cds.set_pricing_engine(
        @credit_engine.MidPointCdsEngine::new(
          probability,
          0.4,
          discount,
          include_settlement_date_flows=true,
        ),
      )
      @testkit.assert_golden(
        cds.fairUpfront(),
        quotes[i],
        atol=1.0e-6,
        rtol=0.0,
      )
    }
  })
}

///|
test "defaultprobabilitycurves.cpp::testDefaultProbability" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = @credit_term.FlatHazardRate::with_reference_date(
      today,
      @quotes.ExistingHandle(
        @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.01))),
      ),
      @daycounters.Actual360::new().to_day_counter(),
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let tolerance = 1.0e-10
    let mut start_date = today
    let mut end_date = today
    for _ in 0..<20 {
      start_date = end_date
      end_date = calendar.advance(end_date, 1, @time.Years)
      let p_start = @credit_term.DefaultProbabilityTermStructure::default_probability(
        curve, start_date,
      )
      let p_end = @credit_term.DefaultProbabilityTermStructure::default_probability(
        curve, end_date,
      )
      let between = @credit_term.DefaultProbabilityTermStructure::default_probability_between_dates(
        curve, start_date, end_date,
      )
      @testkit.assert_golden(between, p_end - p_start, atol=tolerance, rtol=0.0)
      let t1 = @daycounters.Actual360::new().year_fraction(today, start_date)
      let t2 = @daycounters.Actual360::new().year_fraction(today, end_date)
      @testkit.assert_golden(
        @credit_term.DefaultProbabilityTermStructure::default_probability_time(
          curve, t2,
        ),
        p_end,
        atol=tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(
        @credit_term.DefaultProbabilityTermStructure::default_probability_between_times(
          curve, t1, t2,
        ),
        between,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "defaultprobabilitycurves.cpp::testFlatHazardRate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = @credit_term.FlatHazardRate::with_reference_date(
      today,
      @quotes.ExistingHandle(
        @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.01))),
      ),
      @daycounters.Actual360::new().to_day_counter(),
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let mut end_date = today
    for _ in 0..<20 {
      end_date = calendar.advance(end_date, 1, @time.Years)
      let time = @daycounters.Actual360::new().year_fraction(today, end_date)
      let expected = 1.0 - @core_math.exp(-0.01 * time)
      @testkit.assert_golden(
        @credit_term.DefaultProbabilityTermStructure::default_probability_time(
          curve, time,
        ),
        expected,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  })
}

///|
test "defaultprobabilitycurves.cpp::testFlatHazardConsistency" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_todays_cash_flows=Some(true),
    )
    assert_cds_spread_bootstrap(
      today,
      @credit_term.HazardRate,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    assert_cds_upfront_bootstrap(
      today,
      @credit_term.HazardRate,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
  })
}

///|
test "defaultprobabilitycurves.cpp::testFlatDensityConsistency" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_todays_cash_flows=Some(true),
    )
    assert_cds_spread_bootstrap(
      today,
      @credit_term.DefaultDensity,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    assert_cds_upfront_bootstrap(
      today,
      @credit_term.DefaultDensity,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
  })
}

///|
test "defaultprobabilitycurves.cpp::testLinearDensityConsistency" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_todays_cash_flows=Some(true),
    )
    assert_cds_spread_bootstrap(
      today,
      @credit_term.DefaultDensity,
      @piecewise.StandardBootstrapInterpolator::Linear,
    )
    assert_cds_upfront_bootstrap(
      today,
      @credit_term.DefaultDensity,
      @piecewise.StandardBootstrapInterpolator::Linear,
    )
  })
}

///|
test "defaultprobabilitycurves.cpp::testLogLinearSurvivalConsistency" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_todays_cash_flows=Some(true),
    )
    assert_cds_spread_bootstrap(
      today,
      @credit_term.SurvivalProbability,
      @piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    assert_cds_upfront_bootstrap(
      today,
      @credit_term.SurvivalProbability,
      @piecewise.StandardBootstrapInterpolator::LogLinear,
    )
  })
}

///|
test "defaultprobabilitycurves.cpp::testSingleInstrumentBootstrap" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let helpers = cds_spread_helpers(today, [0.005], [2], settlement_days=0)
    let curve = @credit_term.PiecewiseDefaultCurve::new(
      today,
      helpers,
      @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
      traits=@credit_term.HazardRate,
      interpolator=@piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    @observe.LazyObjectBehavior::recalculate(curve)
    assert_eq(curve.dates().length(), 2)
  })
}

///|
test "defaultprobabilitycurves.cpp::testUpfrontBootstrap" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_todays_cash_flows=Some(false),
    )
    assert_cds_upfront_bootstrap(
      today,
      @credit_term.HazardRate,
      @piecewise.StandardBootstrapInterpolator::BackwardFlat,
    )
    assert_eq(
      @observe.Settings::current().include_todays_cash_flows(),
      Some(false),
    )
  })
}

///|
fn cds_jump_ratio(
  today : @time.Date,
  jumps : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates : Array[@time.Date],
  time : Double,
) -> (Double, Double) raise {
  let dates = [today, today.add_days(3650)]
  let rates = [0.02, 0.02]
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let yield_curve = @yield.InterpolatedZeroCurve::new(
    dates,
    rates,
    day_counter,
    jumps~,
    jump_dates~,
    interpolator=@piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::Linear,
    ),
  )
  let credit_curve = @credit_term.InterpolatedHazardRateCurve::new(
    dates,
    rates,
    day_counter,
    jumps~,
    jump_dates~,
    interpolator=@piecewise.BootstrapInterpolator::factory(
      @piecewise.StandardBootstrapInterpolator::Linear,
    ),
  )
  let bare = @core_math.exp(-0.02 * time)
  (
    @yield.YieldTermStructure::discount_time(yield_curve, time) / bare,
    @credit_term.DefaultProbabilityTermStructure::survival_probability_time(
      credit_curve, time,
    ) /
    bare,
  )
}

///|
test "defaultprobabilitycurves.cpp::testJumps" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 6, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let q = @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.99)))
    let (past_yield, past_credit) = cds_jump_ratio(
      today,
      [q],
      [today.sub_days(30)],
      1.0,
    )
    @testkit.assert_close_percent(past_yield, 1.0, 1.0e-10)
    @testkit.assert_close_percent(past_credit, past_yield, 1.0e-10)
    let (reference_yield, reference_credit) = cds_jump_ratio(
      today,
      [q],
      [today],
      1.0,
    )
    @testkit.assert_close_percent(reference_yield, 1.0, 1.0e-10)
    @testkit.assert_close_percent(reference_credit, reference_yield, 1.0e-10)
    let a = @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.90)))
    let b = @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.95)))
    let (unsorted_yield, unsorted_credit) = cds_jump_ratio(
      today,
      [a, b],
      [today.add_days(5 * 365), today.add_days(365)],
      2.0,
    )
    @testkit.assert_close_percent(unsorted_yield, 0.95, 1.0e-10)
    @testkit.assert_close_percent(unsorted_credit, unsorted_yield, 1.0e-10)
    let (inside_yield, inside_credit) = cds_jump_ratio(
      today,
      [q],
      [today.add_days(180)],
      1.0,
    )
    @testkit.assert_close_percent(inside_yield, 0.99, 1.0e-10)
    @testkit.assert_close_percent(inside_credit, inside_yield, 1.0e-10)
  })
}

///|
test "defaultprobabilitycurves.cpp::testIterativeBootstrapRetries" {
  @observe.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2020, 4, 1)
    @observe.Settings::set(evaluation_date=Some(asof))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let discount = @yield.InterpolatedDiscountCurve::new(
      [
        @time.Date::new(2020, 4, 1),
        @time.Date::new(2020, 4, 2),
        @time.Date::new(2020, 4, 14),
        @time.Date::new(2020, 4, 21),
        @time.Date::new(2020, 4, 28),
        @time.Date::new(2020, 5, 6),
        @time.Date::new(2020, 6, 5),
        @time.Date::new(2020, 7, 7),
        @time.Date::new(2020, 8, 5),
        @time.Date::new(2020, 9, 8),
        @time.Date::new(2020, 10, 7),
        @time.Date::new(2020, 11, 5),
        @time.Date::new(2020, 12, 7),
        @time.Date::new(2021, 1, 6),
        @time.Date::new(2021, 2, 5),
        @time.Date::new(2021, 3, 5),
        @time.Date::new(2021, 4, 7),
        @time.Date::new(2022, 4, 4),
        @time.Date::new(2023, 4, 3),
        @time.Date::new(2024, 4, 3),
        @time.Date::new(2025, 4, 3),
        @time.Date::new(2027, 4, 5),
        @time.Date::new(2030, 4, 3),
        @time.Date::new(2035, 4, 3),
        @time.Date::new(2040, 4, 3),
        @time.Date::new(2050, 4, 4),
      ],
      [
        1.000000000, 0.999955835, 0.999931070, 0.999914629, 0.999902799, 0.999887990,
        0.999825782, 0.999764392, 0.999709076, 0.999647785, 0.999594638, 0.999536198,
        0.999483093, 0.999419291, 0.999379417, 0.999324981, 0.999262356, 0.999575101,
        0.996135441, 0.995228348, 0.989366687, 0.979271200, 0.961150726, 0.926265361,
        0.891640651, 0.839314063,
      ],
      day_counter,
    )
    let usd : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    usd.link_to(Some(discount))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    )
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    let spreads = [
      2.957980250, 3.076933100, 2.944524520, 2.844498960, 2.769234420, 2.713474100,
    ]
    let tenors = [
      @time.Period::new(6, @time.Months),
      ..Array::makei(5, i => @time.Period::new(i + 1, @time.Years)),
    ]
    for i, spread in spreads {
      helpers.push(
        SpreadCdsHelper::new(
          @quotes.Value(spread),
          tenors[i],
          1,
          calendar,
          @time.Quarterly,
          @time.Following,
          @time.CDS2015,
          @daycounters.Actual360::new().to_day_counter(),
          0.035,
          usd,
          last_period_day_counter=@daycounters.Actual360::new(
            include_last_day=true,
          ).to_day_counter(),
        ),
      )
    }
    let test_date = @time.Date::new(2020, 12, 21)
    for
      (bootstrap, expected) in [
        (
          @piecewise.IterativeBootstrap::new(),
          "1st iteration: failed at 1st alive instrument",
        ),
        (
          @piecewise.IterativeBootstrap::new(
            max_attempts=5,
            max_factor=1.0,
            min_factor=10.0,
          ),
          "1st iteration: failed at 3rd alive instrument",
        ),
      ] {
      let curve : &@credit_term.DefaultProbabilityTermStructure = @credit_term.PiecewiseDefaultCurve::new(
        asof,
        helpers,
        day_counter,
        traits=@credit_term.SurvivalProbability,
        interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
        bootstrap~,
      )
      let result = Ok(curve.survival_probability(test_date)) catch {
        error => Err(error)
      }
      guard result is Err(error) else { fail(expected) }
      assert_true(error.message().contains(expected), msg=error.message())
    }
    let bootstrap = @piecewise.IterativeBootstrap::new(
      max_attempts=5,
      max_factor=1.0,
      min_factor=10.0,
      dont_throw=true,
      dont_throw_steps=2,
    )
    let curve = @credit_term.PiecewiseDefaultCurve::new(
      asof,
      helpers,
      day_counter,
      traits=@credit_term.SurvivalProbability,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
      bootstrap~,
    )
    let default_curve : &@credit_term.DefaultProbabilityTermStructure = curve
    assert_true(
      @credit_term.DefaultProbabilityTermStructure::survival_probability(
        default_curve, test_date,
      ) >
      0.0,
    )
  })
}

///|
test "upfront helper rolls protection, settlement and the ISDA pillar on a date update" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let counter = @daycounters.Actual360::new().to_day_counter()
    let helper = UpfrontCdsHelper::new(
      @quotes.Value(0.02),
      0.05,
      @time.Period::new(5, @time.Years),
      1,
      calendar,
      @time.Quarterly,
      @time.ModifiedFollowing,
      @time.CDS2015,
      counter,
      0.4,
      cds_test_discount_curve(today),
      model=@credit_inst.ISDA,
    )
    let cds : &CdsHelper = helper
    assert_true(cds.swap() is None)
    let probability = @credit_term.FlatHazardRate::with_reference_date(
      today,
      @quotes.Value(0.03),
      counter,
    )
    cds.setTermStructure(Some(probability))
    let original = helper.swap().unwrap()
    assert_true(original.protectionStartDate() == today.add_days(1))
    let next_date = @time.Date::new(2024, 7, 5)
    @observe.Settings::set(evaluation_date=Some(next_date))
    let maturity = @credit_inst.cdsMaturity(
      next_date,
      @time.Period::new(5, @time.Years),
      @time.CDS2015,
    )
    assert_true(
      @termstructures.BootstrapHelper::pillar_date(helper) ==
      calendar.adjust(maturity, convention=@time.ModifiedFollowing).add_days(1),
    )
    let rolled = helper.swap().unwrap()
    assert_true(rolled.protectionStartDate() == next_date.add_days(1))
    assert_true(
      rolled.upfrontPayment().date() ==
      calendar.advance(
        next_date,
        3,
        @time.Days,
        convention=@time.ModifiedFollowing,
      ),
    )
    assert_true(physical_equal(rolled, cds.swap().unwrap()))
    @termstructures.RelativeDateBootstrapHelper::update(cds)
    assert_false(physical_equal(rolled, cds.swap().unwrap()))
  })
}
