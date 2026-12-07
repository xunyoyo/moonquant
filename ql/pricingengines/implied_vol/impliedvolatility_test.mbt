///|
priv struct ImpliedVolTestArguments {
  quote : @quotes.SimpleQuote
  mut setup_count : Int32
  mut validate_count : Int32
}

///|
impl @valuation.PricingEngineArguments for ImpliedVolTestArguments with fn validate(
  self,
) {
  self.validate_count += 1
}

///|
priv struct ImpliedVolTestEngine {
  core : @valuation.GenericEngine[
    ImpliedVolTestArguments,
    @valuation.InstrumentResults,
  ]
  supply_value : Bool
}

///|
impl @observe.Observable for ImpliedVolTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for ImpliedVolTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for ImpliedVolTestEngine with fn calculate(
  self,
) raise {
  if self.supply_value {
    let arguments = self.core.get_arguments()
    self.core
    .get_results()
    .set_values(value=@quotes.Quote::value(arguments.quote) * 2.0)
  }
}

///|
fn make_implied_vol_test_binding(
  quote : @quotes.SimpleQuote,
  supply_value : Bool,
) -> (@valuation.EngineBinding, ImpliedVolTestArguments) {
  let arguments = ImpliedVolTestArguments::{
    quote,
    setup_count: 0,
    validate_count: 0,
  }
  let core = @valuation.GenericEngine::new(
    arguments,
    @valuation.InstrumentResults::new(),
  )
  let engine = ImpliedVolTestEngine::{ core, supply_value, }
  let engine_interface : &@valuation.AbstractPricingEngine = engine
  let binding = @valuation.EngineBinding::new(
    engine_interface,
    core,
    fn(arguments) { arguments.setup_count += 1 },
    fn(_results) {  },
  )
  (binding, arguments)
}

///|
test "calculate solves the linked quote and prepares engine arguments once" {
  let quote = @quotes.SimpleQuote::new(Some(0.2))
  let (binding, arguments) = make_implied_vol_test_binding(quote, true)
  let result = @implied_vol.ImpliedVolatilityHelper::calculate(
    binding, quote, 0.8, 1.0e-10, 100, 0.0, 1.0,
  )
  assert_true((result - 0.4).abs() < 1.0e-8)
  assert_eq(arguments.setup_count, 1)
  assert_eq(arguments.validate_count, 1)
}

///|
test "calculate reports missing pricing results" {
  let quote = @quotes.SimpleQuote::new(Some(0.2))
  let (binding, _) = make_implied_vol_test_binding(quote, false)
  let result : Result[Double, Error] = Ok(
    @implied_vol.ImpliedVolatilityHelper::calculate(
      binding, quote, 0.8, 1.0e-10, 100, 0.0, 1.0,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(_))
}
