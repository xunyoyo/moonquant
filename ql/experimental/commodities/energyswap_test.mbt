///|
test "EnergySwap derived results stay writable and accessors return snapshots" {
  let date = @time.Date::new(2026, 2, 10)
  let commodity = @commodities.CommodityType::new(
    name="Swap test",
    code="SWAP_TEST",
  )
  let unit = @commodities.UnitOfMeasure::new(
    name="Swap test unit",
    code="SWAP_TEST_UNIT",
    unit_type=@commodities.Quantity,
  )
  let quantity = @commodities.Quantity::new(commodity, unit, 10.0)
  let period = @commodities.PricingPeriod::new(date, date, date, quantity)
  let swap = @commodities.EnergySwap::new(
    @time.Calendar::new(),
    Default::default(),
    Default::default(),
    [period],
    commodity,
    None,
  )

  // Derived swap pricing writes its results through the protected-state API.
  let position = @commodities.EnergyDailyPosition::new(date, 2.0, 3.0, false)
  position.set_quantity_amount(10.0)
  swap.set_daily_position(date, position)
  let cash_flow = @commodities.CommodityCashFlow::new(
    date,
    @money.Money::new(Default::default(), 12.0),
    @money.Money::new(Default::default(), 12.0),
    @money.Money::new(Default::default(), 12.0),
    @money.Money::new(Default::default(), 12.0),
    1.0,
    1.0,
    false,
  )
  swap.set_payment_cash_flow(date, cash_flow)

  let position_snapshot = swap.dailyPositions()
  guard position_snapshot.get(date) is Some(snapshot_position) else {
    fail("derived daily position was not stored")
  }
  assert_eq(snapshot_position.quantityAmount, 10.0)
  snapshot_position.set_quantity_amount(20.0)
  position_snapshot.remove(date)
  guard swap.dailyPositions().get(date) is Some(stored_position) else {
    fail("daily position was changed through its snapshot")
  }
  assert_eq(stored_position.quantityAmount, 10.0)

  let cash_flow_snapshot = swap.paymentCashFlows()
  assert_true(cash_flow_snapshot.get(date) is Some(_))
  cash_flow_snapshot.remove(date)
  assert_true(swap.paymentCashFlows().get(date) is Some(_))

  // Repricing can clear and then repopulate both protected result maps.
  swap.clear_daily_positions()
  swap.clear_payment_cash_flows()
  assert_true(swap.dailyPositions().is_empty())
  assert_true(swap.paymentCashFlows().is_empty())
  swap.set_daily_position(date, position)
  swap.set_payment_cash_flow(date, cash_flow)
  assert_true(swap.dailyPositions().get(date) is Some(_))
  assert_true(swap.paymentCashFlows().get(date) is Some(_))
}
