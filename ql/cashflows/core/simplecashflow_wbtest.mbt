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

///|
test "simple cash flow cast preserves the base, amount and date" {
  let start = @time.Date::new(2025, 1, 1)
  let end = @time.Date::new(2025, 7, 1)
  let flows : Array[&CashFlow] = [
    SimpleCashFlow::new(-50.0, start),
    Redemption::new(100.0, end),
    AmortizingPayment::new(25.0, end),
  ]
  let coupon = FixedRateCoupon::new(
    end,
    100.0,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    start,
    end,
  )
  for flow in flows {
    guard as_simple_cash_flow(flow) is Some(simple) else {
      fail("expected a SimpleCashFlow")
    }
    assert_eq(simple.amount(), flow.amount())
    assert_eq(simple.date(), @observe.Event::date(flow))
    assert_true(physical_equal(simple.cashflow, flow.cashflow_base()))
    assert_true(as_simple_cash_flow(coupon) is None)
  }
  assert_true(as_simple_cash_flow(FixedDividend::new(100.0, end)) is None)
}
