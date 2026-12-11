///|
fn italian_bond_test_curve(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  handle.link_to(Some(@yield.FlatForward::with_rate(today, rate, day_counter)))
  handle
}

///|
test "BTP and CCTEU use their own settlement calendars and rounded bond accrual" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let start_date = @time.Date::new(2025, 1, 15)
    let maturity = @time.Date::new(2027, 1, 15)
    let btp = @builders.BTP::new(maturity, 0.03, start_date~)
    let ccteu = @builders.CCTEU::new(
      maturity,
      0.012346,
      start_date~,
      forwarding=italian_bond_test_curve(today, 0.0),
    )
    let fixed : &@bonds.Bond = btp
    let floating : &@bonds.Bond = ccteu
    let friday = @time.Date::new(2025, 1, 17)
    assert_eq(fixed.settlement_date(date=friday), @time.Date::new(2025, 1, 21))
    assert_eq(
      floating.settlement_date(date=friday),
      @time.Date::new(2025, 1, 19),
    )
    assert_true(btp.frequency() == @time.Semiannual)
    let fixed_accrual_date = @time.Date::new(2025, 2, 14)
    // 1.5 times 30 / 181, rounded to five decimal places.
    @testkit.assert_golden(
      fixed.accrued_amount(date=fixed_accrual_date),
      0.24862,
      atol=1.0e-12,
      rtol=0.0,
    )
    // 100 times the spread times 6 / 360, rounded to five decimal places.
    @testkit.assert_golden(
      floating.accrued_amount(date=@time.Date::new(2025, 1, 21)),
      0.02058,
      atol=1.0e-12,
      rtol=0.0,
    )
    // The annual yield at par is (1 + 0.03 / 2)^2 - 1.
    @testkit.assert_golden(
      btp.yield(100.0, settlement_date=start_date),
      0.030225,
      atol=1.0e-8,
      rtol=0.0,
    )
    let legacy : &@bonds.Bond = @builders.BTP::with_redemption(
      maturity,
      0.03,
      99.999,
      start_date~,
    )
    @testkit.assert_golden(
      @core.CashFlow::amount(legacy.redemption()),
      99.999,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "Rendistato weights bond yields and recalculates after a price update" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 13)
    @observe.Settings::set(evaluation_date=Some(today))
    let start_date = @time.Date::new(2024, 1, 15)
    let short = @builders.BTP::new(
      @time.Date::new(2026, 7, 15),
      0.03,
      start_date~,
    )
    let long = @builders.BTP::new(
      @time.Date::new(2027, 7, 15),
      0.04,
      start_date~,
    )
    let short_price : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
      @observe.Observable::node(quote)
    })
    let long_price : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
      @observe.Observable::node(quote)
    })
    long_price.link_to(Some(@quotes.SimpleQuote::new(Some(100.0))))
    let basket = @builders.RendistatoBasket::new(
      [short, long],
      [100.0, 300.0],
      [short_price, long_price],
    )
    let weights = basket.weights()
    assert_eq(weights, [0.25, 0.75])
    assert_eq(basket.outstanding(), 400.0)
    weights[0] = 0.0
    assert_eq(basket.weights(), [0.25, 0.75])

    let curve = italian_bond_test_curve(today, 0.03)
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let calculator = @builders.RendistatoCalculator::new(basket, index, curve)
    let length_quote : &@quotes.Quote = @builders.RendistatoEquivalentSwapLengthQuote::new(
      calculator,
    )
    let spread_quote : &@quotes.Quote = @builders.RendistatoEquivalentSwapSpreadQuote::new(
      calculator,
    )
    assert_false(length_quote.is_valid())
    assert_false(spread_quote.is_valid())
    let short_simple = @quotes.SimpleQuote::new(Some(100.0))
    short_price.link_to(Some(short_simple))
    assert_true(length_quote.is_valid())
    assert_true(spread_quote.is_valid())
    let initial_yield = 0.25 * 0.030225 + 0.75 * 0.0404
    @testkit.assert_golden(
      calculator.yield(),
      initial_yield,
      atol=1.0e-10,
      rtol=0.0,
    )
    assert_eq(length_quote.value(), 2.0)
    let swap = calculator.equivalentSwap()
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_rate(swap), 0.05)
    assert_eq(calculator.equivalentSwapRate(), calculator.swapRates()[1])
    assert_eq(calculator.equivalentSwapYield(), calculator.swapYields()[1])
    assert_eq(
      calculator.equivalentSwapDuration(),
      calculator.swapDurations()[1],
    )
    assert_true(calculator.swapDurations()[1] <= calculator.duration())
    assert_true(calculator.swapDurations()[2] > calculator.duration())
    assert_true(@base.is_null(calculator.swapRates()[3]))
    assert_true(@base.is_null(calculator.swapDurations()[3]))
    assert_eq(calculator.swapYields()[3], 0.05)
    assert_eq(calculator.swapLengths()[14], 15.0)
    let initial_spread = spread_quote.value()
    let spread_node = @observe.Observable::node(spread_quote)
    let spread_revision = spread_node.verify()
    short_simple.set_value(99.0)
    assert_true(calculator.yield() > initial_yield)
    assert_true(spread_quote.value() > initial_spread)
    assert_eq(spread_node.verify(), spread_revision)
    short_price.reset()
    assert_false(length_quote.is_valid())
    assert_false(spread_quote.is_valid())
  })
}
