// Ported from QuantLib v1.44 test-suite/constnotionalcrosscurrencyswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Paolo D'Elia

///|
fn xccy_test_curve(
  dates : Array[@time.Date],
  discounts : Array[Double],
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.InterpolatedDiscountCurve::new(
    dates, discounts, day_counter,
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn xccy_test_discount_dates() -> Array[@time.Date] raise @base.QlError {
  [
    @time.Date::new(2018, 9, 11),
    @time.Date::new(2018, 9, 14),
    @time.Date::new(2018, 9, 20),
    @time.Date::new(2018, 9, 27),
    @time.Date::new(2018, 10, 4),
    @time.Date::new(2018, 10, 15),
    @time.Date::new(2018, 11, 13),
    @time.Date::new(2018, 12, 13),
    @time.Date::new(2019, 1, 14),
    @time.Date::new(2019, 2, 13),
    @time.Date::new(2019, 3, 13),
    @time.Date::new(2019, 6, 13),
    @time.Date::new(2019, 9, 13),
    @time.Date::new(2020, 3, 13),
    @time.Date::new(2020, 9, 14),
    @time.Date::new(2021, 9, 13),
    @time.Date::new(2022, 9, 13),
    @time.Date::new(2023, 9, 13),
    @time.Date::new(2025, 9, 15),
    @time.Date::new(2028, 9, 13),
    @time.Date::new(2030, 9, 13),
    @time.Date::new(2033, 9, 13),
    @time.Date::new(2038, 9, 13),
    @time.Date::new(2043, 9, 14),
    @time.Date::new(2048, 9, 14),
    @time.Date::new(2058, 9, 13),
    @time.Date::new(2068, 9, 13),
  ]
}

///|
fn xccy_test_usd_discount_curve() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  xccy_test_curve(xccy_test_discount_dates(), [
    1.0, 0.99994666951096, 0.999627719221066, 0.999254084816959, 0.998837020905631,
    0.998176132423265, 0.99644587210048, 0.994644668243218, 0.992596634984033, 0.990636503861861,
    0.988809127958345, 0.982417991680868, 0.975723193871552, 0.96219213956104, 0.948588232418325,
    0.92279636773464, 0.898345201557914, 0.874715322269088, 0.828658611114833, 0.763030152740947,
    0.722238847877756, 0.664460629674362, 0.580288693473926, 0.510857007600479, 0.44941525649436,
    0.352389176933952, 0.28183300653329,
  ])
}

///|
fn xccy_test_gbp_discount_curve() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  xccy_test_usd_discount_curve()
}

///|
fn xccy_test_chf_discount_curve() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  xccy_test_curve(xccy_test_discount_dates(), [
    1.0, 0.99998, 0.99975, 0.99945, 0.99910, 0.99855, 0.99700, 0.99540, 0.99360,
    0.99190, 0.99030, 0.98430, 0.97800, 0.96500, 0.95200, 0.92700, 0.90300, 0.88000,
    0.83600, 0.77300, 0.73400, 0.67800, 0.59600, 0.52800, 0.46800, 0.36700, 0.29700,
  ])
}

///|
fn xccy_test_try_discount_curve() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  xccy_test_curve(
    [
      @time.Date::new(2018, 9, 11),
      @time.Date::new(2018, 10, 15),
      @time.Date::new(2018, 11, 13),
      @time.Date::new(2018, 12, 13),
      @time.Date::new(2019, 1, 14),
      @time.Date::new(2019, 2, 13),
      @time.Date::new(2019, 3, 13),
      @time.Date::new(2019, 9, 13),
      @time.Date::new(2020, 9, 14),
      @time.Date::new(2021, 9, 13),
      @time.Date::new(2022, 9, 13),
      @time.Date::new(2023, 9, 13),
      @time.Date::new(2024, 9, 13),
      @time.Date::new(2025, 9, 13),
      @time.Date::new(2026, 9, 13),
      @time.Date::new(2027, 9, 13),
      @time.Date::new(2028, 9, 13),
      @time.Date::new(2033, 9, 13),
    ],
    [
      1.0, 0.979316826759248, 0.959997676372812, 0.939987819768341, 0.917879348095857,
      0.897309447005875, 0.878377243062539, 0.76374502801031, 0.595566112318217,
      0.483132147134316, 0.402466076327945, 0.345531820837392, 0.298070398810781,
      0.264039803303106, 0.237813130821584, 0.216456097559999, 0.200289181912326,
      0.122659501286113,
    ],
  )
}

///|
fn xccy_test_projection_curve() -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  xccy_test_curve(
    [
      @time.Date::new(2018, 9, 11),
      @time.Date::new(2018, 12, 13),
      @time.Date::new(2018, 12, 19),
      @time.Date::new(2019, 3, 20),
      @time.Date::new(2019, 6, 19),
      @time.Date::new(2019, 9, 18),
      @time.Date::new(2019, 12, 18),
      @time.Date::new(2020, 3, 18),
      @time.Date::new(2020, 9, 14),
      @time.Date::new(2021, 9, 13),
      @time.Date::new(2022, 9, 13),
      @time.Date::new(2023, 9, 13),
      @time.Date::new(2024, 9, 13),
      @time.Date::new(2025, 9, 15),
      @time.Date::new(2026, 9, 14),
      @time.Date::new(2027, 9, 13),
      @time.Date::new(2028, 9, 13),
      @time.Date::new(2029, 9, 13),
      @time.Date::new(2030, 9, 13),
      @time.Date::new(2033, 9, 13),
      @time.Date::new(2038, 9, 13),
      @time.Date::new(2043, 9, 14),
      @time.Date::new(2048, 9, 14),
      @time.Date::new(2058, 9, 13),
      @time.Date::new(2068, 9, 13),
    ],
    [
      1.0, 0.994134145990132, 0.993695776146116, 0.987047992958673, 0.980016364694049,
      0.972708376777628, 0.965277162951128, 0.957799302363697, 0.943264331984248,
      0.914816470778467, 0.88764714641623, 0.861475671008934, 0.835944798717806,
      0.810833947617338, 0.78631849267276, 0.762267648509673, 0.738613627359076,
      0.715502378943932, 0.693380472578176, 0.631097994110912, 0.540797634630251,
      0.465599237331079, 0.402119473746341, 0.303129773289934, 0.23210070222569,
    ],
  )
}

///|
fn xccy_test_calendar(
  second : @time.Calendar,
  third? : @time.Calendar,
) -> @time.Calendar {
  let united_states = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.Settlement),
    ),
  )
  match third {
    Some(third_calendar) => {
      let joint = @calendars.JointCalendar::from_three(
        united_states, second, third_calendar,
      )
      @time.Calendar::new(implementation=Some(joint))
    }
    None => {
      let joint = @calendars.JointCalendar::from_two(united_states, second)
      @time.Calendar::new(implementation=Some(joint))
    }
  }
}

///|
fn xccy_test_with_capital_flows(
  flows : Array[&@cashflows.CashFlow],
  initial_amount : Double,
  final_amount : Double,
  initial_date : @time.Date,
) -> Array[&@cashflows.CashFlow] raise @base.QlError {
  let leg : Array[&@cashflows.CashFlow] = []
  leg.push(@cashflows.SimpleCashFlow::new(initial_amount, initial_date))
  for flow in flows {
    leg.push(flow)
  }
  let final_date = @observe.Event::date(flows[flows.length() - 1])
  leg.push(@cashflows.SimpleCashFlow::new(final_amount, final_date))
  leg
}

///|
fn xccy_test_start_end(
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
) -> (@time.Date, @time.Date) raise @base.QlError {
  let today = @time.Date::new(2018, 9, 11)
  @observe.Settings::set(evaluation_date=Some(today))
  let start_date = calendar.advance_period(
    today,
    @time.Period::new(2, @time.Days),
  )
  let end_date = calendar.advance_period(
    today,
    @time.Period::new(5, @time.Years),
    convention~,
  )
  (start_date, end_date)
}

///|
fn xccy_test_assert_close(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
}

///|
test "constnotionalcrosscurrencyswap.cpp::testFixFixXCCYSwapPricing" {
  @observe.with_saved_settings(() => {
    let nominal = 125000000.0
    let spot_fx = 1.22
    let calendar = xccy_test_calendar(
      @time.Calendar::new(implementation=Some(@calendars.Switzerland::new())),
    )
    let (start_date, end_date) = xccy_test_start_end(calendar, @time.Following)
    let schedule = @schedules.Schedule::new(
      start_date,
      end_date,
      @time.Period::new(3, @time.Months),
      calendar,
      @time.Following,
      @time.Following,
      @time.Forward,
      false,
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let date = calendar.adjust(schedule.front(), convention=@time.Following)
    let usd_flows = @cashflows.FixedRateLeg::new(schedule)
      .with_notional(nominal)
      .with_coupon_rate(0.0575, day_counter)
      .with_payment_adjustment(@time.Following)
      .with_payment_calendar(calendar)
      .build()
    let chf_flows = @cashflows.FixedRateLeg::new(schedule)
      .with_notional(nominal * spot_fx)
      .with_coupon_rate(0.0201, day_counter)
      .with_payment_adjustment(@time.Following)
      .with_payment_calendar(calendar)
      .build()
    let usd_leg = xccy_test_with_capital_flows(
      usd_flows,
      -nominal,
      nominal,
      date,
    )
    let chf_leg = xccy_test_with_capital_flows(
      chf_flows,
      -nominal * spot_fx,
      nominal * spot_fx,
      date,
    )
    let swap = @swaps.ConstNotionalCrossCurrencySwap::new(
      usd_leg,
      @currencies.usd_currency(),
      chf_leg,
      @currencies.chf_currency(),
    )
    let engine = DiscountingConstNotionalCrossCurrencySwapEngine::new(
      @currencies.usd_currency(),
      xccy_test_usd_discount_curve(),
      @currencies.chf_currency(),
      xccy_test_chf_discount_curve(),
      @quotes.make_quote_handle(1.0 / spot_fx),
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(swap, engine)

    let tolerance = 0.01
    xccy_test_assert_close(
      @valuation.Instrument::npv(swap),
      -21108172.67,
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_npv(swap, 0),
      -17892458.36,
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_bps(swap, 0),
      -58317.61,
      tolerance,
    )
    xccy_test_assert_close(swap.in_ccy_leg_npv(0), -17892458.36, tolerance)
    xccy_test_assert_close(swap.in_ccy_leg_bps(0), -58317.61, tolerance)
    xccy_test_assert_close(
      @swapbase.Swap::leg_npv(swap, 1),
      -3215714.30,
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_bps(swap, 1),
      58542.62,
      tolerance,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_npv(1),
      -3215714.30 * spot_fx,
      tolerance * spot_fx,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_bps(1),
      58542.62 * spot_fx,
      tolerance * spot_fx,
    )
  })
}

///|
test "constnotionalcrosscurrencyswap.cpp::testFloatFixXCCYSwapPricing" {
  @observe.with_saved_settings(() => {
    let nominal = 10000000.0
    let spot_fx = 6.4304
    let calendar = xccy_test_calendar(
      @time.Calendar::new(implementation=Some(@calendars.UnitedKingdom::new())),
      third=@time.Calendar::new(implementation=Some(@calendars.Turkey::new())),
    )
    let (start_date, end_date) = xccy_test_start_end(
      calendar,
      @time.ModifiedFollowing,
    )
    let float_schedule = @schedules.Schedule::new(
      start_date,
      end_date,
      @time.Period::new(3, @time.Months),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Backward,
      false,
    )
    let fixed_schedule = @schedules.Schedule::new(
      start_date,
      end_date,
      @time.Period::new(1, @time.Years),
      calendar,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      @time.Backward,
      false,
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let pay_convention = @time.Following
    let try_flows = @cashflows.FixedRateLeg::new(fixed_schedule)
      .with_notional(nominal * spot_fx)
      .with_coupon_rate(0.249, day_counter)
      .with_payment_adjustment(pay_convention)
      .with_payment_calendar(calendar)
      .build()
    let try_date = calendar.adjust(
      fixed_schedule.front(),
      convention=@time.ModifiedFollowing,
    )
    let try_leg = xccy_test_with_capital_flows(
      try_flows,
      -nominal * spot_fx,
      nominal * spot_fx,
      try_date,
    )
    let projection_curve = xccy_test_projection_curve()
    let usd_index : @indexes.IborIndex = @ibor.USDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=projection_curve,
    ).as_ibor_index()
    let usd_flows = @coupons_swaps.IborLeg::new(float_schedule, usd_index)
      .with_notional(nominal)
      .with_payment_adjustment(pay_convention)
      .with_payment_calendar(calendar)
      .build()
    let usd_date = calendar.adjust(
      float_schedule.front(),
      convention=@time.ModifiedFollowing,
    )
    let usd_leg = xccy_test_with_capital_flows(
      usd_flows,
      -nominal,
      nominal,
      usd_date,
    )
    let swap = @swaps.ConstNotionalCrossCurrencySwap::new(
      try_leg,
      @currencies.try_currency(),
      usd_leg,
      @currencies.usd_currency(),
    )
    let engine = DiscountingConstNotionalCrossCurrencySwapEngine::new(
      @currencies.usd_currency(),
      xccy_test_usd_discount_curve(),
      @currencies.try_currency(),
      xccy_test_try_discount_curve(),
      @quotes.make_quote_handle(1.0 / spot_fx),
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(swap, engine)

    let using_at_par = @coupons_swaps.usingAtParCoupons()
    let tolerance = 0.01
    xccy_test_assert_close(
      @valuation.Instrument::npv(swap),
      if using_at_par {
        218961.99
      } else {
        218981.99
      },
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_npv(swap, 0),
      77054.99,
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_bps(swap, 0),
      -2591.34,
      tolerance,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_npv(0),
      77054.99 * spot_fx,
      tolerance * spot_fx,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_bps(0),
      -2591.34 * spot_fx,
      tolerance * spot_fx,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_npv(swap, 1),
      if using_at_par {
        141906.99
      } else {
        141926.99
      },
      tolerance,
    )
    xccy_test_assert_close(@swapbase.Swap::leg_bps(swap, 1), 4730.19, tolerance)
    xccy_test_assert_close(
      swap.in_ccy_leg_npv(1),
      if using_at_par {
        141906.99
      } else {
        141926.99
      },
      tolerance,
    )
    xccy_test_assert_close(swap.in_ccy_leg_bps(1), 4730.19, tolerance)
  })
}

///|
test "constnotionalcrosscurrencyswap.cpp::testFloatFloatXCCYSwapPricing" {
  @observe.with_saved_settings(() => {
    let nominal = 125000000.0
    let spot_fx = 1.35
    let calendar = xccy_test_calendar(
      @time.Calendar::new(implementation=Some(@calendars.UnitedKingdom::new())),
    )
    let (start_date, end_date) = xccy_test_start_end(calendar, @time.Following)
    let schedule = @schedules.Schedule::new(
      start_date,
      end_date,
      @time.Period::new(3, @time.Months),
      calendar,
      @time.Following,
      @time.Following,
      @time.Forward,
      false,
    )
    let projection_curve = xccy_test_projection_curve()
    let usd_index : @indexes.IborIndex = @ibor.USDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=projection_curve,
    ).as_ibor_index()
    let gbp_index : @indexes.IborIndex = @ibor.GBPLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=projection_curve,
    ).as_ibor_index()
    let usd_flows = @coupons_swaps.IborLeg::new(schedule, usd_index)
      .with_notional(nominal)
      .with_payment_adjustment(@time.Following)
      .with_payment_calendar(calendar)
      .build()
    let gbp_flows = @coupons_swaps.IborLeg::new(schedule, gbp_index)
      .with_notional(nominal * spot_fx)
      .with_payment_adjustment(@time.Following)
      .with_payment_calendar(calendar)
      .build()
    let date = calendar.adjust(schedule.front())
    let usd_leg = xccy_test_with_capital_flows(
      usd_flows,
      -nominal,
      nominal,
      date,
    )
    let gbp_leg = xccy_test_with_capital_flows(
      gbp_flows,
      -nominal * spot_fx,
      nominal * spot_fx,
      date,
    )
    let swap = @swaps.ConstNotionalCrossCurrencySwap::new(
      usd_leg,
      @currencies.usd_currency(),
      gbp_leg,
      @currencies.gbp_currency(),
    )
    let engine = DiscountingConstNotionalCrossCurrencySwapEngine::new(
      @currencies.usd_currency(),
      xccy_test_usd_discount_curve(),
      @currencies.gbp_currency(),
      xccy_test_gbp_discount_curve(),
      @quotes.make_quote_handle(1.0 / spot_fx),
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(swap, engine)

    let using_at_par = @coupons_swaps.usingAtParCoupons()
    let tolerance = 0.01
    xccy_test_assert_close(@valuation.Instrument::npv(swap), 0.0, tolerance)
    xccy_test_assert_close(
      @swapbase.Swap::leg_npv(swap, 0),
      if using_at_par {
        -1773829.64
      } else {
        -1773772.22
      },
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_bps(swap, 0),
      -59127.58,
      tolerance,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_npv(0),
      if using_at_par {
        -1773829.64
      } else {
        -1773772.22
      },
      tolerance,
    )
    xccy_test_assert_close(swap.in_ccy_leg_bps(0), -59127.58, tolerance)
    xccy_test_assert_close(
      @swapbase.Swap::leg_npv(swap, 1),
      if using_at_par {
        1773829.64
      } else {
        1773772.22
      },
      tolerance,
    )
    xccy_test_assert_close(
      @swapbase.Swap::leg_bps(swap, 1),
      58317.61,
      tolerance,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_npv(1),
      (if using_at_par { 1773829.64 } else { 1773772.22 }) * spot_fx,
      tolerance * spot_fx,
    )
    xccy_test_assert_close(
      swap.in_ccy_leg_bps(1),
      58317.61 * spot_fx,
      tolerance * spot_fx,
    )
  })
}
