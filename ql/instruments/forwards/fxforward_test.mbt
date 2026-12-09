// Ported from QuantLib v1.44 test-suite/fxforward.cpp.
// D0243 adds regression coverage for the MoonBit result setters.

///|
test "fxforward results setters and reset" {
  let results = @forwards.FxForwardResults::new()
  results.set_fair_forward_rate(1.36)
  results.set_npv_source_currency(-125.0)
  results.set_npv_target_currency(-168.75)

  assert_eq(results.fair_forward_rate, Some(1.36))
  assert_eq(results.npv_source_currency, Some(-125.0))
  assert_eq(results.npv_target_currency, Some(-168.75))

  @valuation.PricingEngineResults::reset(results)
  assert_eq(results.fair_forward_rate, None)
  assert_eq(results.npv_source_currency, None)
  assert_eq(results.npv_target_currency, None)
}
