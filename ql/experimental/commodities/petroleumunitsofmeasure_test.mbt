///|
test "named custom units and petroleum units have independent definitions" {
  let custom = @commodities.UnitOfMeasure::new(
    name="Barrels",
    code="custom",
    unit_type=Energy,
  )
  let barrel = @commodities.BarrelUnitOfMeasure::new().as_unit_of_measure()
  assert_eq(custom.code(), "custom")
  assert_eq(barrel.code(), "BBL")
  assert_true(barrel.unit_type() == Volume)
  assert_true(barrel.triangulation_unit_of_measure().empty())
  let tonne = @commodities.MTUnitOfMeasure::new()
  assert_eq(tonne.code(), "MT")
  assert_true(tonne.unit_type() == Mass)
  assert_true(tonne.triangulation_unit_of_measure().empty())
  for
    (unit, code) in [
      (@commodities.MBUnitOfMeasure::new().as_unit_of_measure(), "MB"),
      (@commodities.GallonUnitOfMeasure::new().as_unit_of_measure(), "GAL"),
      (@commodities.LitreUnitOfMeasure::new().as_unit_of_measure(), "l"),
      (@commodities.KilolitreUnitOfMeasure::new().as_unit_of_measure(), "kl"),
      (
        @commodities.TokyoKilolitreUnitOfMeasure::new().as_unit_of_measure(),
        "KL_tk",
      ),
    ] {
    assert_eq(unit.code(), code)
    assert_true(unit.unit_type() == Volume)
    assert_true(unit.triangulation_unit_of_measure() == barrel)
  }
}
