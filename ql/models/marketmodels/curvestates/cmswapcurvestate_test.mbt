///|
test "CMS checked and trait rate accessors" {
  let curve = @curvestates.CMSwapCurveState::new([0.5, 1.0, 1.75, 2.0], 2)
  assert_uninitialized(() => curve.forward_rates_checked())
  assert_uninitialized(() => curve.coterminal_swap_rates_checked())
  assert_uninitialized(() => curve.cm_swap_rates_checked(2))
  assert_uninitialized(() => curve.cm_swap_rates_checked(1))
  let rates = [0.25 / 1.46875, 0.25 / 1.09375, 0.5]
  curve.set_on_cm_swap_rates(rates)
  let state : &@marketmodels.CurveState = curve
  assert_eq(state.forward_rates(), curve.forward_rates_checked())
  assert_eq(curve.forward_rates(), state.forward_rates())
  assert_eq(
    state.coterminal_swap_rates(),
    curve.coterminal_swap_rates_checked(),
  )
  assert_eq(state.cm_swap_rates(2), curve.cm_swap_rates_checked(2))
  assert_eq(state.cm_swap_rates(1), curve.cm_swap_rates_checked(1))
  @testkit.assert_close_fraction(state.discount_ratio(0, 3), 1.375, 1.0e-14)
  @testkit.assert_close_fraction(state.forward_rate(0), 0.2, 1.0e-14)
  @testkit.assert_close_fraction(
    state.coterminal_swap_rate(0),
    0.375 / 1.71875,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    state.coterminal_swap_annuity(3, 0),
    1.71875,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    state.cm_swap_annuity(1, 0, 2),
    1.46875 / 1.25,
    1.0e-14,
  )
  @testkit.assert_close_fraction(state.cm_swap_annuity(3, 0, 1), 0.625, 1.0e-14)
  assert_eq(state.cm_swap_rate(0, 2), rates[0])
  @testkit.assert_close_fraction(state.cm_swap_rate(0, 1), 0.2, 1.0e-14)
  assert_eq(state.cm_swap_rates(2), rates)

  let snapshot = state.cm_swap_rates(2)
  snapshot[1] = 99.0
  let clone = state.clone()
  curve.set_on_cm_swap_rates([99.0, 0.0, 0.0], first_valid_index=1)
  assert_eq(state.cm_swap_rates(2), [rates[0], 0.0, 0.0])
  assert_eq(state.discount_ratio(1, 3), 1.0)
  assert_eq(clone.cm_swap_rates(2), rates)
  @testkit.assert_close_fraction(clone.discount_ratio(1, 3), 1.25, 1.0e-14)
}
