///|
struct PlainLabeledCustomBasketPayoff {
  base : @instruments.StrikedTypePayoffBase
}

///|
impl @valuation.Payoff for PlainLabeledCustomBasketPayoff with fn name(_) {
  "Custom"
}

///|
impl @valuation.Payoff for PlainLabeledCustomBasketPayoff with fn description(
  self,
) {
  @valuation.Payoff::name(self)
}

///|
impl @valuation.Payoff for PlainLabeledCustomBasketPayoff with fn evaluate(
  self,
  price,
) raise {
  match @instruments.TypePayoff::option_type(self) {
    @valuation.Call =>
      (price - @instruments.StrikedTypePayoff::strike(self)).max(0.0)
    @valuation.Put =>
      (@instruments.StrikedTypePayoff::strike(self) - price).max(0.0)
  }
}

///|
impl @valuation.Payoff for PlainLabeledCustomBasketPayoff with fn publish_self(
  self,
) {
  @instruments.publish_striked_type_payoff(self)
}

///|
impl @instruments.TypePayoff for PlainLabeledCustomBasketPayoff with fn type_payoff_base(
  self,
) {
  self.base.type_payoff_base
}

///|
impl @instruments.StrikedTypePayoff for PlainLabeledCustomBasketPayoff with fn striked_type_payoff_base(
  self,
) {
  self.base
}

///|
impl @instruments.StrikedTypePayoff for PlainLabeledCustomBasketPayoff with fn payoff_kind(
  _,
) {
  @instruments.PlainVanilla
}

///|
fn check_stulz_rejects_custom_plain_labeled_payoff(
  basket_payoff : &@options.BasketPayoff,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let option = @options.BasketOption::new(
      basket_payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine = @basket.StulzEngine::new(
      basket_test_process(100.0, 0.02, 0.0, 0.2),
      basket_test_process(90.0, 0.02, 0.0, 0.2),
      0.25,
    )
    option.set_pricing_engine(engine)
    let result = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Requirement("non-plain payoff given")),
    )
  })
}

///|
test "Stulz rejects custom payoffs carrying the plain vanilla label" {
  let payoff = PlainLabeledCustomBasketPayoff::{
    base: @instruments.StrikedTypePayoffBase::new(@valuation.Call, 100.0),
  }
  let minimum : &@options.BasketPayoff = @options.MinBasketPayoff::new(payoff)
  let maximum : &@options.BasketPayoff = @options.MaxBasketPayoff::new(payoff)
  check_stulz_rejects_custom_plain_labeled_payoff(minimum)
  check_stulz_rejects_custom_plain_labeled_payoff(maximum)
}

///|
struct TestSpreadVanillaEngine {
  base : @basket.SpreadBlackScholesVanillaEngineBase
}

///|
impl @observe.Observable for TestSpreadVanillaEngine with fn node(self) {
  @observe.Observable::node(self.base.core)
}

///|
impl @valuation.AbstractPricingEngine for TestSpreadVanillaEngine with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(
    @valuation.GenericEngine::get_results(self.base.core),
  )
}

///|
impl @valuation.AbstractPricingEngine for TestSpreadVanillaEngine with fn calculate(
  self,
) raise {
  @basket.SpreadBlackScholesVanillaEngine::calculate_from_arguments(self)
}

///|
impl @options.BasketOptionEngine for TestSpreadVanillaEngine with fn core(self) {
  self.base.core
}

///|
impl @basket.SpreadBlackScholesVanillaEngine for TestSpreadVanillaEngine with fn spread_base(
  self,
) {
  self.base
}

///|
impl @basket.SpreadBlackScholesVanillaEngine for TestSpreadVanillaEngine with fn calculate_spread(
  _,
  _,
  _,
  _,
  _,
  _,
  _,
  _,
) {
  0.0
}

///|
test "spread engine rejects custom payoffs carrying the plain vanilla label" {
  @observe.with_saved_settings(fn() raise {
    let (today, expiry) = basket_test_dates()
    @observe.Settings::set(evaluation_date=Some(today))
    let custom = PlainLabeledCustomBasketPayoff::{
      base: @instruments.StrikedTypePayoffBase::new(@valuation.Call, 100.0),
    }
    let option = @options.BasketOption::new(
      @options.SpreadBasketPayoff::new(custom),
      @valuation.EuropeanExercise::new(expiry),
    )
    let engine = TestSpreadVanillaEngine::{
      base: @basket.SpreadBlackScholesVanillaEngineBase::new(
        basket_test_process(100.0, 0.02, 0.0, 0.2),
        basket_test_process(90.0, 0.02, 0.0, 0.2),
        0.25,
      ),
    }
    option.set_pricing_engine(engine)
    let result = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Requirement("non-plain payoff given")),
    )
  })
}
