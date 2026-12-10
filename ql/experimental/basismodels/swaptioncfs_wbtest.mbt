///|
test "swaption cash flow collection inspectors return copies" {
  let original_date = @time.Date::new(2025, 1, 2)
  let replacement_date = @time.Date::new(2025, 1, 3)
  let original_flow : &@core.CashFlow = @core.SimpleCashFlow::new(
    100.0, original_date,
  )
  let replacement_flow : &@core.CashFlow = @core.SimpleCashFlow::new(
    200.0, replacement_date,
  )
  let ibor_flows = IborLegCashFlows::{
    ref_date_: original_date,
    float_leg_: [original_flow],
    float_times_: [1.0],
    float_weights_: [100.0],
  }
  let ibor_leg = ibor_flows.floatLeg()
  ibor_leg[0] = replacement_flow
  assert_eq(@observe.Event::date(ibor_flows.floatLeg()[0]), original_date)
  let ibor_times = ibor_flows.floatTimes()
  ibor_times[0] = 2.0
  assert_eq(ibor_flows.floatTimes()[0], 1.0)
  let ibor_weights = ibor_flows.floatWeights()
  ibor_weights[0] = 0.0
  assert_eq(ibor_flows.floatWeights()[0], 100.0)

  let swap_flows = SwapCashFlows::{
    ibor_leg_cashflows: ibor_flows,
    fixed_leg_: [original_flow],
    fixed_times_: [3.0],
    fixed_weights_: [400.0],
    annuity_weights_: [500.0],
  }
  let swap_float_leg = swap_flows.floatLeg()
  swap_float_leg[0] = replacement_flow
  assert_eq(@observe.Event::date(swap_flows.floatLeg()[0]), original_date)
  let swap_float_times = swap_flows.floatTimes()
  swap_float_times[0] = 2.0
  assert_eq(swap_flows.floatTimes()[0], 1.0)
  let swap_float_weights = swap_flows.floatWeights()
  swap_float_weights[0] = 0.0
  assert_eq(swap_flows.floatWeights()[0], 100.0)
  let fixed_leg = swap_flows.fixedLeg()
  fixed_leg[0] = replacement_flow
  assert_eq(@observe.Event::date(swap_flows.fixedLeg()[0]), original_date)
  let fixed_times = swap_flows.fixedTimes()
  fixed_times[0] = 2.0
  assert_eq(swap_flows.fixedTimes()[0], 3.0)
  let fixed_weights = swap_flows.fixedWeights()
  fixed_weights[0] = 0.0
  assert_eq(swap_flows.fixedWeights()[0], 400.0)
  let annuity_weights = swap_flows.annuityWeights()
  annuity_weights[0] = 0.0
  assert_eq(swap_flows.annuityWeights()[0], 500.0)

  let swaption_flows = SwaptionCashFlows::{
    swap_cashflows: swap_flows,
    swaption_: None,
    exercise_times_: [6.0],
  }
  let exercise_times = swaption_flows.exerciseTimes()
  exercise_times[0] = 2.0
  assert_eq(swaption_flows.exerciseTimes()[0], 6.0)
}
