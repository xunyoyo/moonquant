///|
test "built-in Lot and custom Lot are independent in both construction orders" {
  let registry = units_of_measure.val
  let previous = registry.get("Lot")
  defer (match previous {
    Some(data) => registry.set("Lot", data)
    None => registry.remove("Lot")
  })

  registry.remove("Lot")
  let custom_first = UnitOfMeasure::new(
    name="Lot",
    code="CUSTOM",
    unit_type=Mass,
  )
  let builtin_second = LotUnitOfMeasure::new()
  assert_eq(custom_first.code(), "CUSTOM")
  assert_true(custom_first.unit_type() == Mass)
  assert_eq(builtin_second.name(), "Lot")
  assert_eq(builtin_second.code(), "Lot")
  assert_true(builtin_second.unit_type() == Quantity)

  registry.remove("Lot")
  let builtin_first = LotUnitOfMeasure::new()
  let custom_second = UnitOfMeasure::new(
    name="Lot",
    code="CUSTOM",
    unit_type=Mass,
  )
  assert_eq(custom_second.code(), "CUSTOM")
  assert_true(custom_second.unit_type() == Mass)
  assert_eq(builtin_first.code(), "Lot")
  assert_true(builtin_first.unit_type() == Quantity)
}
