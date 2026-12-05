///|
test "null commodity compares with its commodity base value" {
  let null = @commodities.NullCommodityType::new()
  let other = @commodities.CommodityType::new(name="Other", code="<NULL>")
  let base_value = null.as_commodity_type()
  assert_true(base_value == other)
  assert_true(!(base_value != other))
}
