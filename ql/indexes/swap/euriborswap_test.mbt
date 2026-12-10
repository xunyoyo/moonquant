///|
test "Euribor swap fixing families use the matching name and floating tenor" {
  let short_tenor = @time.Period::new(1, @time.Years)
  let long_tenor = @time.Period::new(2, @time.Years)
  let discounting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let a = @swap.EuriborSwapIsdaFixA::new(short_tenor)
  let b = @swap.EuriborSwapIsdaFixB::new(long_tenor, discounting~)
  let ifr = @swap.EuriborSwapIfrFix::new(long_tenor)
  let conventions : Array[(&@coupons_swaps.SwapIndex, String, Int32)] = [
    (a, "EuriborSwapIsdaFixA", 3),
    (b, "EuriborSwapIsdaFixB", 6),
    (ifr, "EuriborSwapIfrFix", 6),
  ]
  for entry in conventions {
    let (index, family_name, floating_months) = entry
    assert_eq(@indexes.InterestRateIndex::family_name(index), family_name)
    assert_eq(@indexes.InterestRateIndex::fixing_days(index), 2)
    assert_true(@coupons_swaps.SwapIndex::fixedLegTenor(index) == short_tenor)
    assert_true(
      @coupons_swaps.SwapIndex::fixedLegConvention(index) ==
      @time.ModifiedFollowing,
    )
    guard @coupons_swaps.SwapIndex::iborIndex(index) is Some(ibor) else {
      fail("expected the Euribor floating index")
    }
    assert_eq(@indexes.InterestRateIndex::family_name(ibor), "Euribor")
    assert_true(
      @indexes.InterestRateIndex::tenor(ibor) ==
      @time.Period::new(floating_months, @time.Months),
    )
  }
  assert_false(@coupons_swaps.SwapIndex::exogenousDiscount(a))
  assert_true(@coupons_swaps.SwapIndex::exogenousDiscount(b))
}
