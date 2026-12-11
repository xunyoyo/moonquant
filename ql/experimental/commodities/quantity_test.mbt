// Ported from QuantLib v1.44 ql/experimental/commodities/quantity.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "Quantity default construction initializes an empty quantity" {
  let quantity : Quantity = Default::default()
  assert_true(quantity.commodityType().empty())
  assert_true(quantity.unitOfMeasure().empty())
  assert_eq(quantity.amount(), 0.0)
}

///|
test "base-unit compound assignments keep left conversion when right conversion fails" {
  let previous_conversion_type = Quantity::conversion_type()
  let previous_base_unit = Quantity::base_unit_of_measure()
  let barrel = BarrelUnitOfMeasure::new().as_unit_of_measure()
  let mb = MBUnitOfMeasure::new().as_unit_of_measure()
  let lot = LotUnitOfMeasure::new().as_unit_of_measure()
  let commodity = NullCommodityType::new().as_commodity_type()
  Quantity::set_base_unit_of_measure(barrel)
  Quantity::set_conversion_type(BaseUnitOfMeasureConversion)

  let add_left = Quantity::new(commodity, mb, 1.0)
  let add_failed = try {
    add_left.add_assign(Quantity::new(commodity, lot, 1.0))
    false
  } catch {
    _ => true
  }
  assert_true(add_failed)
  assert_true(add_left.unitOfMeasure() == barrel)
  assert_eq(add_left.amount(), 1000.0)

  let sub_left = Quantity::new(commodity, mb, 1.0)
  let sub_failed = try {
    sub_left.sub_assign(Quantity::new(commodity, lot, 1.0))
    false
  } catch {
    _ => true
  }
  assert_true(sub_failed)
  assert_true(sub_left.unitOfMeasure() == barrel)
  assert_eq(sub_left.amount(), 1000.0)

  Quantity::set_conversion_type(previous_conversion_type)
  Quantity::set_base_unit_of_measure(previous_base_unit)
}

///|
test "Quantity formats commodity, amount, and unit code" {
  let commodity = CommodityType::new(name="Heating Oil", code="HO")
  let quantity = Quantity::new(
    commodity,
    BarrelUnitOfMeasure::new().as_unit_of_measure(),
    2.0,
  )
  assert_eq(quantity.format(), "HO 2 BBL")
  assert_eq(Show::to_string(quantity), "HO 2 BBL")
}
