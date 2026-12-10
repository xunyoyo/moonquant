///|
test "GBP LIBOR swap leg tenors switch above one year" {
  let one_year = @time.Period::new(1, @time.Years)
  let twelve_months = @time.Period::new(12, @time.Months)
  let thirteen_months = @time.Period::new(13, @time.Months)
  let three_months = @time.Period::new(3, @time.Months)
  let six_months = @time.Period::new(6, @time.Months)
  let annual = @swap.GbpLiborSwapIsdaFix::new(twelve_months)
  let semiannual = @swap.GbpLiborSwapIsdaFix::new(thirteen_months)
  assert_true(@coupons_swaps.SwapIndex::fixedLegTenor(annual) == one_year)
  assert_true(@coupons_swaps.SwapIndex::fixedLegTenor(semiannual) == six_months)
  guard @coupons_swaps.SwapIndex::iborIndex(annual) is Some(annual_ibor) else {
    fail("expected the annual swap's floating index")
  }
  guard @coupons_swaps.SwapIndex::iborIndex(semiannual) is Some(semiannual_ibor) else {
    fail("expected the semiannual swap's floating index")
  }
  assert_true(@indexes.InterestRateIndex::tenor(annual_ibor) == three_months)
  assert_true(@indexes.InterestRateIndex::tenor(semiannual_ibor) == six_months)

  let clone = annual.clone_with_tenor(thirteen_months)
  assert_true(@indexes.InterestRateIndex::tenor(clone) == thirteen_months)
  assert_true(@coupons_swaps.SwapIndex::fixedLegTenor(clone) == one_year)
  guard @coupons_swaps.SwapIndex::iborIndex(clone) is Some(cloned_ibor) else {
    fail("expected the cloned swap's floating index")
  }
  assert_true(physical_equal(cloned_ibor, annual_ibor))
}

///|
test "GBP LIBOR swap distinguishes omitted and explicitly empty discount curves" {
  let tenor = @time.Period::new(1, @time.Years)
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let discounting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let single_curve = @swap.GbpLiborSwapIsdaFix::new(tenor, forwarding~)
  let dual_curve = @swap.GbpLiborSwapIsdaFix::new(
    tenor,
    forwarding~,
    discounting~,
  )
  assert_false(@coupons_swaps.SwapIndex::exogenousDiscount(single_curve))
  assert_true(@coupons_swaps.SwapIndex::exogenousDiscount(dual_curve))
  let actual_forwarding = @coupons_swaps.SwapIndex::forwardingTermStructure(
    dual_curve,
  )
  let actual_discounting = @coupons_swaps.SwapIndex::discountingTermStructure(
    dual_curve,
  )
  assert_true(
    physical_equal(
      @observe.Observable::node(actual_forwarding),
      @observe.Observable::node(forwarding),
    ),
  )
  assert_true(
    physical_equal(
      @observe.Observable::node(actual_discounting),
      @observe.Observable::node(discounting),
    ),
  )
}
