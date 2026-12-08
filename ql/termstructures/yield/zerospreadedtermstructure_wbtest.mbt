///|
test "constant zero and forward spreads use their respective compounding" {
  let today = @time.Date::new(2025, 1, 1)
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let base = relink_curve_handle()
  let quote = @quotes.SimpleQuote::new(Some(0.02))
  let spread = @quotes.quote_handle(quote)
  let zero : &YieldTermStructure = ZeroSpreadedTermStructure::new(
    base,
    spread,
    compounding=@curvebase.Compounded,
    frequency=@time.Annual,
  )
  let forward : &YieldTermStructure = ForwardSpreadedTermStructure::new(
    base, spread,
  )
  assert_true(
    (Ok(zero.discount_time(2.0)) catch { error => Err(error) })
    is Err(Failure("empty handle")),
  )
  base.link_to(
    Some(
      FlatForward::with_rate(
        today,
        0.04,
        counter,
        compounding=@curvebase.Compounded,
        frequency=@time.Annual,
      ),
    ),
  )
  assert_true((zero.discount_time(2.0) - 1.0 / (1.06 * 1.06)).abs() < 1.0e-12)
  assert_true(
    (forward.discount_time(2.0) - @math.exp(-0.04) / (1.04 * 1.04)).abs() <
    1.0e-12,
  )
  let revision = @observe.Observable::node(zero).verify()
  quote.set_value(0.01)
  assert_true(@observe.Observable::node(zero).verify() > revision)
  assert_true((zero.discount_time(2.0) - 1.0 / (1.05 * 1.05)).abs() < 1.0e-12)
  assert_true(
    (forward.discount_time(2.0) - @math.exp(-0.02) / (1.04 * 1.04)).abs() <
    1.0e-12,
  )
  @curvebase.TermStructure::update(zero)
  YieldTermStructure::update(forward)
}
