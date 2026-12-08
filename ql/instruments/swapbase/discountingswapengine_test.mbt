///|
test "discounting swap engine requires a linked discount curve" {
  let engine = @swapbase.DiscountingSwapEngine::new()
  let result = Ok(engine.calculate()) catch { error => Err(error) }
  assert_true(
    result
    is Err(@base.Requirement("discounting term structure handle is empty")),
  )
}

///|
test "discounting swap engine reports the leg for start discount errors" {
  @observe.with_saved_settings(() => {
    let reference_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let last_curve_date = reference_date.add_days(90)
    let payment_date = last_curve_date.add_days(1)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.InterpolatedDiscountCurve::new(
      [reference_date, last_curve_date],
      [1.0, 0.99],
      day_counter,
    )
    let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    discount_curve.link_to(Some(curve))
    // The payment is excluded by settlement but its start discount is still needed.
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve~,
      settlement_date=payment_date.add_days(1),
    )
    let flow = @core.SimpleCashFlow::new(100.0, payment_date)
    let swap = @swapbase.SwapBase::new([], [flow as &@core.CashFlow])
    @swapbase.set_swap_pricing_engine(swap, engine)
    let result = Ok(@valuation.Instrument::npv(swap)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.Failure(message)) && message.has_prefix("2nd leg: "),
    )
  })
}
