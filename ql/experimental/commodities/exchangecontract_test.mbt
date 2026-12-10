///|
test "exchange contracts iterate by expiration date" {
  let early = @time.Date::new(2026, 2, 10)
  let late = @time.Date::new(2026, 2, 11)
  let contracts : @commodities.ExchangeContracts = @sorted_map.SortedMap([])
  contracts.set(
    late,
    @commodities.ExchangeContract::new(
      code="late",
      expiration_date=late,
      underlying_start_date=late,
      underlying_end_date=late,
    ),
  )
  contracts.set(
    early,
    @commodities.ExchangeContract::new(
      code="early",
      expiration_date=early,
      underlying_start_date=early,
      underlying_end_date=early,
    ),
  )
  assert_eq(contracts.keys().collect(), [early, late])
}
