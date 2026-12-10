///|
test "unit cost accepts empty or paired arguments and owns its amount" {
  let empty = @commodities.CommodityUnitCost::new()
  assert_true(empty.unitOfMeasure().empty())
  assert_true(empty.amount().currency().empty())
  assert_eq(empty.amount().value(), 0.0)
  let amount = @money.Money::new(Default::default(), 2.5)
  let unit = @commodities.BarrelUnitOfMeasure::new().as_unit_of_measure()
  for (money, measure) in [(Some(amount), None), (None, Some(unit))] {
    let result = try {
      ignore(
        @commodities.CommodityUnitCost::new(
          amount?=money,
          unit_of_measure?=measure,
        ),
      )
      ""
    } catch {
      err => err.message()
    }
    assert_eq(result, "amount and unit of measure must be provided together")
  }
  let cost = @commodities.CommodityUnitCost::new(amount~, unit_of_measure=unit)
  amount.mul_scalar_assign(2.0)
  cost.amount().mul_scalar_assign(3.0)
  assert_eq(cost.amount().value(), 2.5)
  assert_true(cost.unitOfMeasure() == unit)
}

///|
test "unit cost format uses default ostream precision and notation" {
  let currency = @currency.Currency::new(
    "Dollar",
    "USD",
    840,
    "$",
    "",
    100,
    @math.Rounding::new(),
  )
  let unit = @commodities.BarrelUnitOfMeasure::new().as_unit_of_measure()
  for
    (value, expected) in [
      (1.23456789, "1.23457"),
      (123456.5, "123456"),
      (123457.5, "123458"),
      (999999.5, "1e+06"),
      (0.0001, "0.0001"),
      (0.00001, "1e-05"),
      (-20.0, "-20"),
      (-0.0, "-0"),
      (5.0e-324, "4.94066e-324"),
    ] {
    let cost = @commodities.CommodityUnitCost::new(
      amount=@money.Money::new(currency, value),
      unit_of_measure=unit,
    )
    assert_eq(cost.format(), expected + " USD/BBL")
  }
}
