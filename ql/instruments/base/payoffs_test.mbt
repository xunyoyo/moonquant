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
struct CustomNamedPayoff {
  label : String
}

///|
impl @valuation.Payoff for CustomNamedPayoff with fn name(self) {
  self.label
}

///|
impl @valuation.Payoff for CustomNamedPayoff with fn description(self) {
  self.label
}

///|
impl @valuation.Payoff for CustomNamedPayoff with fn evaluate(_, _) {
  0.0
}

///|
test "exact built-in payoff downcasts accept only their concrete types" {
  let vanilla : &@valuation.Payoff = PlainVanillaPayoff::new(Call, 100.0)
  let null_payoff : &@valuation.Payoff = NullPayoff::new()
  let cash : &@valuation.Payoff = CashOrNothingPayoff::new(Call, 100.0, 5.0)
  let custom_vanilla : &@valuation.Payoff = CustomNamedPayoff::{
    label: "Vanilla",
  }
  let custom_null : &@valuation.Payoff = CustomNamedPayoff::{ label: "Null", }

  guard as_plain_vanilla_payoff(vanilla) is Some(concrete_vanilla) else {
    fail("plain vanilla payoff did not downcast")
  }
  assert_eq(StrikedTypePayoff::strike(concrete_vanilla), 100.0)
  assert_true(as_null_payoff(null_payoff) is Some(_))

  assert_true(as_plain_vanilla_payoff(cash) is None)
  assert_true(as_plain_vanilla_payoff(null_payoff) is None)
  assert_true(as_null_payoff(cash) is None)
  assert_true(as_null_payoff(vanilla) is None)
  assert_true(as_plain_vanilla_payoff(custom_vanilla) is None)
  assert_true(as_null_payoff(custom_null) is None)
}

///|
test "exact payoff downcast slots do not retain previous payoffs" {
  let vanilla : &@valuation.Payoff = PlainVanillaPayoff::new(Put, 75.0)
  let cash : &@valuation.Payoff = CashOrNothingPayoff::new(Call, 100.0, 5.0)
  let null_payoff : &@valuation.Payoff = NullPayoff::new()
  let custom_vanilla : &@valuation.Payoff = CustomNamedPayoff::{
    label: "Vanilla",
  }

  assert_true(as_plain_vanilla_payoff(vanilla) is Some(_))
  assert_true(as_plain_vanilla_payoff(cash) is None)
  assert_true(as_plain_vanilla_payoff(custom_vanilla) is None)
  assert_true(as_null_payoff(null_payoff) is Some(_))
  assert_true(as_null_payoff(vanilla) is None)
  assert_true(as_null_payoff(cash) is None)
  assert_true(as_striked_type_payoff(vanilla) is Some(_))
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

///|
fn assert_striked_downcast(
  payoff : &@valuation.Payoff,
  expected_strike : Double,
  expected_option_type : @valuation.OptionType,
  expected_kind : PayoffKind,
) -> Unit raise {
  let striked = match as_striked_type_payoff(payoff) {
    Some(striked) => striked
    None => @qlbase.ql_fail("built-in striked payoff did not downcast")
  }
  assert_eq(StrikedTypePayoff::strike(striked), expected_strike)
  assert_true(TypePayoff::option_type(striked) == expected_option_type)
  assert_true(StrikedTypePayoff::payoff_kind(striked) == expected_kind)
}

///|
test "built-in striked payoffs safely downcast through valuation Payoff" {
  let vanilla : &@valuation.Payoff = PlainVanillaPayoff::new(Call, 100.0)
  let percentage : &@valuation.Payoff = PercentageStrikePayoff::new(Put, 0.9)
  let asset : &@valuation.Payoff = AssetOrNothingPayoff::new(Call, 101.0)
  let cash : &@valuation.Payoff = CashOrNothingPayoff::new(Put, 102.0, 5.0)
  let gap : &@valuation.Payoff = GapPayoff::new(Call, 103.0, 99.0)
  let super_fund : &@valuation.Payoff = SuperFundPayoff::new(104.0, 110.0)
  let super_share : &@valuation.Payoff = SuperSharePayoff::new(
    105.0, 112.0, 7.0,
  )
  assert_striked_downcast(vanilla, 100.0, Call, PlainVanilla)
  assert_striked_downcast(percentage, 0.9, Put, PercentageStrike)
  assert_striked_downcast(asset, 101.0, Call, AssetOrNothing)
  assert_striked_downcast(cash, 102.0, Put, CashOrNothing)
  assert_striked_downcast(gap, 103.0, Call, Gap)
  assert_striked_downcast(super_fund, 104.0, Call, SuperFund)
  assert_striked_downcast(super_share, 105.0, Call, SuperShare)
}

///|
test "non-striked payoff downcast returns None" {
  let floating : &@valuation.Payoff = FloatingTypePayoff::new(Call)
  assert_true(as_striked_type_payoff(floating) is None)
}

///|
test "successive striked payoff downcasts do not retain the prior slot value" {
  let first : &@valuation.Payoff = PlainVanillaPayoff::new(Call, 90.0)
  let second : &@valuation.Payoff = CashOrNothingPayoff::new(Put, 120.0, 3.0)
  assert_striked_downcast(first, 90.0, Call, PlainVanilla)
  assert_striked_downcast(second, 120.0, Put, CashOrNothing)
}

///|
test "cash-or-nothing payoff cross-package cast is independent" {
  let cash : &@valuation.Payoff = CashOrNothingPayoff::new(Call, 100.0, 10.0)
  let vanilla : &@valuation.Payoff = PlainVanillaPayoff::new(Call, 100.0)
  let floating : &@valuation.Payoff = FloatingTypePayoff::new(Put)
  guard as_cash_or_nothing_payoff(cash) is Some(binary) else {
    fail("cash payoff did not downcast")
  }
  assert_eq(CashOrNothingPayoff::cash_payoff(binary), 10.0)
  assert_true(as_cash_or_nothing_payoff(vanilla) is None)
  assert_true(as_cash_or_nothing_payoff(floating) is None)
  assert_true(as_cash_or_nothing_payoff(cash) is Some(_))
  assert_true(as_striked_type_payoff(cash) is Some(_))
  assert_true(as_cash_or_nothing_payoff(vanilla) is None)
}
