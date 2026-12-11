// Ported from QuantLib v1.44 test-suite/commodityunitofmeasure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "commodityunitofmeasure.cpp::testCommodityType" {
  let commodity_type = CommodityType::new(name="Heating Oil", code="HO")
  assert_eq(commodity_type.name(), "Heating Oil")
  assert_eq(commodity_type.code(), "HO")
}
