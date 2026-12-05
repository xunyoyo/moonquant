///|
priv struct TestPayoff {
  strike : Double
}

///|
impl @valuation.Payoff for TestPayoff with fn name(_) {
  "Test payoff"
}

///|
impl @valuation.Payoff for TestPayoff with fn description(_) {
  "Test payoff at strike 100"
}

///|
impl @valuation.Payoff for TestPayoff with fn evaluate(self, price) {
  price - self.strike
}

///|
test "payoff default accept visits the payoff once" {
  let payoff : &@valuation.Payoff = TestPayoff::{ strike: 100.0, }
  let mut visits = 0
  let visitor = @observe.Visitor::new(fn(visited : &@valuation.Payoff) raise {
    visits += 1
    assert_eq(visited.name(), "Test payoff")
    assert_eq(visited.description(), "Test payoff at strike 100")
    assert_eq(visited.evaluate(107.0), 7.0)
  })
  payoff.accept(visitor)
  assert_eq(visits, 1)
}

///|
priv struct CountingPayoff {
  mut accepts : Int32
}

///|
impl @valuation.Payoff for CountingPayoff with fn name(_) {
  "Counting payoff"
}

///|
impl @valuation.Payoff for CountingPayoff with fn description(_) {
  "Counting payoff"
}

///|
impl @valuation.Payoff for CountingPayoff with fn evaluate(_, price) {
  price
}

///|
impl @valuation.Payoff for CountingPayoff with fn accept(self, visitor) {
  self.accepts += 1
  @valuation.accept_default(self, visitor)
}

///|
test "payoff accept dispatches through a payoff trait object" {
  let concrete = CountingPayoff::{ accepts: 0, }
  let payoff : &@valuation.Payoff = concrete
  let mut visits = 0
  let visitor = @observe.Visitor::new(fn(visited : &@valuation.Payoff) raise {
    assert_eq(concrete.accepts, 1)
    assert_eq(visited.name(), "Counting payoff")
    visits += 1
  })
  payoff.accept(visitor)
  assert_eq(concrete.accepts, 1)
  assert_eq(visits, 1)
}

///|
priv suberror VisitorError {
  VisitFailed
}

///|
test "payoff default accept propagates visitor errors" {
  let payoff : &@valuation.Payoff = TestPayoff::{ strike: 100.0, }
  let visitor = @observe.Visitor::new(fn(_ : &@valuation.Payoff) raise {
    raise VisitorError::VisitFailed
  })
  let result : Result[Unit, Error] = Ok(payoff.accept(visitor)) catch {
    error => Err(error)
  }
  assert_true(result is Err(VisitorError::VisitFailed))
}
