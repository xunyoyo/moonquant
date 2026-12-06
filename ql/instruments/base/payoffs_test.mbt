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

///|
struct CustomCashNamedPayoff {
  base : @base.StrikedTypePayoffBase
}

///|
impl @valuation.Payoff for CustomCashNamedPayoff with fn name(_) {
  "CashOrNothing"
}

///|
impl @valuation.Payoff for CustomCashNamedPayoff with fn description(self) {
  @valuation.Payoff::name(self)
}

///|
impl @valuation.Payoff for CustomCashNamedPayoff with fn evaluate(_, _) {
  0.0
}

///|
impl @base.TypePayoff for CustomCashNamedPayoff with fn type_payoff_base(_) {
  @base.TypePayoffBase::new(Call)
}

///|
impl @base.StrikedTypePayoff for CustomCashNamedPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
test "built-in binary payoffs report their kinds" {
  let cash : &@base.StrikedTypePayoff = @base.CashOrNothingPayoff::new(
    Call,
    100.0,
    10.0,
  )
  let asset : &@base.StrikedTypePayoff = @base.AssetOrNothingPayoff::new(
    Put,
    100.0,
  )
  assert_true(@base.StrikedTypePayoff::payoff_kind(cash) == @base.CashOrNothing)
  assert_true(
    @base.StrikedTypePayoff::payoff_kind(asset) == @base.AssetOrNothing,
  )
}

///|
test "a custom payoff with a built-in name defaults to Custom" {
  let payoff : &@base.StrikedTypePayoff = CustomCashNamedPayoff::{
    base: @base.StrikedTypePayoffBase::new(Call, 100.0),
  }
  assert_eq(@valuation.Payoff::name(payoff), "CashOrNothing")
  assert_true(@base.StrikedTypePayoff::payoff_kind(payoff) == @base.Custom)
}
