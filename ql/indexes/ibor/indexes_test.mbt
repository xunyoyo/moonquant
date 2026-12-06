// Ported from QuantLib v1.44 test-suite/indexes.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 StatPro Italia srl

///|
test "indexes.cpp::testCdiIndex" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2024, 7, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.05,
      @daycounters.Business252::new().to_day_counter(),
    )
    let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
    handle.link_to(Some(curve))
    let index = @ibor.Cdi::new(forwarding=handle)
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.Brazil::new(market=Settlement)),
    )
    let fixing_date = calendar.advance_period(
      today,
      @time.Period::new(1, @time.Months),
    )
    let forecast = index.forecast_fixing(fixing_date)
    let discount_start = @yield.YieldTermStructure::discount(curve, fixing_date)
    let end_date = calendar.advance_period(
      fixing_date,
      @time.Period::new(1, @time.Days),
    )
    let discount_end = @yield.YieldTermStructure::discount(curve, end_date)
    let approximation = @math.pow(discount_start / discount_end, 252.0) - 1.0
    assert_true((0.05127 - forecast).abs() < 1.0e-5)
    assert_true((approximation - forecast).abs() < 1.0e-6)
  })
}

///|
test "indexes.cpp::testCustomIborIndex" {
  let fixings = @calendars.BespokeCalendar::new(name="Fixings")
  let values = @calendars.BespokeCalendar::new(name="Value")
  let maturities = @calendars.BespokeCalendar::new(name="Maturity")
  let fixing_calendar = @time.Calendar::new(implementation=Some(fixings))
  let value_calendar = @time.Calendar::new(implementation=Some(values))
  let maturity_calendar = @time.Calendar::new(implementation=Some(maturities))
  fixing_calendar.add_holiday(@time.Date::new(2025, 1, 8))
  value_calendar.add_holiday(@time.Date::new(2025, 1, 21))
  maturity_calendar.add_holiday(@time.Date::new(2025, 1, 7))
  maturity_calendar.add_holiday(@time.Date::new(2025, 1, 15))
  maturity_calendar.add_holiday(@time.Date::new(2025, 4, 23))
  maturity_calendar.add_holiday(@time.Date::new(2025, 4, 30))
  let index = @ibor.CustomIborIndex::new(
    "Custom Ibor",
    @time.Period::new(3, @time.Months),
    2,
    @currencies.eur_currency(),
    fixing_calendar,
    value_calendar,
    maturity_calendar,
    @time.ModifiedFollowing,
    true,
    @daycounters.Actual360::new().to_day_counter(),
  )
  check_custom_ibor_index(
    index, fixing_calendar, value_calendar, maturity_calendar,
  )
  check_custom_ibor_index(
    index.clone(@observe.Handle::new(curve => @observe.Observable::node(curve))),
    fixing_calendar,
    value_calendar,
    maturity_calendar,
  )
}

///|
fn check_custom_ibor_index(
  index : @ibor.CustomIborIndex,
  fixing_calendar : @time.Calendar,
  value_calendar : @time.Calendar,
  maturity_calendar : @time.Calendar,
) -> Unit raise {
  assert_true(@curvebase.Index::fixing_calendar(index).equal(fixing_calendar))
  assert_true(index.value_calendar().equal(value_calendar))
  assert_true(index.maturity_calendar().equal(maturity_calendar))
  let holiday = @time.Date::new(2025, 1, 8)
  let invalid_date = Ok(index.value_date(holiday)) catch { error => Err(error) }
  guard invalid_date is Err(@base.Requirement(message)) else {
    fail("Expected a fixing-date requirement error")
  }
  assert_eq(
    message,
    "Fixing date " + Show::to_string(holiday) + " is not valid",
  )
  assert_eq(
    index.value_date(@time.Date::new(2025, 1, 7)),
    @time.Date::new(2025, 1, 9),
  )
  assert_eq(
    index.value_date(@time.Date::new(2025, 1, 13)),
    @time.Date::new(2025, 1, 16),
  )
  assert_eq(
    index.value_date(@time.Date::new(2025, 1, 20)),
    @time.Date::new(2025, 1, 23),
  )
  assert_eq(
    index.fixing_date(@time.Date::new(2025, 1, 23)),
    @time.Date::new(2025, 1, 20),
  )
  assert_eq(
    index.fixing_date(@time.Date::new(2025, 1, 16)),
    @time.Date::new(2025, 1, 14),
  )
  assert_eq(
    index.fixing_date(@time.Date::new(2025, 1, 10)),
    @time.Date::new(2025, 1, 7),
  )
  assert_eq(
    index.maturity_date(@time.Date::new(2025, 1, 23)),
    @time.Date::new(2025, 4, 24),
  )
  assert_eq(
    index.maturity_date(@time.Date::new(2025, 1, 30)),
    @time.Date::new(2025, 4, 29),
  )
  assert_eq(
    index.maturity_date(@time.Date::new(2025, 2, 28)),
    @time.Date::new(2025, 5, 31),
  )
}

///|
test "indexes.cpp::testFixingHasHistoricalFixing" {
  let manager = @curvebase.IndexManager::instance()
  manager.clear_histories()
  let three_month = @ibor.Euribor3M::new()
  let six_month_a = @ibor.Euribor6M::new()
  let six_month_b = @ibor.Euribor6M::new()
  let fixing_date = @time.Date::new(2024, 7, 1)
  @curvebase.Index::add_fixing(six_month_a, fixing_date, 0.01)
  assert_false(
    @curvebase.Index::has_historical_fixing(three_month, fixing_date),
  )
  assert_true(@curvebase.Index::has_historical_fixing(six_month_a, fixing_date))
  assert_true(@curvebase.Index::has_historical_fixing(six_month_b, fixing_date))
  manager.clear_histories()
  assert_false(
    @curvebase.Index::has_historical_fixing(three_month, fixing_date),
  )
  assert_false(
    @curvebase.Index::has_historical_fixing(six_month_a, fixing_date),
  )
  assert_false(
    @curvebase.Index::has_historical_fixing(six_month_b, fixing_date),
  )
}

///|
test "indexes.cpp::testFixingObservability" {
  let today = @time.Date::new(2024, 6, 30)
  let euribor = @ibor.Euribor6M::new()
  let bma = @indexes.BMAIndex::new()
  @curvebase.Index::clear_fixings(euribor)
  @curvebase.Index::clear_fixings(bma)
  defer @curvebase.IndexManager::instance().clear_histories()
  check_fixing_notification(@ibor.Euribor6M::new(), euribor, today, -0.003)
  check_fixing_notification(@indexes.BMAIndex::new(), bma, today, 0.01)
}

///|
fn check_fixing_notification(
  owner : &@observe.Observable,
  index : &@curvebase.Index,
  today : @time.Date,
  fixing : Double,
) -> Unit raise {
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(owner))
  let before = observer.verify()
  let mut date = today
  while !@curvebase.Index::is_valid_fixing_date(index, date) {
    date = date.add_days(1)
  }
  @curvebase.Index::add_fixing(index, date, fixing)
  assert_true(observer.verify() > before)
}

///|
test "indexes.cpp::testShirIndex" {
  let index = @ibor.Shir::new()
  let base = @indexes.InterestRateIndex::base(index)
  assert_eq(base.family_name_, "Shir")
  assert_eq(base.fixing_days_, 0)
  assert_true(base.currency_ == @currencies.ils_currency())
  let shir_calendar = @time.Calendar::new(
    implementation=Some(@calendars.Israel::new(market=SHIR)),
  )
  assert_true(@curvebase.Index::fixing_calendar(index).equal(shir_calendar))
  assert_true(
    base.day_counter_.equal(@daycounters.Actual365Fixed::new().to_day_counter()),
  )
}

///|
test "indexes.cpp::testTenorNormalization" {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let twelve_month = @indexes.IborIndex::new(
    "foo",
    @time.Period::new(12, @time.Months),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.Following,
    false,
    day_counter,
  )
  let one_year = @indexes.IborIndex::new(
    "foo",
    @time.Period::new(1, @time.Years),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.Following,
    false,
    day_counter,
  )
  assert_eq(
    @curvebase.Index::name(twelve_month),
    @curvebase.Index::name(one_year),
  )
  let date = @time.Date::new(2023, 4, 28)
  let six_days = @indexes.IborIndex::new(
    "foo",
    @time.Period::new(6, @time.Days),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.Following,
    false,
    day_counter,
  )
  let seven_days = @indexes.IborIndex::new(
    "foo",
    @time.Period::new(7, @time.Days),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.Following,
    false,
    day_counter,
  )
  assert_true(
    @indexes.InterestRateIndex::maturity_date(six_days, date) <
    @indexes.InterestRateIndex::maturity_date(seven_days, date),
  )
}
