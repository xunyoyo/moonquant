// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductinversefloater.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
test "pathwise inverse floater uses the floating derivative at the coupon floor" {
  let rate_times = [0.5, 1.0, 1.5]
  let product = MarketModelPathwiseInverseFloater::new(
    rate_times,
    [0.5, 0.5],
    [0.25, 0.25],
    [0.25, 0.25],
    [2.0, 2.0],
    [0.0, 0.0],
    [1.0, 1.5],
  )
  let curve = @curvestates.LMMCurveState::new(rate_times)
  curve.set_on_forward_rates([0.0625, 0.125])
  let counts = [0]
  let flows = pathwise_test_flows(1, 2)
  assert_false(product.next_time_step(curve, counts, flows))
  assert_eq(counts, [1])
  assert_eq(flows[0][0].time_index, 0)
  assert_eq(flows[0][0].amount, [-0.046875, 1.25, 0.0])
  assert_true(product.next_time_step(curve, counts, flows))
  assert_eq(flows[0][0].time_index, 1)
  assert_eq(flows[0][0].amount, [0.03125, 0.0, 0.25])
}
