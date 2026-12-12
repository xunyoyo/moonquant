// Ported from QuantLib v1.44 test-suite/inflationcpibond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 StatPro Italia srl

///|
fn cpi_uk_market() -> (
  @time.Date,
  @time.Calendar,
  @time.DayCounter,
  @inflation.ZeroInflationIndex,
) raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.UnitedKingdom::new()),
  )
  let today = calendar.adjust(date(25, 11, 2009))
  @observe.Settings::set(evaluation_date=Some(today))
  let dc = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISDA,
  ).to_day_counter()
  let rpi = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
  month_fixings(rpi, date(1, 7, 2007), [
    206.1, 207.3, 208.0, 208.9, 209.7, 210.9, 209.8, 211.4, 212.1, 214.0, 215.1,
    216.8, 216.5, 217.2, 218.4, 217.7, 216.0, 212.9, 210.1, 211.4, 211.3, 211.5,
    212.8, 213.4, 213.4, 213.4, 214.4,
  ])
  let quotes = [
    (25, 2010, 3.0495),
    (25, 2011, 2.93),
    (26, 2012, 2.9795),
    (25, 2013, 3.029),
    (25, 2014, 3.1425),
    (25, 2015, 3.211),
    (25, 2016, 3.2675),
    (25, 2017, 3.3625),
    (25, 2018, 3.405),
    (25, 2019, 3.48),
    (25, 2021, 3.576),
    (25, 2024, 3.649),
    (26, 2029, 3.751),
    (27, 2034, 3.77225),
    (25, 2039, 3.77),
    (25, 2049, 3.734),
    (25, 2059, 3.714),
  ]
  let helpers : Array[&@termstructures.BootstrapHelper] = []
  for (day, year, rate) in quotes {
    helpers.push(
      @curves.ZeroCouponInflationSwapHelper::new(
        @quotes.handle_from_variant(Value(rate / 100.0)),
        months(2),
        date(day, 11, year),
        calendar,
        @time.ModifiedFollowing,
        dc,
        rpi,
        @inflation.Flat,
      ),
    )
  }
  let curve = @curves.PiecewiseZeroInflationCurve::new(
    today,
    rpi.last_fixing_date(),
    @time.Monthly,
    dc,
    helpers,
  )
  let handle : @observe.Handle[&@inflation.ZeroInflationTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(curve))
  (today, calendar, dc, rpi.clone(handle))
}

///|
fn cpi_fixed_schedule(
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(date(2, 10, 2007))
  .to(date(2, 10, 2052))
  .with_calendar(calendar)
  .with_tenor(months(6))
  .with_convention(convention)
  .backwards()
  .build()
}

///|
fn cpi_bond_nominal(
  today : @time.Date,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
  handle
}

///|
test "inflationcpibond.cpp::testCleanPrice" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, index) = cpi_uk_market()
    let schedule = cpi_fixed_schedule(calendar, @time.Unadjusted)
    let bond : &@bonds.Bond = @bonds.CPIBond::new(
      3,
      1000000.0,
      206.1,
      months(3),
      index,
      @inflation.Flat,
      schedule,
      [0.1],
      @daycounters.Actual365Fixed::new().to_day_counter(),
      payment_convention=@time.ModifiedFollowing,
    )
    @bonds.set_bond_pricing_engine(
      bond,
      @bonds.DiscountingBondEngine::new(
        discount_curve=cpi_bond_nominal(today, dc),
      ),
    )
    @testkit.assert_golden(
      bond.dirty_price(),
      396.47045891,
      atol=1.0e-8,
      rtol=0.0,
    )
    @testkit.assert_golden(
      bond.clean_price(),
      394.79676679,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "inflationcpibond.cpp::testCPILegWithoutBaseCPI" {
  with_inflation_test_settings(() => {
    let (today, calendar, dc, index) = cpi_uk_market()
    let nominal = cpi_bond_nominal(today, dc)
    let schedule = cpi_fixed_schedule(calendar, @time.Unadjusted)
    let build_leg = base_cpi => {
      @inflation_cashflows.CPILeg::new(schedule, index, base_cpi, months(3))
      .withSubtractInflationNominal(false)
      .withNotionals(1000000.0)
      .withFixedRatesArray([0.1])
      .withPaymentDayCounter(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      )
      .withObservationInterpolation(@inflation.Flat)
      .withPaymentAdjustment(@time.ModifiedFollowing)
      .withPaymentCalendar(calendar)
    }
    let by_date = build_leg(@base.null()).withBaseDate(date(1, 7, 2007)).build()
    let by_cpi = build_leg(206.1).build()
    let settlement = calendar.advance(
      today,
      3,
      @time.Days,
      convention=@time.ModifiedFollowing,
    )
    let clean_price = leg => {
      let npv = @core.CashFlows::npv(
        leg,
        nominal.get(),
        include_settlement_date_flows=Some(false),
        settlement_date=settlement,
        npv_date=settlement,
      )
      let accrued = @core.CashFlows::accruedAmount(
        leg,
        include_settlement_date_flows=Some(false),
        settlement_date=settlement,
      )
      (npv - accrued) * 100.0 / 1000000.0
    }
    let dated = clean_price(by_date)
    @testkit.assert_golden(dated, clean_price(by_cpi), atol=1.0e-8, rtol=0.0)
    @testkit.assert_golden(dated, 394.79676680, atol=1.0e-8, rtol=0.0)
  })
}
