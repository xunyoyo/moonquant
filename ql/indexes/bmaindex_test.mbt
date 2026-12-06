// Ported from QuantLib v1.44 ql/indexes/bmaindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Roland Lichters

///|
test "BMA holiday fixing, maturity and schedule" {
  let index = @indexes.BMAIndex::new()
  let june27 = @time.Date::from_month(2018, @time.June, 27)
  let july3 = @time.Date::from_month(2018, @time.July, 3)
  let july4 = july3.add_days(1)
  let july5 = july4.add_days(1)
  let july6 = july5.add_days(1)
  let july11 = july4.add_days(7)
  assert_true(index.is_valid_fixing_date(june27))
  assert_false(index.is_valid_fixing_date(july4))
  assert_true(index.is_valid_fixing_date(july5))
  assert_false(index.is_valid_fixing_date(july6))
  assert_eq(@indexes.InterestRateIndex::value_date(index, july5), july6)
  assert_eq(index.maturity_date(july6), july11.add_days(1))
  assert_eq(index.fixing_schedule(july3, july5).dates(), [june27, july5, july11])
}

///|
test "BMA forecast uses the relinked curve and the actual weekly accrual" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::from_month(2018, @time.July, 3)
    @observe.Settings::set(evaluation_date=Some(today))
    let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let index = @indexes.BMAIndex::new(forwarding=handle)
    let forwarding = index.forwarding_term_structure()
    let fixing_date = today.add_days(2)
    assert_true(forwarding.empty())
    let result = Ok(@curvebase.Index::fixing(index, fixing_date)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Requirement(message)) &&
      message.contains("null term structure set to this instance of BMA"),
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, dc,
    )
    handle.link_to(Some(curve))
    assert_false(forwarding.empty())
    let start = today.add_days(3)
    let end = today.add_days(9)
    let accrual = 6.0 / 365.0
    let discount_start = @yield.YieldTermStructure::discount(curve, start)
    let discount_end = @yield.YieldTermStructure::discount(curve, end)
    @testkit.assert_golden(
      @curvebase.Index::fixing(index, fixing_date),
      (discount_start / discount_end - 1.0) / accrual,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}
