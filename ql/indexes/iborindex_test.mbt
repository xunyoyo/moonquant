///|
test "plain and overnight IborIndex views retain their default date rules" {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let plain = IborIndex::new(
    "TestIbor",
    @time.Period::new(3, @time.Months),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.ModifiedFollowing,
    true,
    day_counter,
  )
  let fixing_date = @time.Date::new(2024, 7, 2)
  let value_date = @time.Date::new(2024, 7, 4)
  let maturity_date = @time.Date::new(2024, 10, 4)
  assert_eq(
    @indexes.InterestRateIndex::value_date(plain, fixing_date),
    value_date,
  )
  assert_eq(
    @indexes.InterestRateIndex::maturity_date(plain, value_date),
    maturity_date,
  )
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let plain_clone = plain.clone(forwarding)
  assert_eq(
    @indexes.InterestRateIndex::value_date(plain_clone, fixing_date),
    value_date,
  )

  let overnight = OvernightIndex::new(
    "TestON",
    0,
    @currencies.eur_currency(),
    calendar,
    day_counter,
  )
  let overnight_view = overnight.as_ibor_index()
  let overnight_maturity = @time.Date::new(2024, 7, 3)
  assert_eq(
    @indexes.InterestRateIndex::value_date(overnight_view, fixing_date),
    fixing_date,
  )
  assert_eq(
    @indexes.InterestRateIndex::maturity_date(overnight_view, fixing_date),
    overnight_maturity,
  )
  let overnight_clone = overnight_view.clone(forwarding)
  assert_true(overnight_clone.is_overnight())
  assert_eq(
    @indexes.InterestRateIndex::maturity_date(overnight_clone, fixing_date),
    overnight_maturity,
  )
}
