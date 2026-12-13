///|
test "EnergyFuture reprices on fixing changes and preserves quantity value semantics" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 2, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let settings = CommoditySettings::instance()
    let currency = settings.currency()
    let unit = settings.unitOfMeasure()
    let commodity = CommodityType::new(name="Energy future", code="FUT")
    let index = CommodityIndex::new(
      "EnergyFuture fixing test",
      commodity,
      currency,
      unit,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      3.0,
      None,
      None,
      0,
    )
    defer (@curvebase.Index::clear_fixings(index) catch { _ => () })
    @curvebase.Index::add_fixing(index, today, 12.0)
    let quantity = Quantity::new(commodity, unit, 2.0)
    let trade_price = CommodityUnitCost::new(
      amount=@money.Money::new(currency, 10.0),
      unit_of_measure=unit,
    )
    let costs = {
      "fee": SecondaryCost::Amount(@money.Money::new(currency, 1.0)),
    }
    let future = EnergyFuture::new(
      -1,
      quantity,
      trade_price,
      index,
      commodity,
      Some(costs),
    )
    assert_false(future.isExpired())
    quantity.mul_assign(2.0)
    future.quantity().mul_assign(3.0)
    assert_eq(future.quantity().amount(), 2.0)
    assert_eq(@valuation.Instrument::npv(future), -37.0)
    @curvebase.Index::add_fixing(index, today, 11.0, force_overwrite=true)
    assert_eq(@valuation.Instrument::npv(future), -19.0)
  })
}
