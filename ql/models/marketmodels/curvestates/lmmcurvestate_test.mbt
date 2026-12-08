///|
fn assert_uninitialized(
  read_rates : () -> Array[Double] raise @base.QlError,
) -> Unit raise {
  let result = Ok(read_rates()) catch { error => Err(error) }
  match result {
    Err(error) => assert_eq(error.message(), "curve state not initialized yet")
    Ok(_) => fail("expected an uninitialized curve state error")
  }
}

///|
test "LMM checked and trait rate accessors" {
  let curve = @curvestates.LMMCurveState::new([0.5, 1.0, 1.75, 2.0])
  assert_uninitialized(() => curve.forward_rates_checked())
  assert_uninitialized(() => curve.coterminal_swap_rates_checked())
  assert_uninitialized(() => curve.cm_swap_rates_checked(2))
  curve.set_on_discount_ratios([2.75, 2.5, 2.25, 2.0])
  let state : &@marketmodels.CurveState = curve
  assert_eq(state.forward_rates(), curve.forward_rates_checked())
  assert_eq(curve.forward_rates(), state.forward_rates())
  assert_eq(
    state.coterminal_swap_rates(),
    curve.coterminal_swap_rates_checked(),
  )
  assert_eq(state.cm_swap_rates(2), curve.cm_swap_rates_checked(2))
  assert_eq(state.rate_taus(), [0.5, 0.75, 0.25])
  assert_eq(state.discount_ratio(0, 3), 1.375)
  assert_eq(state.forward_rate(2), 0.5)
  assert_eq(state.coterminal_swap_annuity(3, 1), 1.09375)
  assert_eq(state.coterminal_swap_annuity(3, 0), 1.71875)
  assert_eq(state.coterminal_swap_annuity(1, 1), 2.1875 / 2.5)
  assert_eq(state.coterminal_swap_rate(0), 0.375 / 1.71875)
  assert_eq(state.cm_swap_annuity(3, 0, 2), 1.46875)
  assert_eq(state.cm_swap_rate(0, 2), 0.25 / 1.46875)
  let snapshot = state.forward_rates()
  snapshot[0] = -1.0
  assert_eq(state.forward_rate(0), (2.75 / 2.5 - 1.0) / 0.5)

  let clone = state.clone()
  curve.set_on_forward_rates([99.0, 0.0, 0.0], first_valid_index=1)
  assert_eq(state.discount_ratio(1, 3), 1.0)
  assert_eq(state.coterminal_swap_annuity(3, 1), 1.0)
  assert_eq(state.forward_rates(), [(2.75 / 2.5 - 1.0) / 0.5, 0.0, 0.0])
  assert_eq(clone.discount_ratio(1, 3), 1.25)
  assert_eq(clone.coterminal_swap_annuity(3, 1), 1.09375)
  let expired = Ok(state.forward_rate(0)) catch {
    error => Err(error.message())
  }
  let terminal = Ok(state.forward_rate(3)) catch {
    error => Err(error.message())
  }
  assert_eq(expired, Err("invalid index"))
  assert_eq(terminal, Err("invalid index"))
}
