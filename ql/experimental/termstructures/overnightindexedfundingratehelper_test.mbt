// Ported from QuantLib v1.44 test-suite/overnightindexedfundingratehelper.cpp.

///|
fn with_test_settings(action : () -> Unit raise) -> Unit raise {
  @observe.with_saved_settings(action) catch {
    error => fail("\{error}")
  }
}

///|
test "overnightindexedfundingratehelper.cpp::testLaggedCashFlowsAndDatedConstructor" {
  with_test_settings(fn() raise {
    let today = @time.Date::new(2025, 9, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::Settlement,
        ),
      ),
    )
    let counter = @daycounters.Actual360::new().to_day_counter()
    let projection_curve = @yield.FlatForward::with_rate(
      today,
      0.041,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let projection_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    projection_handle.link_to(Some(projection_curve))
    let sofr = @ibor.Sofr::new(forwarding=projection_handle)
    let start = @time.Date::new(2025, 10, 2)
    let end = start.add_period(@time.Period::new(2, @time.Years))
    let helper = OvernightIndexedFundingRateHelper::with_dates(
      @quotes.Value(0.003),
      start,
      end,
      calendar,
      @time.ModifiedFollowing,
      false,
      sofr.as_overnight_index(),
      @time.Period::new(3, @time.Months),
      counter,
      payment_lag=2,
      telescopic_value_dates=true,
    )
    let discount_curve = @yield.FlatForward::with_rate(
      today,
      0.047,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    helper.setTermStructure(Some(discount_curve))
    let swap = helper.swap()
    let legs = @swapbase.Swap::legs(swap)
    let overnight_leg = legs[0]
    let exchanges = legs[1]
    let expected_initial = calendar.advance(
      start,
      2,
      @time.Days,
      convention=@time.Following,
    )
    let adjusted_end = calendar.adjust(end, convention=@time.ModifiedFollowing)
    let expected_final = calendar.advance(
      adjusted_end,
      2,
      @time.Days,
      convention=@time.Following,
    )
    assert_eq(exchanges.length(), 2)
    assert_eq(@observe.Event::date(exchanges[0]), expected_initial)
    assert_eq(@observe.Event::date(exchanges[1]), expected_final)
    assert_eq(
      @observe.Event::date(overnight_leg[overnight_leg.length() - 1]),
      expected_final,
    )
    assert_eq(
      @bootstrap.BootstrapHelper::maturity_date(helper),
      calendar.adjust(end, convention=@time.ModifiedFollowing),
    )
    assert_eq(@bootstrap.BootstrapHelper::pillar_date(helper), expected_final)

    let mut overnight_npv = 0.0
    let mut annuity = 0.0
    for cf in overnight_leg {
      let coupon = @core.CashFlow::as_coupon(cf).unwrap()
      let discount = @yield.YieldTermStructure::discount(
        discount_curve,
        @core.Coupon::date(coupon),
      )
      overnight_npv += @core.CashFlow::amount(cf) * discount
      annuity += @core.Coupon::nominal(coupon) *
        @core.Coupon::accrual_period(coupon) *
        discount
    }
    let expected_margin = (
        100.0 *
        @yield.YieldTermStructure::discount(discount_curve, expected_initial) -
        100.0 *
        @yield.YieldTermStructure::discount(discount_curve, expected_final) -
        overnight_npv
      ) /
      annuity
    @testkit.assert_golden(
      helper.impliedQuote(),
      expected_margin,
      atol=1.0e-13,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedfundingratehelper.cpp::testSameDayOvernightPillar" {
  with_test_settings(fn() raise {
    let today = @time.Date::new(2026, 7, 15)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.Australia::new()),
    )
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let projection_curve = @yield.FlatForward::with_rate(today, 0.04, counter)
    let projection : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    projection.link_to(Some(projection_curve))
    let aonia = @ibor.Aonia::new(forwarding=projection).as_overnight_index()
    let margin = 0.0004
    let helper = OvernightIndexedFundingRateHelper::new(
      @quotes.Value(margin),
      @time.Period::new(1, @time.Days),
      0,
      calendar,
      @time.Following,
      false,
      aonia,
      @time.Period::new(12, @time.Months),
      counter,
      telescopic_value_dates=true,
    )
    let helpers : Array[&@bootstrap.BootstrapHelper] = [helper]
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      helpers,
      counter,
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    assert_eq(
      @bootstrap.BootstrapHelper::pillar_date(helper),
      @time.Date::new(2026, 7, 16),
    )
    let _ = @yield.YieldTermStructure::discount(
      curve,
      @bootstrap.BootstrapHelper::pillar_date(helper),
    )
    @testkit.assert_golden(
      helper.impliedQuote(),
      margin,
      atol=1.0e-11,
      rtol=0.0,
    )
  })
}

///|
test "overnightindexedfundingratehelper.cpp::testUsdCofStyleBootstrap" {
  with_test_settings(fn() raise {
    let today = @time.Date::new(2025, 9, 30)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::Settlement,
        ),
      ),
    )
    let projection_curve = @yield.FlatForward::with_rate(
      today,
      0.04,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let projection : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    projection.link_to(Some(projection_curve))
    let sofr = @ibor.Sofr::new(forwarding=projection)
    let tenors = [
      @time.Period::new(3, @time.Months),
      @time.Period::new(6, @time.Months),
      @time.Period::new(9, @time.Months),
      @time.Period::new(1, @time.Years),
      @time.Period::new(2, @time.Years),
      @time.Period::new(3, @time.Years),
      @time.Period::new(4, @time.Years),
      @time.Period::new(5, @time.Years),
      @time.Period::new(6, @time.Years),
      @time.Period::new(7, @time.Years),
      @time.Period::new(8, @time.Years),
      @time.Period::new(9, @time.Years),
      @time.Period::new(10, @time.Years),
      @time.Period::new(12, @time.Years),
      @time.Period::new(15, @time.Years),
      @time.Period::new(20, @time.Years),
      @time.Period::new(25, @time.Years),
      @time.Period::new(30, @time.Years),
      @time.Period::new(40, @time.Years),
    ]
    let margins = [
      0.0008750000, 0.0020333333, 0.0026166667, 0.0032250000, 0.0053769087, 0.0068085774,
      0.0076010466, 0.0083935157, 0.0083935157, 0.0083935157, 0.0083935157, 0.0083935157,
      0.0083935157, 0.0083935157, 0.0083935157, 0.0083935157, 0.0083935157, 0.0083935157,
      0.0083935157,
    ]
    let helpers : Array[&@bootstrap.BootstrapHelper] = []
    let funding_helpers : Array[OvernightIndexedFundingRateHelper] = []
    for i in 0..<tenors.length() {
      let helper = OvernightIndexedFundingRateHelper::new(
        @quotes.Value(margins[i]),
        tenors[i],
        2,
        calendar,
        @time.ModifiedFollowing,
        false,
        sofr.as_overnight_index(),
        @time.Period::new(3, @time.Months),
        @daycounters.Actual360::new().to_day_counter(),
        payment_lag=2,
        telescopic_value_dates=true,
      )
      helpers.push(helper)
      funding_helpers.push(helper)
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      helpers,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      traits=@piecewise.Discount,
      interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
    )
    let _ = @yield.YieldTermStructure::discount(
      curve,
      @bootstrap.BootstrapHelper::pillar_date(helpers[helpers.length() - 1]),
    )
    let start = calendar.advance(
      today,
      2,
      @time.Days,
      convention=@time.Following,
    )
    for i in 0..<tenors.length() {
      let maturity = calendar.advance_period(
        start,
        tenors[i],
        convention=@time.ModifiedFollowing,
        end_of_month=false,
      )
      let expected_pillar = calendar.advance(
        maturity,
        2,
        @time.Days,
        convention=@time.Following,
      )
      assert_eq(
        @bootstrap.BootstrapHelper::pillar_date(funding_helpers[i]),
        expected_pillar,
      )
      let calculated = funding_helpers[i].impliedQuote()
      @testkit.assert_golden(calculated, margins[i], atol=1.0e-11, rtol=0.0)
    }
  })
}
