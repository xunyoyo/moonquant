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
}
