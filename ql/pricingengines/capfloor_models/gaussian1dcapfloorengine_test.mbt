///|
test "interest rate indexes expose optional Ibor views" {
  let ibor = @ibor.Euribor6M::new().as_ibor_index()
  let ibor_index : &@indexes.InterestRateIndex = ibor
  assert_true(@indexes.InterestRateIndex::as_ibor_index(ibor_index) is Some(_))

  let overnight = @indexes.OvernightIndex::new(
    "TestON",
    0,
    @currencies.eur_currency(),
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @daycounters.Actual360::new().to_day_counter(),
  )
  let overnight_index : &@indexes.InterestRateIndex = overnight
  assert_true(
    @indexes.InterestRateIndex::as_ibor_index(overnight_index) is Some(_),
  )

  let other : &@indexes.InterestRateIndex = @indexes.BMAIndex::new()
  assert_true(@indexes.InterestRateIndex::as_ibor_index(other) is None)
}
