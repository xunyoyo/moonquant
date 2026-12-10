///|
fn bonds_test_cpi_bond(
  name : String,
  schedule_calendar : @time.Calendar,
  payment_calendar : @time.Calendar?,
  observation_lag : @time.Period,
  growth_only : Bool,
) -> (@bonds.CPIBond, @inflation_index.ZeroInflationIndex) raise @base.QlError {
  let start = @time.Date::new(2024, 1, 4)
  let maturity = @time.Date::new(2025, 1, 4)
  let schedule = @schedules.Schedule::from_dates(
    [start, maturity],
    calendar=schedule_calendar,
    convention=@time.Unadjusted,
    tenor=@time.Period::new(1, @time.Years),
    end_of_month=false,
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let index = @inflation_index.ZeroInflationIndex::new(
    name,
    @indexes.USRegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    Default::default(),
  )
  let bond = match payment_calendar {
    Some(calendar) =>
      @bonds.CPIBond::new(
        0,
        100.0,
        100.0,
        observation_lag,
        index,
        @inflation_index.Flat,
        schedule,
        [0.0],
        day_counter,
        growth_only~,
        payment_calendar=calendar,
      )
    None =>
      @bonds.CPIBond::new(
        0,
        100.0,
        100.0,
        observation_lag,
        index,
        @inflation_index.Flat,
        schedule,
        [0.0],
        day_counter,
        growth_only~,
      )
  }
  (bond, index)
}

///|
test "CPI bond growth-only mode changes its final indexed redemption" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 2, 1)))
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let lag = @time.Period::new(0, @time.Months)
    let (growth_bond, growth_index) = bonds_test_cpi_bond(
      "CPI bond test growth-only index",
      calendar,
      None,
      lag,
      true,
    )
    @curvebase.Index::add_fixing(
      growth_index,
      @time.Date::new(2025, 1, 1),
      110.0,
    )
    assert_eq(
      @inflation_index.CPI::lagged_fixing(
        growth_index,
        @time.Date::new(2025, 1, 4),
        lag,
        @inflation_index.Flat,
      ),
      110.0,
    )
    let growth_bond_view : &@bonds.Bond = growth_bond
    let growth_flows = growth_bond_view.cashflows()
    assert_true(growth_bond.growthOnly())
    @testkit.assert_close_fraction(
      growth_flows[growth_flows.length() - 1].amount(),
      10.0,
      1.0e-12,
    )

    let (principal_bond, principal_index) = bonds_test_cpi_bond(
      "CPI bond test principal index",
      calendar,
      None,
      lag,
      false,
    )
    @curvebase.Index::add_fixing(
      principal_index,
      @time.Date::new(2025, 1, 1),
      110.0,
    )
    let principal_bond_view : &@bonds.Bond = principal_bond
    let principal_flows = principal_bond_view.cashflows()
    assert_false(principal_bond.growthOnly())
    @testkit.assert_close_fraction(
      principal_flows[principal_flows.length() - 1].amount(),
      110.0,
      1.0e-12,
    )
  })
}

///|
test "CPI bond copies its observation lag on input and output" {
  @observe.with_saved_settings(() => {
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let input_lag = @time.Period::new(3, @time.Months)
    let (bond, _) = bonds_test_cpi_bond(
      "CPI bond test period copy index",
      calendar,
      None,
      input_lag,
      false,
    )
    input_lag.mul_assign(2)
    let returned_lag = bond.observationLag()
    assert_eq(returned_lag.length(), 3)
    returned_lag.mul_assign(2)
    assert_eq(bond.observationLag().length(), 3)
  })
}

///|
test "CPI bond payment calendar falls back from an explicit empty calendar" {
  @observe.with_saved_settings(() => {
    let payment_calendar : &@time.CalendarImpl = @calendars.TARGET::new()
    let schedule_calendar = @time.Calendar::new(
      implementation=Some(payment_calendar),
    )
    let (bond, _) = bonds_test_cpi_bond(
      "CPI bond test empty calendar index",
      schedule_calendar,
      Some(@time.Calendar::new()),
      @time.Period::new(0, @time.Months),
      false,
    )
    let bond_view : &@bonds.Bond = bond
    let cashflows = bond_view.cashflows()
    assert_eq(
      @observe.Event::date(cashflows[cashflows.length() - 1]),
      @time.Date::new(2025, 1, 6),
    )
  })
}
