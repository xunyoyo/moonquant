// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductcaplet.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
test "caplet path state, discount deltas and overlapping cap ranges" {
  let times = [0.5, 1.0, 1.5, 2.0]
  let accruals = [0.4, 0.6, 0.8]
  let payments = times[1:]
  let cs = @curvestates.LMMCurveState::new(times)
  cs.set_on_forward_rates([0.01, 0.05, 0.03])
  let plain = @pathwisegreeks.MarketModelPathwiseMultiCaplet::new(
    times,
    accruals,
    payments,
    [0.03, 0.03, 0.03],
  )
  let deflated = @pathwisegreeks.MarketModelPathwiseMultiDeflatedCaplet::with_strike(
    times, accruals, payments, 0.03,
  )
  let caps = @pathwisegreeks.MarketModelPathwiseMultiDeflatedCap::new(
    times,
    accruals,
    payments,
    0.03,
    [(0, 2), (1, 3), (2, 3)],
  )
  let products : Array[&@marketmodels.MarketModelPathwiseMultiProduct] = [
    plain, deflated, caps,
  ]
  for kind, p in products {
    assert_eq(p.already_deflated(), kind != 0)
    assert_eq(
      p.suggested_numeraires(),
      if kind == 0 {
        [1, 2, 3]
      } else {
        [0, 1, 2]
      },
    )
    assert_eq(p.evolution().rate_times(), times)
    assert_eq(p.possible_cash_flow_times(), payments.to_owned())
    assert_eq(p.number_of_products(), 3)
    assert_eq(p.max_number_of_cash_flows_per_product_per_step(), 1)
    let counts = [9, 9, 9]
    let flows = Array::makei(3, _ => {
      [@marketmodels.PathwiseCashFlow::new(9, Array::make(4, 9.0))]
    })
    p.reset()
    assert_false(p.next_time_step(cs, counts, flows))
    assert_eq(counts, [0, 0, 0])
    if kind < 2 {
      assert_eq(flows[0][0].time_index, 0)
      assert_true(flows[0][0].amount[0] < 0.0)
      assert_eq(flows[0][0].amount[1:], [9.0, 9.0, 9.0][:])
    }
    let copy = p.clone()
    p.reset()
    assert_false(copy.next_time_step(cs, counts, flows))
    assert_eq(counts, if kind == 2 { [1, 1, 0] } else { [0, 1, 0] })
    let flow = flows[1][0]
    assert_eq(flow.time_index, 1)
    let df = if kind == 0 { 1.0 } else { cs.discount_ratio(2, 0) }
    let pv = (0.05 - 0.03) * accruals[1] * df
    let expected = [pv, 0.0, accruals[1] * df, 0.0]
    if kind != 0 {
      for i in 0..<2 {
        expected[i + 1] -= accruals[i] * cs.discount_ratio(i + 1, i) * pv
      }
    }
    for i in 0..<4 {
      @testkit.assert_golden(
        flow.amount[i],
        expected[i],
        atol=1.0e-15,
        rtol=0.0,
      )
    }
    if kind == 2 {
      assert_eq(flows[0][0].amount, flow.amount)
      flows[0][0].amount[0] = 8.0
      assert_eq(flow.amount[0], pv)
    }
    assert_true(copy.next_time_step(cs, counts, flows))
    assert_eq(counts, [0, 0, 0])
    assert_false(p.next_time_step(cs, counts, flows))
    assert_eq(counts, [0, 0, 0])
  }
}
