///|
test "commodity distinguishes absent costs from a shared empty map" {
  let without_costs = @commodities.CommodityBase::new(None)
  assert_true(without_costs.secondary_costs() is None)

  let costs : @commodities.SecondaryCosts = Map([])
  let first = @commodities.CommodityBase::new(Some(costs))
  let second = @commodities.CommodityBase::new(Some(costs))
  let shared = first.secondary_costs().unwrap()
  assert_true(shared.is_empty())

  let amount = @money.Money::new(Default::default(), 12.5)
  costs.set("fee", Amount(amount))
  guard shared.get("fee") is Some(Amount(fee)) else {
    fail("expected the shared fee amount")
  }
  assert_eq(fee.value(), 12.5)

  shared.set("metadata", Other("ignored by calculation"))
  guard second.secondary_costs().unwrap().get("metadata") is Some(Other(note)) else {
    fail("expected the shared metadata value")
  }
  assert_eq(note, "ignored by calculation")
}

///|
test "pricing errors render levels, optional details, and list order" {
  let warning = @commodities.PricingError::new(
    Warning,
    "stale price",
    detail="curve",
  )
  let errors : @commodities.PricingErrors = [
    @commodities.PricingError::new(Info, "checked"),
    warning,
    @commodities.PricingError::new(Error, "missing price"),
    @commodities.PricingError::new(Fatal, "invalid curve", detail="today"),
  ]
  assert_eq(Show::to_string(warning), "warning: stale price: curve")
  assert_eq(@commodities.format_pricing_errors([]), "")
  assert_eq(
    @commodities.format_pricing_errors(errors),
    "*** pricing errors\ninfo: checked\nwarning: stale price: curve\n*** error: missing price\n*** fatal: invalid curve: today\n",
  )
}

///|
priv struct TestCommodity {
  base : @commodities.CommodityBase
}

///|
impl @observe.Observable for TestCommodity with fn node(self) {
  self.base.instrument_base().node()
}

///|
impl @valuation.Instrument for TestCommodity with fn base(self) {
  self.base.instrument_base()
}

///|
impl @valuation.Instrument for TestCommodity with fn is_expired(_) {
  false
}

///|
impl @commodities.Commodity for TestCommodity with fn commodity_base(self) {
  self.base
}

///|
test "repricing updates the shared commodity base and preserves error snapshots" {
  let base = @commodities.CommodityBase::new(None)
  let derived = TestCommodity::{ base, }
  let portfolio : Array[&@commodities.Commodity] = [derived]
  let views = [base, derived.base, portfolio[0].commodity_base()]
  for view in views {
    assert_true(view.secondary_costs() is None)
    assert_true(view.pricing_errors().is_empty())
  }
  @commodities.add_pricing_error(derived, Warning, "missing quote")
  base.append_pricing_error({
    error_level: Error,
    trade_id: "T42",
    error: "missing price",
    detail: "oil",
  })
  for view in views {
    let errors = view.pricing_errors()
    assert_eq(errors.length(), 2)
    assert_true(errors[0].error_level is Warning)
    assert_eq(errors[0].trade_id, "")
    assert_true(errors[1].error_level is Error)
    assert_eq(errors[1].trade_id, "T42")
    assert_eq(errors[1].error, "missing price")
    assert_eq(errors[1].detail, "oil")
  }
  let previous = @commodities.pricing_errors(portfolio[0])
  derived.base.clear_pricing_errors()
  for view in views {
    assert_true(view.pricing_errors().is_empty())
  }
  assert_eq(previous.length(), 2)
  assert_eq(previous[1].trade_id, "T42")
  let costs : @commodities.SecondaryCosts = Map([])
  derived.base.set_secondary_costs(Some(costs))
  for view in views {
    assert_true(physical_equal(view.secondary_costs().unwrap(), costs))
  }
  base.set_secondary_costs(None)
  for view in views {
    assert_true(view.secondary_costs() is None)
  }
}

///|
test "secondary cost amounts isolate Money and format in key order" {
  let commodity = TestCommodity::{
    base: @commodities.CommodityBase::new(None),
  }
  let usd = @currency.Currency::new(
    "US dollar",
    "USD",
    840,
    "$",
    "",
    100,
    @math.Rounding::new(),
  )
  let eur = @currency.Currency::new(
    "Euro",
    "EUR",
    978,
    "€",
    "",
    100,
    @math.Rounding::new(),
  )
  let amount = @money.Money::new(eur, 1.125)
  commodity.base.set_secondary_cost_amount("z-fee", amount)
  commodity.base.set_secondary_cost_amount(
    "a-fee",
    @money.Money::new(usd, 2.675),
  )
  amount.mul_scalar_assign(2.0)
  let snapshot = commodity.base.secondary_cost_amounts()
  assert_eq(snapshot.keys().collect(), ["a-fee", "z-fee"])
  assert_eq(snapshot["z-fee"].value(), 1.125)
  snapshot["z-fee"].mul_scalar_assign(2.0)
  let costs = @commodities.secondary_cost_amounts(commodity)
  assert_eq(costs["z-fee"].value(), 1.125)
  costs["a-fee"].mul_scalar_assign(2.0)
  assert_eq(commodity.base.secondary_cost_amounts()["a-fee"].value(), 2.675)
  assert_eq(
    @commodities.format_secondary_cost_amounts(
      commodity.base.secondary_cost_amounts(),
    ),
    "secondary costs\n" +
    "a-fee                               2.67 USD\n" +
    "z-fee                               1.12 USD\n" +
    "total                               3.80 USD\n",
  )
  commodity.base.clear_secondary_cost_amounts()
  assert_eq(
    @commodities.format_secondary_cost_amounts(
      commodity.base.secondary_cost_amounts(),
    ),
    "secondary costs\ntotal                               0.00 \n",
  )
}
