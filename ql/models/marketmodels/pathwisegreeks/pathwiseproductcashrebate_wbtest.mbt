// Ported from QuantLib v1.44 ql/models/marketmodels/products/pathwise/pathwiseproductcashrebate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
test "pathwise rebate ends each step and clears its sensitivities" {
  let rate_times = [0.5, 1.0, 1.5]
  let evolution = @marketmodels.EvolutionDescription::new(rate_times)
  let amounts = @linear_algebra.Matrix::from_rows([[2.0, 4.0], [-3.0, 5.0]])
  let product = MarketModelPathwiseCashRebate::new(
    evolution,
    [1.0, 1.5],
    amounts,
    2,
  )
  amounts[(0, 0)] = 99.0
  let curve = @curvestates.LMMCurveState::new(rate_times)
  let counts = [0, 0]
  let flows = pathwise_test_flows(2, 2)
  assert_true(product.next_time_step(curve, counts, flows))
  assert_eq(counts, [1, 1])
  assert_eq(flows[0][0].time_index, 0)
  assert_eq(flows[0][0].amount, [2.0, 0.0, 0.0])
  assert_eq(flows[1][0].amount, [-3.0, 0.0, 0.0])
  let copy = product.clone()
  product.reset()
  assert_true(copy.next_time_step(curve, counts, flows))
  assert_eq(flows[1][0].time_index, 1)
  assert_eq(flows[1][0].amount, [5.0, 0.0, 0.0])
  assert_true(product.next_time_step(curve, counts, flows))
  assert_eq(flows[1][0].time_index, 0)
  let numeraires = Ok(product.suggested_numeraires_checked()) catch {
    error => Err(error)
  }
  assert_true(
    numeraires is Err(@base.QlError::Failure("not implemented (yet?)")),
  )
}
