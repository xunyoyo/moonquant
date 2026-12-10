///|
test "units of measure render their code, including the Lot base value" {
  let unit = @commodities.UnitOfMeasure::new(
    name="Test barrels",
    code="BBL",
    unit_type=Volume,
  )
  assert_eq(Show::to_string(unit), "BBL")
  assert_eq(
    Show::to_string(@commodities.UnitOfMeasure::new()),
    "null unit of measure",
  )
  let lot = @commodities.LotUnitOfMeasure::new().as_unit_of_measure()
  assert_eq(Show::to_string(lot), "Lot")
}
