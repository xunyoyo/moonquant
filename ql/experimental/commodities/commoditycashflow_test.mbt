///|
test "commodity cash flow isolates all four Money inputs and outputs" {
  let currency : @currency.Currency = Default::default()
  let inputs = [100.0, 110.0, 120.0, 130.0].map(value => {
    @money.Money::new(currency, value)
  })
  let date = @time.Date::new(2026, 2, 10)
  let cash_flow = @commodities.CommodityCashFlow::new(
    date,
    inputs[0],
    inputs[1],
    inputs[2],
    inputs[3],
    0.95,
    0.9,
    true,
  )
  for money in inputs {
    money.mul_scalar_assign(2.0)
  }
  let amounts = [
    cash_flow.discounted_amount(),
    cash_flow.undiscounted_amount(),
    cash_flow.discounted_payment_amount(),
    cash_flow.undiscounted_payment_amount(),
  ]
  assert_eq(amounts.map(money => money.value()), [100.0, 110.0, 120.0, 130.0])
  for money in amounts {
    money.mul_scalar_assign(2.0)
  }
  assert_eq(cash_flow.amount(), 100.0)
  assert_eq(@core.CashFlow::amount(cash_flow), 100.0)
  assert_eq(cash_flow.discounted_amount().value(), 100.0)
  assert_eq(cash_flow.undiscounted_amount().value(), 110.0)
  assert_eq(cash_flow.discounted_payment_amount().value(), 120.0)
  assert_eq(cash_flow.undiscounted_payment_amount().value(), 130.0)
}

///|
test "commodity cash flow report uses sorted map dates, amounts, and totals" {
  let early = @time.Date::new(2026, 2, 10)
  let late = @time.Date::new(2026, 2, 11)
  let zero : @money.Money = Default::default()
  let discounted = @money.Money::new(Default::default(), 1.5)
  let undiscounted = @money.Money::new(Default::default(), 2.0)
  // The date printed for each flow is the map key.
  let flow = @commodities.CommodityCashFlow::new(
    late, discounted, undiscounted, zero, zero, 0.75, 1.0, false,
  )
  let flows : @commodities.CommodityCashFlows = @sorted_map.SortedMap([])
  assert_eq(@commodities.format_commodity_cash_flows(flows), "no cashflows\n")
  flows.set(late, flow)
  flows.set(early, flow)
  assert_eq(flows.keys().collect(), [early, late])
  assert_eq(
    @commodities.format_commodity_cash_flows(flows),
    "cashflows\n" +
    "2026-02-10             1.50             2.00 \n" +
    "2026-02-11             1.50             2.00 \n" +
    "total                  3.00             4.00 \n",
  )
}
