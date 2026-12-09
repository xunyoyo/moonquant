///|
test "bootstraptraits previous iteration guesses agree through both entries" {
  let reference_date = @time.Date::new(2024, 1, 1)
  let second_date = reference_date.add_days(730)
  let curve = bootstrap_test_curve(reference_date, [])
  curve.dates_ = [reference_date, reference_date.add_days(365), second_date]
  curve.times_ = curve.dates_.map(date => {
    @curvebase.TermStructure::time_from_reference(curve, date)
  })
  curve.data_ = [1.0, 1.0, 1.0]

  let zero_yield = ZeroYield::new()
  let zero_guess = BootstrapTraits::guess(zero_yield, 2, curve, true, 0)
  let zero_checked = BootstrapTraits::guess_checked(
    zero_yield, 2, curve, true, 0,
  )
  assert_eq(zero_guess, 1.0)
  assert_eq(zero_checked, 1.0)
  assert_true((zero_guess - zero_checked).abs() < 1.0e-14)

  let forward = ForwardRate::new()
  let forward_guess = BootstrapTraits::guess(forward, 2, curve, true, 0)
  let forward_checked = BootstrapTraits::guess_checked(
    forward, 2, curve, true, 0,
  )
  assert_eq(forward_guess, 1.0)
  assert_eq(forward_checked, 1.0)
  assert_true((forward_guess - forward_checked).abs() < 1.0e-14)

  let simple_zero = SimpleZeroYield::new()
  let simple_guess = BootstrapTraits::guess(simple_zero, 2, curve, true, 0)
  let simple_checked = BootstrapTraits::guess_checked(
    simple_zero, 2, curve, true, 0,
  )
  assert_eq(simple_guess, 1.0)
  assert_eq(simple_checked, 1.0)
  assert_true((simple_guess - simple_checked).abs() < 1.0e-14)
}

///|
test "bootstraptraits values have public constructors" {
  assert_eq(BootstrapTraits::max_iterations(Discount::new()), 100)
  assert_eq(BootstrapTraits::max_iterations(ZeroYield::new()), 100)
  assert_eq(BootstrapTraits::max_iterations(ForwardRate::new()), 100)
  assert_eq(BootstrapTraits::max_iterations(SimpleZeroYield::new()), 100)
}
