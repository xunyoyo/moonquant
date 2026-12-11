// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
fn pathwise_test_flows(
  products : Int32,
  rates : Int32,
) -> Array[Array[@marketmodels.PathwiseCashFlow]] {
  Array::makei(products, _ => {
    [@marketmodels.PathwiseCashFlow::new(99, Array::make(rates + 1, 99.0))]
  })
}

///|
test "pathwise swap expands singleton accruals and checks the original strikes" {
  let rate_times = [0.5, 1.0, 1.5]
  let rejected = Ok(MarketModelPathwiseSwap::new(rate_times, [0.5], [0.03125])) catch {
    error => Err(error)
  }
  assert_true(
    rejected
    is Err(
      @base.QlError::Requirement(
        "strikes.size() does not equal numberOfRates or 1",
      ),
    ),
  )

  let swap = MarketModelPathwiseSwap::new(
    rate_times,
    [0.5],
    [0.03125, 0.0625],
    multiplier=-2.0,
  )
  let curve = @curvestates.LMMCurveState::new(rate_times)
  curve.set_on_forward_rates([0.0625, 0.125])
  let counts = [0]
  let flows = pathwise_test_flows(1, 2)
  assert_false(swap.next_time_step(curve, counts, flows))
  assert_eq(flows[0][0].time_index, 1)
  assert_eq(flows[0][0].amount, [-0.03125, -1.0, 0.0])
  let copy = swap.clone()
  swap.reset()
  assert_true(copy.next_time_step(curve, counts, flows))
  assert_eq(flows[0][0].time_index, 2)
  assert_eq(flows[0][0].amount, [-0.0625, 0.0, -1.0])
  assert_false(swap.next_time_step(curve, counts, flows))
}
