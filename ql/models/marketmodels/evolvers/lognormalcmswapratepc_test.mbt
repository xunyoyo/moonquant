///|
fn terminal_swap_drift(last_swap : Double) -> Double {
  let annuity = 0.5 * (1.0 + 0.5 * last_swap) + 0.5
  -0.06 * (last_swap + 0.02) * 0.5 * 0.5 / annuity
}

///|
test "swap-rate predictor-correctors average the initial and predicted drifts" {
  let model = two_rate_model()
  let factory : ScriptedFactory = { steps: 0, }
  let cms = @evolvers.LogNormalCmSwapRatePc::new(2, model, factory, [2, 2])
  let cot = @evolvers.LogNormalCotSwapRatePc::new(model, factory, [2, 2])
  let cms_initial = @curvestates.CMSwapCurveState::new(
    model.evolution.rate_times(),
    2,
  )
  let cot_initial = @curvestates.CoterminalSwapCurveState::new(
    model.evolution.rate_times(),
  )
  cms_initial.set_on_cm_swap_rates([0.05, 0.07])
  cot_initial.set_on_coterminal_swap_rates([0.05, 0.07])
  cms.set_cm_swap_rates([0.05, 0.07])
  cot.set_coterminal_swap_rates([0.05, 0.07])
  cms.set_initial_state(cms_initial)
  cot.set_initial_state(cot_initial)

  let predicted_last = 0.09 * @math.exp(0.3 * 0.5 - 0.5 * 0.3 * 0.3) - 0.02
  let drift = (terminal_swap_drift(0.07) + terminal_swap_drift(predicted_last)) /
    2.0
  let expected_first = 0.06 * @math.exp(drift + 0.2 * 0.5 - 0.5 * 0.2 * 0.2) -
    0.01
  let expected_last = (predicted_last + 0.02) *
    @math.exp(0.4 * -0.25 - 0.5 * 0.4 * 0.4) -
    0.02
  let evolvers : Array[&@marketmodels.MarketModelEvolver] = [cms, cot]
  for evolver in evolvers {
    assert_eq(evolver.start_new_path(), 0.75)
    assert_eq(evolver.advance_step(), 0.8)
    assert_eq(evolver.current_step(), 1)
    let state = evolver.current_state()
    @testkit.assert_close_fraction(
      state.coterminal_swap_rate(0),
      expected_first,
      1.0e-12,
    )
    @testkit.assert_close_fraction(
      state.coterminal_swap_rate(1),
      predicted_last,
      1.0e-12,
    )
    assert_eq(evolver.advance_step(), 0.8)
    assert_eq(evolver.current_step(), 2)
    let state = evolver.current_state()
    @testkit.assert_close_fraction(
      state.cm_swap_rate(0, 2),
      expected_first,
      1.0e-12,
    )
    @testkit.assert_close_fraction(
      state.cm_swap_rate(1, 2),
      expected_last,
      1.0e-12,
    )
  }
}
