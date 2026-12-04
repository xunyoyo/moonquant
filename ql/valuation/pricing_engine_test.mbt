///|
test "pricing engine accepts typed arguments and returns typed results" {
  let engine : @valuation.PricingEngine[Int32, String] = @valuation.PricingEngine::new(fn(
      value,
    ) {
      value.to_string()
    },
  )
  assert_eq(engine.calculate(42), "42")
  assert_eq(engine.calculation_count(), 1UL)
}
