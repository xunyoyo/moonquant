// Ported from QuantLib v1.44 test-suite/commodityunitofmeasure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "UnitOfMeasureConversion default construction initializes its public state" {
  let conversion : UnitOfMeasureConversion = Default::default()
  assert_true(conversion.commodityType().empty())
  assert_true(conversion.source().empty())
  assert_true(conversion.target().empty())
  assert_eq(conversion.conversionFactor(), 0.0)
  assert_eq(conversion.type_(), Direct)
  assert_eq(conversion.code(), "")
}

///|
test "chained conversions have an empty commodity type" {
  let commodity = CommodityType::new(name="Heating Oil", code="HO")
  let a = UnitOfMeasure::new(name="Chain A", code="CHA", unit_type=Energy)
  let b = UnitOfMeasure::new(name="Chain B", code="CHB", unit_type=Energy)
  let c = UnitOfMeasure::new(name="Chain C", code="CHC", unit_type=Energy)
  let first = UnitOfMeasureConversion::new(commodity, a, b, 2.0)
  let second = UnitOfMeasureConversion::new(commodity, b, c, 3.0)
  let chained = UnitOfMeasureConversion::chain(first, second)
  assert_true(chained.commodityType().empty())
}

///|
test "commodityunitofmeasure.cpp::testDirect" {
  let manager = UnitOfMeasureConversionManager::instance()
  let commodity = NullCommodityType::new().as_commodity_type()
  // MB to BBL, with the reverse direct lookup exercised by the upstream case.
  let mb = MBUnitOfMeasure::new().as_unit_of_measure()
  let barrel = BarrelUnitOfMeasure::new().as_unit_of_measure()
  let actual = UnitOfMeasureConversion::new(commodity, mb, barrel, 1000.0).convert(
    Quantity::new(commodity, mb, 1000.0),
  )
  let calculated = manager
    .lookup(commodity, barrel, mb, type_=Direct)
    .convert(Quantity::new(commodity, mb, 1000.0))
  assert_true(close(actual, calculated))

  // BBL to Gallon.
  let gallon = GallonUnitOfMeasure::new().as_unit_of_measure()
  let actual = UnitOfMeasureConversion::new(commodity, barrel, gallon, 42.0).convert(
    Quantity::new(commodity, gallon, 1000.0),
  )
  let calculated = manager
    .lookup(commodity, barrel, gallon, type_=Direct)
    .convert(Quantity::new(commodity, gallon, 1000.0))
  assert_true(close(actual, calculated))

  // BBL to Litre.
  let litre = LitreUnitOfMeasure::new().as_unit_of_measure()
  let actual = UnitOfMeasureConversion::new(commodity, barrel, litre, 158.987).convert(
    Quantity::new(commodity, litre, 1000.0),
  )
  let calculated = manager
    .lookup(commodity, barrel, litre, type_=Direct)
    .convert(Quantity::new(commodity, litre, 1000.0))
  assert_true(close(actual, calculated))

  // BBL to KL, preserving the upstream reverse lookup and multiplication.
  let kl = KilolitreUnitOfMeasure::new().as_unit_of_measure()
  let actual = UnitOfMeasureConversion::new(commodity, kl, barrel, 6.28981).convert(
    Quantity::new(commodity, kl, 1000.0),
  )
  let calculated = manager
    .lookup(commodity, barrel, kl, type_=Direct)
    .convert(Quantity::new(commodity, kl, 1000.0))
  assert_true(close(actual, calculated))

  // MB to Gallon.
  let actual = UnitOfMeasureConversion::new(commodity, gallon, mb, 42000.0).convert(
    Quantity::new(commodity, mb, 1000.0),
  )
  let calculated = manager
    .lookup(commodity, gallon, mb, type_=Direct)
    .convert(Quantity::new(commodity, mb, 1000.0))
  assert_true(close(actual, calculated))

  // Gallon to Litre, preserving the upstream reverse lookup and multiplication.
  let actual = UnitOfMeasureConversion::new(commodity, litre, gallon, 3.78541).convert(
    Quantity::new(commodity, litre, 1000.0),
  )
  let calculated = manager
    .lookup(commodity, gallon, litre, type_=Direct)
    .convert(Quantity::new(commodity, litre, 1000.0))
  assert_true(close(actual, calculated))
}
