// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
test "pathwise coterminal swaption sensitivities agree with central differences" {
  let times = [0.5, 1.0, 1.5, 2.0]
  let strikes = [0.01, 0.08, 0.015]
  let curve = @curvestates.LMMCurveState::new(times)
  curve.set_on_forward_rates([0.02, 0.04, 0.03])
  let analytical = MarketModelPathwiseCoterminalSwaptionsDeflated::new(
    times, strikes,
  )
  let numerical = MarketModelPathwiseCoterminalSwaptionsNumericalDeflated::new(
    times, strikes, 1.0e-6,
  )
  assert_false(analytical.already_deflated())
  assert_false(numerical.already_deflated())
  let analytical_counts = [9, 9, 9]
  let numerical_counts = [9, 9, 9]
  let analytical_flows = pathwise_test_flows(3, 3)
  let numerical_flows = pathwise_test_flows(3, 3)
  for step in 0..<3 {
    assert_eq(
      analytical.next_time_step(curve, analytical_counts, analytical_flows),
      step == 2,
    )
    assert_eq(
      numerical.next_time_step(curve, numerical_counts, numerical_flows),
      step == 2,
    )
    assert_eq(analytical_counts, numerical_counts)
    let actual = analytical_flows[step][0]
    let reference = numerical_flows[step][0]
    assert_eq(actual.time_index, step)
    assert_eq(reference.time_index, step)
    assert_eq(actual.amount[0], reference.amount[0])
    if step == 1 {
      assert_eq(analytical_counts, [0, 0, 0])
      assert_true(actual.amount[0] < 0.0)
      assert_eq(actual.amount[1], 99.0)
      assert_eq(reference.amount[1], 99.0)
    } else {
      assert_eq(
        analytical_counts,
        Array::makei(3, i => if i == step { 1 } else { 0 }),
      )
      for k in 0..<3 {
        assert_true(
          (actual.amount[k + 1] - reference.amount[k + 1]).abs() < 1.0e-9,
        )
        if k < step {
          assert_eq(actual.amount[k + 1], 0.0)
        }
      }
    }
  }
}
