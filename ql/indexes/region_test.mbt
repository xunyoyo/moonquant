///|
test "region names and codes" {
  let regions : Array[(@indexes.Region, String, String)] = [
    (@indexes.Region::AustraliaRegion, "Australia", "AU"),
    (@indexes.Region::EURegion, "EU", "EU"),
    (@indexes.Region::FranceRegion, "France", "FR"),
    (@indexes.Region::UKRegion, "UK", "UK"),
    (@indexes.Region::USRegion, "USA", "US"),
    (@indexes.Region::ZARegion, "South Africa", "ZA"),
    (@indexes.Region::CustomRegion("", ""), "", ""),
    (@indexes.Region::CustomRegion("  Québec  ", "xY"), "  Québec  ", "xY"),
  ]
  for row in regions {
    let (region, name, code) = row
    assert_eq(region.name(), name)
    assert_eq(region.code(), code)
  }
}

///|
test "region equality uses the exact name" {
  let builtin = @indexes.Region::USRegion
  let same_name = @indexes.Region::CustomRegion("USA", "other")
  let same_code = @indexes.Region::CustomRegion("usa", "US")
  assert_true(builtin == same_name)
  assert_true(same_name == builtin)
  assert_false(builtin != same_name)
  assert_false(builtin == same_code)
  assert_true(builtin != same_code)
}
