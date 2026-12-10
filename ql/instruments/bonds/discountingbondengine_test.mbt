///|
test "discount curve view follows relinks without exposing relink operations" {
  let today = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let first_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.02, day_counter,
  )
  let second_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.04, day_counter,
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(first_curve))
  let engine = @bonds.DiscountingBondEngine::new(discount_curve=handle)
  let view = engine.discountCurve()
  assert_false(view.empty())
  assert_true(physical_equal(view.get(), first_curve))
  handle.link_to(Some(second_curve))
  assert_true(physical_equal(view.get(), second_curve))
}
