// Ported from QuantLib v1.44 ql/experimental/commodities/unitofmeasureconversionmanager.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "all manager chaining paths preserve the default commodity type" {
  let manager = UnitOfMeasureConversionManager::instance()
  let null_commodity = NullCommodityType::new().as_commodity_type()
  let mb = MBUnitOfMeasure::new().as_unit_of_measure()
  let gallon = GallonUnitOfMeasure::new().as_unit_of_measure()
  let source_link = manager.lookup(null_commodity, mb, gallon)
  assert_true(source_link.commodityType().empty())
  let target_link = manager.lookup(null_commodity, gallon, mb)
  assert_true(target_link.commodityType().empty())

  let commodity = CommodityType::new(name="Chain Test", code="CHAIN_TEST")
  let a = UnitOfMeasure::new(name="Manager A", code="MGA", unit_type=Energy)
  let b = UnitOfMeasure::new(name="Manager B", code="MGB", unit_type=Energy)
  let c = UnitOfMeasure::new(name="Manager C", code="MGC", unit_type=Energy)
  manager.add(UnitOfMeasureConversion::new(commodity, a, b, 2.0))
  manager.add(UnitOfMeasureConversion::new(commodity, b, c, 3.0))
  let smart = manager.lookup(commodity, a, c)
  assert_true(smart.commodityType().empty())
}
