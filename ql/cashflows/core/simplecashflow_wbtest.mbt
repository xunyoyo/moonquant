///|
test "redemption visits the requested concrete or base type" {
  let date = @time.Date::new(2025, 7, 1)
  let redemption = Redemption::new(100.0, date)
  let mut visits = 0
  redemption.accept(
    @observe.Visitor::new(fn(flow : Redemption) raise {
      assert_eq(flow.amount(), 100.0)
      visits += 1
    }),
  )
  redemption.accept_simple_cash_flow(
    @observe.Visitor::new(fn(flow : SimpleCashFlow) raise {
      assert_eq(flow.date(), date)
      visits += 1
    }),
  )
  assert_eq(visits, 2)
}
