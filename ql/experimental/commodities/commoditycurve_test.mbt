///|
test "the empty commodity curve follows the evaluation date after loading prices" {
  @observe.with_saved_settings(fn() raise {
    let first = @time.Date::new(2026, 1, 5)
    let second = @time.Date::new(2026, 1, 6)
    @observe.Settings::set(evaluation_date=Some(first))
    let curve = @commodities.CommodityCurve::with_reference_date(
      "Crude",
      @commodities.CommodityType::new(name="Crude", code="CRUDE"),
      @currencies.usd_currency(),
      @commodities.BarrelUnitOfMeasure::new().as_unit_of_measure(),
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    )
    let structure : &@curvebase.TermStructure = curve
    assert_true(curve.empty())
    assert_eq(structure.reference_date(), first)
    assert_eq(structure.settlement_days(), 0)
    assert_eq(curve.basisOfPrice(second), 0.0)

    @observe.Settings::set(evaluation_date=Some(second))
    assert_eq(structure.reference_date(), second)
    assert_eq(structure.settlement_days(), 0)
    assert_eq(curve.basisOfPrice(second), 0.0)

    curve.setPrices(@sorted_map.SortedMap([(first, 10.0), (second, 20.0)]))
    assert_eq(structure.reference_date(), second)
    assert_eq(structure.settlement_days(), 0)
    assert_eq(structure.time_from_reference(second), 0.0)
    assert_eq(structure.max_time(), 0.0)
    assert_eq(curve.price(second, None, 0), 10.0)
    assert_eq(curve.basisOfPrice(second), 0.0)

    @observe.Settings::set(evaluation_date=Some(first))
    assert_eq(structure.reference_date(), first)
    assert_eq(structure.settlement_days(), 0)
    assert_eq(structure.time_from_reference(second), 1.0 / 365.0)
    assert_eq(structure.max_time(), 1.0 / 365.0)
    assert_eq(curve.price(second, None, 0), 20.0)
    assert_eq(curve.basisOfPrice(second), 0.0)
  })
}
