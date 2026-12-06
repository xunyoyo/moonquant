///|
test "plain vanilla payoff accepts a concrete visitor" {
  let payoff = PlainVanillaPayoff::new(Call, 100.0)
  let mut visits = 0
  let visitor = @observe.Visitor::new(fn(visited : PlainVanillaPayoff) raise {
    visits += 1
    assert_eq(StrikedTypePayoff::strike(visited), 100.0)
  })
  payoff.accept(visitor)
  assert_eq(visits, 1)
}
