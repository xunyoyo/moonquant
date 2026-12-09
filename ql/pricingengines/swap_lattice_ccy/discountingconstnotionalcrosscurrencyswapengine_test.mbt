///|
fn flat_discount_handle(
  reference_date : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, rate, day_counter,
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(link => {
      @observe.Observable::node(link)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
test "cross-currency swap discounts foreign cash flows and reprices after an FX quote change" {
  @observe.with_saved_settings(() => {
    let reference_date = @time.Date::new(2025, 1, 1)
    let maturity = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let domestic_curve = flat_discount_handle(reference_date, 0.05)
    let foreign_curve = flat_discount_handle(reference_date, 0.02)
    let quote = @quotes.SimpleQuote::new(Some(2.0))
    let usd = @currencies.usd_currency()
    let eur = @currencies.eur_currency()
    let swap = @swaps.ConstNotionalCrossCurrencySwap::new(
      [@cashflows.SimpleCashFlow::new(100.0, maturity)],
      usd,
      [@cashflows.SimpleCashFlow::new(80.0, maturity)],
      eur,
    )
    let engine = @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
      usd,
      domestic_curve,
      eur,
      foreign_curve,
      @quotes.quote_handle(quote),
      spot_fx_settle_date=maturity,
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(swap, engine)
    let domestic_discount = @math.exp(-0.05)
    @testkit.assert_close_fraction(
      @valuation.Instrument::npv(swap),
      60.0 * domestic_discount,
      1.0e-13,
    )
    @testkit.assert_close_fraction(
      swap.in_ccy_leg_npv(1),
      80.0 * @math.exp(-0.02),
      1.0e-13,
    )
    assert_eq(@valuation.Instrument::valuation_date(swap), reference_date)
    quote.set_value(3.0)
    @testkit.assert_close_fraction(
      @valuation.Instrument::npv(swap),
      140.0 * domestic_discount,
      1.0e-13,
    )
  })
}
