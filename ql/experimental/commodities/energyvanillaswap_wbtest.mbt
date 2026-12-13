///|
test "EnergyVanillaSwap discounts the legs separately and expires on the pricing end date" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 2, 10)
    let last_pricing_date = today.add_days(1)
    let payment_date = today.add_days(2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let settings = CommoditySettings::instance()
    let currency = settings.currency()
    let unit = settings.unitOfMeasure()
    let commodity = CommodityType::new(name="Energy vanilla", code="VANILLA")
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let index = CommodityIndex::new(
      "EnergyVanillaSwap index",
      commodity,
      currency,
      unit,
      calendar,
      1.0,
      None,
      None,
      0,
    )
    defer (@curvebase.Index::clear_fixings(index) catch { _ => () })
    @curvebase.Index::add_fixing(index, today, 12.0)
    @curvebase.Index::add_fixing(index, last_pricing_date, 16.0)
    let period = PricingPeriod::new(
      today,
      last_pricing_date,
      payment_date,
      Quantity::new(commodity, unit, 4.0),
    )
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.FlatForward::with_rate(today, 0.05, counter)
    let pay_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let receive_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    pay_curve.link_to(Some(curve))
    receive_curve.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, counter)),
    )
    let swap = EnergyVanillaSwap::new(
      true,
      calendar,
      @money.Money::new(currency, 10.0),
      unit,
      index,
      currency,
      currency,
      [period],
      commodity,
      None,
      pay_curve,
      receive_curve,
      pay_curve,
    )
    let discount = curve.discount(payment_date)
    assert_eq(@valuation.Instrument::npv(swap), 56.0 + -40.0 * discount)
    let snapshot = swap.daily_positions()
    assert_eq(snapshot.iter().map(row => row.0).collect(), [
      today, last_pricing_date,
    ])
    let instrument : &@valuation.Instrument = swap
    assert_daily_position_vectors(instrument, snapshot)
    guard snapshot.get(last_pricing_date) is Some(position) else {
      fail("missing daily position")
    }
    assert_eq(position.riskDelta, 12.0)
    assert_true(position.unrealized)
    guard swap.paymentCashFlows().get(payment_date) is Some(cashflow) else {
      fail("missing payment cash flow")
    }
    assert_eq(cashflow.amount(), 16.0 * discount)
    assert_eq(cashflow.payment_discount_factor(), 1.0)
    let key = "dailyPositions.receiveLegPrice"
    guard instrument.result(key) is @valuation.Vector(previous_prices) else {
      fail("missing receive prices")
    }
    guard instrument.result(key) is @valuation.Vector(caller_prices) else {
      fail("missing receive prices")
    }
    caller_prices[1] = -1.0
    position.set_risk_delta(-1.0)
    assert_eq(previous_prices, [12.0, 16.0])
    assert_daily_position_vectors(instrument, swap.daily_positions())
    guard swap.daily_positions().get(last_pricing_date)
      is Some(before_repricing) else {
      fail("missing position before repricing")
    }
    assert_eq(before_repricing.riskDelta, 12.0)
    @curvebase.Index::add_fixing(
      index,
      last_pricing_date,
      20.0,
      force_overwrite=true,
    )
    assert_eq(instrument.npv(), 64.0 + -40.0 * discount)
    assert_eq(position.receiveLegPrice, 16.0)
    assert_eq(previous_prices, [12.0, 16.0])
    let repriced = swap.daily_positions()
    guard repriced.get(last_pricing_date) is Some(repriced_position) else {
      fail("missing repriced position")
    }
    assert_eq(repriced_position.receiveLegPrice, 20.0)
    assert_eq(repriced_position.riskDelta, 20.0)
    assert_daily_position_vectors(instrument, repriced)
    @observe.Settings::set(evaluation_date=Some(last_pricing_date))
    assert_true(swap.isExpired())
    assert_eq(@valuation.Instrument::npv(swap), 0.0)
    assert_true(instrument.additional_results().is_empty())
  })
}

///|
test "EnergyVanillaSwap records a discount failure once for each pricing entry point" {
  with_swap_discount_failure_fixture("EnergyVanillaSwap discount failure", fn(
    index,
    period,
    discount,
    expected_error,
  ) raise {
    let quantity = period.quantity()
    let currency = index.currency()
    let swap = EnergyVanillaSwap::new(
      true,
      index.fixingCalendar(),
      @money.Money::new(currency, 10.0),
      quantity.unitOfMeasure(),
      index,
      currency,
      currency,
      [period],
      quantity.commodityType(),
      None,
      discount,
      discount,
      discount,
    )
    let base = EnergyVanillaSwapInstrument::energy_vanilla_swap_base(swap)
    let commodity = Commodity::commodity_base(swap)
    assert_swap_pricing_error(commodity, expected_error, fn() raise {
      base.perform_calculations()
    })
    assert_swap_pricing_error(commodity, expected_error, fn() raise {
      ignore(@valuation.Instrument::npv(swap))
    })
  })
}
