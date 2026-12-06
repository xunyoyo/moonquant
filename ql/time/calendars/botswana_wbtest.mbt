// Ported from QuantLib v1.44 ql/time/calendars/botswana.cpp.
// Ported from QuantLib v1.44 ql/time/calendars/romania.cpp.
// Ported from QuantLib v1.44 ql/time/calendars/russia.cpp.
// Ported from QuantLib v1.44 ql/time/calendars/saudiarabia.cpp.
// Ported from QuantLib v1.44 ql/time/calendars/southafrica.cpp.
// Ported from QuantLib v1.44 ql/time/calendars/turkey.cpp.

///|
test "Calendar instances share overrides within the same market" {
  let pairs : Array[(&@time.CalendarImpl, &@time.CalendarImpl)] = [
    (Botswana::new(), Botswana::new()),
    (Romania::new(market=Public), Romania::new(market=Public)),
    (Romania::new(), Romania::new()),
    (Russia::new(), Russia::new()),
    (Russia::new(market=MOEX), Russia::new(market=MOEX)),
    (SaudiArabia::new(), SaudiArabia::new()),
    (SouthAfrica::new(), SouthAfrica::new()),
    (Turkey::new(), Turkey::new()),
  ]
  let date = @time.Date::new(2026, 12, 7)
  for (first_impl, second_impl) in pairs {
    let first = @time.Calendar::new(implementation=Some(first_impl))
    let second = @time.Calendar::new(implementation=Some(second_impl))
    first.reset_added_and_removed_holidays()
    assert_true(second.is_business_day(date))
    first.add_holiday(date)
    let shared = second.is_holiday(date)
    second.remove_holiday(date)
    let restored = first.is_business_day(date)
    first.reset_added_and_removed_holidays()
    assert_true(shared)
    assert_true(restored)
  }
}

///|
test "Different calendar markets have independent overrides" {
  let pairs : Array[(&@time.CalendarImpl, &@time.CalendarImpl)] = [
    (Romania::new(market=Public), Romania::new(market=BVB)),
    (Russia::new(market=Settlement), Russia::new(market=MOEX)),
  ]
  let date = @time.Date::new(2026, 12, 7)
  for (first_impl, second_impl) in pairs {
    let first = @time.Calendar::new(implementation=Some(first_impl))
    let second = @time.Calendar::new(implementation=Some(second_impl))
    first.reset_added_and_removed_holidays()
    second.reset_added_and_removed_holidays()
    first.add_holiday(date)
    let independent = second.is_business_day(date)
    first.reset_added_and_removed_holidays()
    assert_true(independent)
  }
}
