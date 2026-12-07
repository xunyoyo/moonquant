///|
test "CurveStateBase validates and derives time steps" {
  let base = CurveStateBase::new([0.5, 1.0, 1.75])
  assert_eq(base.number_of_rates(), 2)
  assert_eq(base.rate_times(), [0.5, 1.0, 1.75])
  assert_eq(base.rate_taus(), [0.5, 0.75])
}

///|
test "discount ratios convert to forward, coterminal, and constant maturity rates" {
  let ds = [1.0, 0.95, 0.9, 0.85]
  let taus = [0.5, 0.5, 0.5]
  let fwds = Array::make(3, 0.0)
  forwardsFromDiscountRatios(0, ds, taus, fwds)
  assert_eq(fwds[0], (1.0 - 0.95) / (0.95 * 0.5))

  let cot_rates = Array::make(3, 0.0)
  let cot_annuities = Array::make(3, 0.0)
  coterminalFromDiscountRatios(0, ds, taus, cot_rates, cot_annuities)
  assert_true(cot_annuities[0] > cot_annuities[1])
  assert_true(cot_rates[0] > 0.0)

  let cms_rates = Array::make(3, 0.0)
  let cms_annuities = Array::make(3, 0.0)
  constantMaturityFromDiscountRatios(2, 0, ds, taus, cms_rates, cms_annuities)
  assert_true(cms_annuities[0] > 0.0)
  assert_true(cms_rates[0] > 0.0)
}
