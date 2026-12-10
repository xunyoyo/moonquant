///|
fn bonds_test_schedule(
  dates : Array[@time.Date],
  calendar : @time.Calendar,
  tenor : @time.Period,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.Schedule::from_dates(
    dates,
    calendar~,
    convention=@time.Unadjusted,
    tenor~,
    end_of_month=false,
  )
}

///|
test "bond payment calendars fall back from explicit empty calendars" {
  @observe.with_saved_settings(() => {
    let payment_calendar : &@time.CalendarImpl = @calendars.TARGET::new()
    let schedule_calendar = @time.Calendar::new(
      implementation=Some(payment_calendar),
    )
    let start = @time.Date::new(2024, 1, 4)
    let maturity = @time.Date::new(2025, 1, 4)
    let schedule = bonds_test_schedule(
      [start, maturity],
      schedule_calendar,
      @time.Period::new(1, @time.Years),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let empty_calendar = @time.Calendar::new()
    let bond : &@bonds.Bond = @bonds.FixedRateBond::new(
      0,
      100.0,
      schedule,
      [0.05],
      day_counter,
      payment_convention=@time.Following,
      payment_calendar=empty_calendar,
    )
    let cashflows = bond.cashflows()
    assert_eq(
      @observe.Event::date(cashflows[cashflows.length() - 1]),
      @time.Date::new(2025, 1, 6),
    )
  })
}

///|
test "fixed and floating bonds allow reissuance after the first payment" {
  @observe.with_saved_settings(() => {
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = bonds_test_schedule(
      [
        @time.Date::new(2025, 1, 1),
        @time.Date::new(2025, 7, 1),
        @time.Date::new(2026, 1, 1),
        @time.Date::new(2026, 7, 1),
        @time.Date::new(2027, 1, 1),
      ],
      calendar,
      @time.Period::new(6, @time.Months),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let fixed_result = Ok(
      @bonds.FixedRateBond::new(
        0,
        100.0,
        schedule,
        [0.05],
        day_counter,
        issue_date=@time.Date::new(2025, 8, 1),
      ),
    ) catch {
      error => Err(error)
    }
    let fixed = match fixed_result {
      Ok(value) => value
      Err(error) => {
        println(error.message())
        fail("fixed bond construction failed")
      }
    }
    let index = @indexes.IborIndex::new(
      "Fixed-rate bond test reissue index",
      @time.Period::new(6, @time.Months),
      2,
      Default::default(),
      calendar,
      @time.Following,
      false,
      day_counter,
    )
    let floating_result = Ok(
      @bonds.FloatingRateBond::new(
        0,
        100.0,
        schedule,
        index,
        day_counter,
        issue_date=@time.Date::new(2025, 8, 1),
      ),
    ) catch {
      error => Err(error)
    }
    let floating = match floating_result {
      Ok(value) => value
      Err(error) => {
        println(error.message())
        fail("floating bond construction failed")
      }
    }
    ignore(fixed)
    ignore(floating)
  })
}

///|
test "fixed bond cash flows do not directly invalidate bond pricing" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let schedule = bonds_test_schedule(
      [today, @time.Date::new(2025, 1, 1)],
      calendar,
      @time.Period::new(1, @time.Years),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let fixed : &@bonds.Bond = @bonds.FixedRateBond::new(
      0,
      100.0,
      schedule,
      [0.05],
      day_counter,
    )
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, day_counter,
    )
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    handle.link_to(Some(curve))
    let engine = @bonds.DiscountingBondEngine::new(discount_curve=handle)
    @bonds.set_bond_pricing_engine(fixed, engine)
    let first_npv = @valuation.Instrument::npv(fixed)
    let coupon = fixed.cashflows()[0]
    @observe.Observable::node(coupon).touch()
    assert_true(@valuation.Instrument::is_calculated(fixed))
    assert_eq(@valuation.Instrument::npv(fixed), first_npv)
    @valuation.Instrument::deep_update(fixed)
    assert_false(@valuation.Instrument::is_calculated(fixed))
  })
}
