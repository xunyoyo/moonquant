// Ported from QuantLib v1.44 ql/indexes/ibor/libor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2005, 2006, 2008 StatPro Italia srl

///|
test "libor::value_date_adjusts_on_london_and_us_joint_calendars" {
  let fixing_date = @time.Date::new(2024, 7, 2)
  let financial_center_impl : &@time.CalendarImpl = @calendars.UnitedStates::new(
    market=@calendars.UnitedStatesMarket::Settlement,
  )
  let financial_center = @time.Calendar::new(
    implementation=Some(financial_center_impl),
  )
  let index = Libor::new(
    "USDLibor",
    @time.Period::new(3, @time.Months),
    2,
    @currencies.usd_currency(),
    financial_center,
    @daycounters.Actual360::new().to_day_counter(),
  )

  let london_date = @curvebase.Index::fixing_calendar(index).advance(
    fixing_date,
    2,
    @time.Days,
  )
  assert_eq(london_date, @time.Date::new(2024, 7, 4))
  assert_eq(index.value_date(fixing_date), @time.Date::new(2024, 7, 5))
  assert_true(
    Libor::joint_calendar(index).is_business_day(@time.Date::new(2024, 7, 5)),
  )
  let base_view = index.as_ibor_index()
  assert_eq(
    @indexes.InterestRateIndex::value_date(base_view, fixing_date),
    index.value_date(fixing_date),
  )
  let value_date = @time.Date::new(2024, 4, 4)
  let maturity_date = @time.Date::new(2024, 7, 5)
  assert_eq(index.maturity_date(value_date), maturity_date)
  assert_eq(
    @indexes.InterestRateIndex::maturity_date(base_view, value_date),
    maturity_date,
  )
  assert_true(
    @curvebase.Index::fixing_calendar(base_view).equal(
      @curvebase.Index::fixing_calendar(index),
    ),
  )
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  forwarding.link_to(
    Some(
      @yield.FlatForward::with_rate(
        @time.Date::new(2024, 4, 1),
        0.05,
        @daycounters.Actual360::new().to_day_counter(),
      ),
    ),
  )
  let cloned = base_view.clone(forwarding)
  let cloned_concrete = index.clone(forwarding)
  let cloned_value_date = @indexes.InterestRateIndex::value_date(
    cloned, fixing_date,
  )
  assert_eq(cloned_value_date, cloned_concrete.value_date(fixing_date))
  assert_eq(cloned.maturity_date(value_date), maturity_date)
  let rate_view = @indexes.InterestRateIndex::forecast_fixing(
    cloned, fixing_date,
  )
  let rate_concrete = @indexes.InterestRateIndex::forecast_fixing(
    cloned_concrete, fixing_date,
  )
  assert_eq(rate_view, rate_concrete)
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(fixing_date.add_days(-1)))
    assert_eq(@curvebase.Index::fixing(cloned, fixing_date), rate_concrete)
  })
}
