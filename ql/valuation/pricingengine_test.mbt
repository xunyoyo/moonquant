///|
priv struct TestArguments {
  mut value : Int32
  should_fail : Bool
}

///|
priv suberror TestPricingError {
  InvalidArguments
}

///|
impl @valuation.PricingEngineArguments for TestArguments with fn validate(self) {
  if self.should_fail {
    raise TestPricingError::InvalidArguments
  }
}

///|
priv struct TestResults {
  mut value : Int32
}

///|
impl @valuation.PricingEngineResults for TestResults with fn reset(self) {
  self.value = 0
}

///|
test "generic engine resets its results" {
  let results = TestResults::{ value: 42, }
  let engine = @valuation.GenericEngine::new(
    TestArguments::{ value: 7, should_fail: false, },
    results,
  )
  engine.reset()
  assert_eq(engine.get_results().value, 0)
}

///|
test "generic engine update notifies registered observers" {
  let engine = @valuation.GenericEngine::new(
    TestArguments::{ value: 7, should_fail: false, },
    TestResults::{ value: 0, },
  )
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(engine))
  let before_update = observer.verify()
  engine.update()
  assert_true(observer.verify() > before_update)
}

///|
priv struct TestConcreteEngine {
  engine : @valuation.GenericEngine[TestArguments, TestResults]
}

///|
impl @observe.Observable for TestConcreteEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
impl @valuation.AbstractPricingEngine for TestConcreteEngine with fn reset(self) {
  self.engine.reset()
}

///|
impl @valuation.AbstractPricingEngine for TestConcreteEngine with fn calculate(
  self,
) raise {
  let arguments = self.engine.get_arguments()
  @valuation.PricingEngineArguments::validate(arguments)
  self.engine.get_results().value = arguments.value * 2
}

///|
test "abstract engine dispatches calculate and propagates validation errors" {
  let results = TestResults::{ value: 0, }
  let engine = TestConcreteEngine::{
    engine: @valuation.GenericEngine::new(
      TestArguments::{ value: 21, should_fail: false, },
      results,
    ),
  }
  engine.engine.get_arguments().value = 22
  let abstract_engine : &@valuation.AbstractPricingEngine = engine
  abstract_engine.calculate()
  assert_eq(engine.engine.get_results().value, 44)

  let failing = TestConcreteEngine::{
    engine: @valuation.GenericEngine::new(
      TestArguments::{ value: 21, should_fail: true, },
      TestResults::{ value: 0, },
    ),
  }
  let failing_engine : &@valuation.AbstractPricingEngine = failing
  let result : Result[Unit, Error] = Ok(failing_engine.calculate()) catch {
    error => Err(error)
  }
  assert_true(result is Err(TestPricingError::InvalidArguments))
}
