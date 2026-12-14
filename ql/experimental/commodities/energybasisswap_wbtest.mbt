///|
test "EnergyBasisSwap prices both spread legs and expires on the payment date" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 2, 10)
    let payment_date = today.add_days(1)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let settings = CommoditySettings::instance()
    let currency = settings.currency()
    let unit = settings.unitOfMeasure()
    let commodity = CommodityType::new(name="Energy basis", code="BASIS")
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let pay_index = CommodityIndex::new(
      "EnergyBasisSwap pay",
      commodity,
      currency,
      unit,
      calendar,
      1.0,
      None,
      None,
      0,
    )
    let receive_index = CommodityIndex::new(
      "EnergyBasisSwap receive",
      commodity,
      currency,
      unit,
      calendar,
      1.0,
      None,
      None,
      0,
    )
    let spread_index = CommodityIndex::new(
      "EnergyBasisSwap spread",
      commodity,
      currency,
      unit,
      calendar,
      1.0,
      None,
      None,
      0,
    )
    defer (@curvebase.Index::clear_fixings(pay_index) catch { _ => () })
    defer (@curvebase.Index::clear_fixings(receive_index) catch { _ => () })
    @curvebase.Index::add_fixing(pay_index, today, 10.0)
    @curvebase.Index::add_fixing(receive_index, today, 14.0)
    let period = PricingPeriod::new(
      today,
      today,
      payment_date,
      Quantity::new(commodity, unit, 5.0),
    )
    let basis = CommodityUnitCost::new(
      amount=@money.Money::new(currency, 2.0),
      unit_of_measure=unit,
    )
    let empty_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let pay = EnergyBasisSwap::new(
      calendar,
      None,
      pay_index,
      receive_index,
      true,
      currency,
      currency,
      [period],
      basis,
      commodity,
      None,
      empty_curve,
      empty_curve,
      empty_curve,
    )
    let receive = EnergyBasisSwap::new(
      calendar,
      Some(spread_index),
      pay_index,
      receive_index,
      false,
      currency,
      currency,
      [period],
      basis,
      commodity,
      None,
      empty_curve,
      empty_curve,
      empty_curve,
    )
    assert_eq(@valuation.Instrument::npv(pay), 10.0)
    assert_eq(@valuation.Instrument::npv(receive), 30.0)
    assert_daily_position_vectors(pay, pay.daily_positions())
    assert_daily_position_vectors(receive, receive.daily_positions())
    guard pay.dailyPositions().get(today) is Some(position) else {
      fail("missing daily position")
    }
    assert_eq(position.riskDelta, 10.0)
    guard pay.paymentCashFlows().get(payment_date) is Some(cashflow) else {
      fail("missing payment cash flow")
    }
    assert_eq(cashflow.amount(), 10.0)
    assert_true(pay.base_.spread_index_ is None)
    guard receive.base_.spread_index_ is Some(observed) else {
      fail("missing spread index")
    }
    assert_true(physical_equal(observed, spread_index))
    spread_index.update()
    assert_true(@valuation.Instrument::is_calculated(pay))
    assert_false(@valuation.Instrument::is_calculated(receive))
    assert_eq(@valuation.Instrument::npv(receive), 30.0)
    @curvebase.Index::add_fixing(pay_index, today, 11.0, force_overwrite=true)
    assert_eq(@valuation.Instrument::npv(pay), 5.0)
    @curvebase.Index::add_fixing(
      receive_index,
      today,
      16.0,
      force_overwrite=true,
    )
    assert_eq(@valuation.Instrument::npv(pay), 15.0)
    assert_false(pay.isExpired())
    @observe.Settings::set(evaluation_date=Some(payment_date))
    assert_true(pay.isExpired())
    assert_eq(@valuation.Instrument::npv(pay), 0.0)
  })
}

///|
fn assert_daily_position_vectors(
  swap : &@valuation.Instrument,
  positions : EnergyDailyPositions,
) -> Unit raise {
  let results = swap.additional_results()
  assert_eq(results.length(), 6)
  let rows = positions.iter().collect()
  let expected = [
    ("date", rows.map(row => row.0.serial_number().to_double())),
    ("quantityAmount", rows.map(row => row.1.quantityAmount)),
    ("payLegPrice", rows.map(row => row.1.payLegPrice)),
    ("receiveLegPrice", rows.map(row => row.1.receiveLegPrice)),
    ("riskDelta", rows.map(row => row.1.riskDelta)),
    ("unrealized", rows.map(row => if row.1.unrealized { 1.0 } else { 0.0 })),
  ]
  for (field, values) in expected {
    let key = "dailyPositions." + field
    guard results.get(key) is Some(@valuation.Vector(actual)) else {
      fail("missing vector " + key)
    }
    assert_eq(actual, values)
  }
}

///|
test "EnergyBasisSwap records a discount failure once for each pricing entry point" {
  with_swap_discount_failure_fixture("EnergyBasisSwap discount failure", fn(
    index,
    period,
    discount,
    expected_error,
  ) raise {
    let quantity = period.quantity()
    let currency = index.currency()
    let basis = CommodityUnitCost::new(
      amount=@money.Money::new(currency, 2.0),
      unit_of_measure=quantity.unitOfMeasure(),
    )
    let swap = EnergyBasisSwap::new(
      index.fixingCalendar(),
      Some(index),
      index,
      index,
      true,
      currency,
      currency,
      [period],
      basis,
      quantity.commodityType(),
      None,
      discount,
      discount,
      discount,
    )
    let base = EnergyBasisSwapInstrument::energy_basis_swap_base(swap)
    let commodity = Commodity::commodity_base(swap)
    assert_swap_pricing_error(commodity, expected_error, fn() raise {
      base.perform_calculations()
    })
    assert_swap_pricing_error(commodity, expected_error, fn() raise {
      ignore(@valuation.Instrument::npv(swap))
    })
  })
}

///|
fn with_swap_discount_failure_fixture(
  name : String,
  check : (
    CommodityIndex,
    PricingPeriod,
    @observe.Handle[&@yield.YieldTermStructure],
    String,
  ) -> Unit raise,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 2, 10)
    let last_curve_date = today.add_days(1)
    let payment_date = today.add_days(2)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let settings = CommoditySettings::instance()
    let commodity = CommodityType::new(name="Energy", code="ENERGY")
    let unit = settings.unitOfMeasure()
    let index = CommodityIndex::new(
      name,
      commodity,
      settings.currency(),
      unit,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      1.0,
      None,
      None,
      0,
    )
    defer (@curvebase.Index::clear_fixings(index) catch { _ => () })
    @curvebase.Index::add_fixing(index, today, 14.0)
    @curvebase.Index::add_fixing(index, last_curve_date, 15.0)
    let period = PricingPeriod::new(
      today,
      last_curve_date,
      payment_date,
      Quantity::new(commodity, unit, 5.0),
    )
    let curve : &@yield.YieldTermStructure = @yield.InterpolatedDiscountCurve::new(
      [today, last_curve_date],
      [1.0, 0.99],
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let discount = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    discount.link_to(Some(curve))
    let result = Ok(curve.discount(payment_date)) catch { error => Err(error) }
    guard result is Err(@base.Requirement(expected_error)) else {
      fail("payment date must lie beyond the discount curve")
    }
    check(index, period, discount, expected_error)
  })
}

///|
fn assert_swap_pricing_error(
  commodity : CommodityBase,
  expected_error : String,
  price : () -> Unit raise,
) -> Unit raise {
  let before = commodity.pricing_errors()
  let result = Ok(price()) catch { error => Err(error) }
  let message = match result {
    Err(@base.Requirement(message)) => message
    Err(error) =>
      fail("unexpected pricing error category: " + error.to_string())
    Ok(_) => fail("expected the discount curve requirement error")
  }
  assert_eq(message, expected_error)
  let after = commodity.pricing_errors()
  assert_eq(after.length(), before.length() + 1)
  assert_true(after[before.length()].error_level == Error)
  assert_eq(after[before.length()].error, expected_error)
}
