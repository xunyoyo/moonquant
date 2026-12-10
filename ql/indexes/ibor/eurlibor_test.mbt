///|
test "EURLibor base view preserves TARGET value and maturity dates" {
  let index = EURLibor::new(@time.Period::new(3, @time.Months))
  let fixing_date = @time.Date::new(2024, 5, 3)
  let value_date = @time.Date::new(2024, 5, 7)
  let maturity_start = @time.Date::new(2024, 2, 26)
  // TARGET is open on 27 May, the UK spring bank holiday.
  let maturity_date = @time.Date::new(2024, 5, 27)
  let base_view = index.as_ibor_index()
  assert_eq(index.value_date(fixing_date), value_date)
  assert_eq(
    @indexes.InterestRateIndex::value_date(base_view, fixing_date),
    value_date,
  )
  assert_eq(index.maturity_date(maturity_start), maturity_date)
  assert_eq(
    @indexes.InterestRateIndex::maturity_date(base_view, maturity_start),
    maturity_date,
  )
  let fixing_calendar = @curvebase.Index::fixing_calendar(base_view)
  assert_true(fixing_calendar.equal(@curvebase.Index::fixing_calendar(index)))
  assert_false(fixing_calendar.is_business_day(maturity_date))

  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let cloned = base_view.clone(forwarding)
  let cloned_concrete = index.clone(forwarding)
  assert_eq(@indexes.InterestRateIndex::family_name(cloned), "EURLibor")
  assert_eq(
    @indexes.InterestRateIndex::value_date(cloned, fixing_date),
    cloned_concrete.value_date(fixing_date),
  )
  assert_eq(
    @indexes.InterestRateIndex::maturity_date(cloned, maturity_start),
    cloned_concrete.maturity_date(maturity_start),
  )
}
