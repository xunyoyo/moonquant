// Ported from QuantLib v1.44 test-suite/constnotionalcrosscurrencybasisswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Paolo D'Elia

///|
fn cross_currency_test_curve(
  nodes : Array[(Int32, Int32, Int32, Double)],
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let dates = []
  let discounts = []
  for node in nodes {
    let (year, month, day, discount) = node
    dates.push(@time.Date::new(year, month, day))
    discounts.push(discount)
  }
  let curve : &@yield.YieldTermStructure = @yield.InterpolatedDiscountCurve::new(
    dates,
    discounts,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn cross_currency_usd_discount() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  cross_currency_test_curve([
    (2018, 9, 11, 1.0),
    (2018, 9, 14, 0.99994666951096),
    (2018, 9, 20, 0.999627719221066),
    (2018, 9, 27, 0.999254084816959),
    (2018, 10, 4, 0.998837020905631),
    (2018, 10, 15, 0.998176132423265),
    (2018, 11, 13, 0.99644587210048),
    (2018, 12, 13, 0.994644668243218),
    (2019, 1, 14, 0.992596634984033),
    (2019, 2, 13, 0.990636503861861),
    (2019, 3, 13, 0.988809127958345),
    (2019, 6, 13, 0.982417991680868),
    (2019, 9, 13, 0.975723193871552),
    (2020, 3, 13, 0.96219213956104),
    (2020, 9, 14, 0.948588232418325),
    (2021, 9, 13, 0.92279636773464),
    (2022, 9, 13, 0.898345201557914),
    (2023, 9, 13, 0.874715322269088),
    (2025, 9, 15, 0.828658611114833),
    (2028, 9, 13, 0.763030152740947),
    (2030, 9, 13, 0.722238847877756),
    (2033, 9, 13, 0.664460629674362),
    (2038, 9, 13, 0.580288693473926),
    (2043, 9, 14, 0.510857007600479),
    (2048, 9, 14, 0.44941525649436),
    (2058, 9, 13, 0.352389176933952),
    (2068, 9, 13, 0.28183300653329),
  ])
}

///|
fn cross_currency_usd_projection() -> @observe.Handle[
  &@yield.YieldTermStructure,
] raise @base.QlError {
  cross_currency_test_curve([
    (2018, 9, 11, 1.0),
    (2018, 12, 13, 0.994134145990132),
    (2018, 12, 19, 0.993695776146116),
    (2019, 3, 20, 0.987047992958673),
    (2019, 6, 19, 0.980016364694049),
    (2019, 9, 18, 0.972708376777628),
    (2019, 12, 18, 0.965277162951128),
    (2020, 3, 18, 0.957799302363697),
    (2020, 9, 14, 0.943264331984248),
    (2021, 9, 13, 0.914816470778467),
    (2022, 9, 13, 0.88764714641623),
    (2023, 9, 13, 0.861475671008934),
    (2024, 9, 13, 0.835944798717806),
    (2025, 9, 15, 0.810833947617338),
    (2026, 9, 14, 0.78631849267276),
    (2027, 9, 13, 0.762267648509673),
    (2028, 9, 13, 0.738613627359076),
    (2029, 9, 13, 0.715502378943932),
    (2030, 9, 13, 0.693380472578176),
    (2033, 9, 13, 0.631097994110912),
    (2038, 9, 13, 0.540797634630251),
    (2043, 9, 14, 0.465599237331079),
    (2048, 9, 14, 0.402119473746341),
    (2058, 9, 13, 0.303129773289934),
    (2068, 9, 13, 0.23210070222569),
  ])
}

///|
// The GBP and USD curve nodes are identical in the original fixture.
fn cross_currency_test_calendar(
  include_turkey~ : Bool = false,
) -> @time.Calendar {
  let us = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::Settlement,
      ),
    ),
  )
  let uk = @time.Calendar::new(
    implementation=Some(@calendars.UnitedKingdom::new()),
  )
  let joint = if include_turkey {
    let turkey = @time.Calendar::new(
      implementation=Some(@calendars.Turkey::new()),
    )
    @calendars.JointCalendar::from_three(us, uk, turkey)
  } else {
    @calendars.JointCalendar::from_two(us, uk)
  }
  @time.Calendar::new(implementation=Some(joint))
}

///|
fn cross_currency_test_schedule(
  today : @time.Date,
  calendar : @time.Calendar,
  tenor : @time.Period,
) -> @schedules.Schedule raise @base.QlError {
  let start = calendar.advance(calendar.adjust(today), 2, @time.Days)
  let end = start.add_period(@time.Period::new(5, @time.Years))
  @schedules.Schedule::new(
    start,
    end,
    tenor,
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Backward,
    false,
  )
}

///|
fn check_basis_swap_pricing(
  overnight : Bool,
  expected_npv : Double,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2018, 9, 11)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let schedule = cross_currency_test_schedule(
      today,
      cross_currency_test_calendar(),
      @time.Period::new(3, @time.Months),
    )
    let usd_projection = cross_currency_usd_projection()
    let gbp_projection = cross_currency_usd_projection()
    let (pay_index, rec_index) = if overnight {
      (
        @ibor.Sonia::new(forwarding=gbp_projection)
        .as_overnight_index()
        .as_ibor_index(),
        @ibor.Sofr::new(forwarding=usd_projection)
        .as_overnight_index()
        .as_ibor_index(),
      )
    } else {
      let tenor = @time.Period::new(3, @time.Months)
      (
        @ibor.GBPLibor::new(tenor, forwarding=gbp_projection).as_ibor_index(),
        @ibor.USDLibor::new(tenor, forwarding=usd_projection).as_ibor_index(),
      )
    }
    let usd = @currencies.usd_currency()
    let gbp = @currencies.gbp_currency()
    let swap = @swaps.ConstNotionalCrossCurrencyBasisSwap::new(
      1.0e7,
      gbp,
      schedule,
      pay_index,
      0.0,
      1.0,
      1.0e7,
      usd,
      schedule,
      rec_index,
      0.0,
      1.0,
      pay_lookback_days=if overnight { 0 } else { @base.null() },
      rec_lookback_days=if overnight { 0 } else { @base.null() },
      pay_lockout_days=if overnight { 3 } else { 0 },
      rec_lockout_days=if overnight { 2 } else { 0 },
    )
    let engine = local_cross_currency_engine(
      usd,
      cross_currency_usd_discount(),
      gbp,
      cross_currency_usd_discount(),
      1.0,
    )
    @swaps.set_cross_currency_swap_pricing_engine(swap, engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(swap),
      expected_npv,
      atol=0.01,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @swap.Swap::leg_bps(swap, 0),
      -4670.170509677384,
      atol=0.01,
      rtol=0.0,
    )
  })
}

///|
test "constnotionalcrosscurrencybasisswap.cpp::testBasisXCCYSwapPricing" {
  check_basis_swap_pricing(false, 0.0)
}

///|
test "constnotionalcrosscurrencybasisswap.cpp::testBasisONXCCYSwapPricing" {
  check_basis_swap_pricing(true, 0.26367734931409)
}
