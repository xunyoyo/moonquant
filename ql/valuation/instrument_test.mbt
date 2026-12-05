///|
priv struct BindingTestArguments {
  trace : Array[String]
  mut valid : Bool
}

///|
impl @valuation.PricingEngineArguments for BindingTestArguments with fn validate(
  self,
) {
  self.trace.push("validate")
  @base.ql_require(self.valid, "invalid instrument arguments")
}

///|
priv struct BindingTestResults {
  base : @valuation.InstrumentResults
  mut derived : Double
}

///|
impl @valuation.PricingEngineResults for BindingTestResults with fn reset(self) {
  @valuation.PricingEngineResults::reset(self.base)
  self.derived = 0.0
}

///|
impl @valuation.InstrumentEngineResults for BindingTestResults with fn instrument_results(
  self,
) {
  self.base
}

///|
priv struct BindingTestEngine {
  core : @valuation.GenericEngine[BindingTestArguments, BindingTestResults]
  mut value : Double
  date : @time.Date
}

///|
fn BindingTestEngine::new(
  value : Double,
  date : @time.Date,
) -> BindingTestEngine {
  {
    core: @valuation.GenericEngine::new(
      BindingTestArguments::{ trace: [], valid: false, },
      BindingTestResults::{
        base: @valuation.InstrumentResults::new(value=-1.0),
        derived: -1.0,
      },
    ),
    value,
    date,
  }
}

///|
impl @observe.Observable for BindingTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for BindingTestEngine with fn reset(self) {
  self.core.get_arguments().trace.push("reset")
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for BindingTestEngine with fn calculate(
  self,
) raise {
  self.core.get_arguments().trace.push("calculate")
  let results = self.core.get_results()
  assert_true(results.base.value is None)
  assert_true(results.base.additional_results.is_empty())
  assert_eq(results.derived, 0.0)
  results.base.set_values(
    value=self.value,
    error_estimate=0.25,
    valuation_date=self.date,
  )
  results.base.additional_results.set(
    "label",
    @valuation.AdditionalResult::Text("test"),
  )
  results.base.additional_results.set(
    "curve",
    @valuation.AdditionalResult::Vector([1.0, 2.0]),
  )
  results.derived = 3.0
}

///|
priv struct BindingTestInstrument {
  base : @valuation.InstrumentBase
  maturity : @time.Date?
  mut valid : Bool
  mut derived : Double
}

///|
fn BindingTestInstrument::new(
  maturity? : @time.Date,
) -> BindingTestInstrument raise {
  {
    base: @valuation.InstrumentBase::new(),
    maturity,
    valid: true,
    derived: 0.0,
  }
}

///|
impl @observe.Observable for BindingTestInstrument with fn node(self) {
  self.base.node()
}

///|
impl @valuation.Instrument for BindingTestInstrument with fn base(self) {
  self.base
}

///|
impl @valuation.Instrument for BindingTestInstrument with fn is_expired(self) {
  match (@observe.Settings::current().evaluation_date(), self.maturity) {
    (Some(date), Some(maturity)) => date > maturity
    _ => false
  }
}

///|
fn BindingTestInstrument::bind(
  self : BindingTestInstrument,
  engine : BindingTestEngine,
) -> Unit raise {
  let instrument : &@valuation.Instrument = self
  let binding = @valuation.EngineBinding::new(
    engine,
    engine.core,
    fn(arguments) {
      arguments.trace.push("setup")
      arguments.valid = self.valid
    },
    fn(results) raise {
      engine.core.get_arguments().trace.push("fetch")
      self.derived = instrument.npv() + results.derived
    },
  )
  instrument.set_pricing_engine(Some(binding))
}

///|
test "instrument installs current base results before derived fetch, including repricing" {
  let date = @time.Date::new(2026, 2, 1)
  let fixture = BindingTestInstrument::new()
  let instrument : &@valuation.Instrument = fixture
  let engine = BindingTestEngine::new(12.5, date)
  let trace = engine.core.get_arguments().trace
  fixture.bind(engine)
  assert_eq(instrument.npv(), 12.5)
  assert_eq(fixture.derived, 15.5)
  assert_eq(instrument.error_estimate(), 0.25)
  assert_eq(instrument.valuation_date(), date)
  assert_eq(trace, ["reset", "setup", "validate", "calculate", "fetch"])
  engine.value = 24.0
  engine.core.update()
  trace.clear()
  assert_eq(instrument.npv(), 24.0)
  assert_eq(fixture.derived, 27.0)
  assert_eq(trace, ["reset", "setup", "validate", "calculate", "fetch"])
}

///|
test "instrument validation failure stops calculation and can be retried" {
  let date = @time.Date::new(2026, 2, 1)
  let fixture = BindingTestInstrument::new()
  let instrument : &@valuation.Instrument = fixture
  let engine = BindingTestEngine::new(12.5, date)
  let trace = engine.core.get_arguments().trace
  fixture.valid = false
  fixture.bind(engine)
  let failed = Ok(instrument.npv()) catch { error => Err(error) }
  assert_true(
    failed is Err(@base.QlError::Requirement("invalid instrument arguments")),
  )
  assert_eq(trace, ["reset", "setup", "validate"])
  assert_false(instrument.is_calculated())
  fixture.valid = true
  trace.clear()
  assert_eq(instrument.npv(), 12.5)
  assert_eq(trace, ["reset", "setup", "validate", "calculate", "fetch"])
}

///|
test "instrument snapshots additional results in key order with independent vectors" {
  let date = @time.Date::new(2026, 2, 1)
  let fixture = BindingTestInstrument::new()
  let instrument : &@valuation.Instrument = fixture
  let engine = BindingTestEngine::new(12.5, date)
  fixture.bind(engine)
  let snapshot = instrument.additional_results()
  assert_eq(snapshot.keys().collect(), ["curve", "label"])
  match snapshot.get("curve") {
    Some(Vector(values)) => values[0] = -1.0
    _ => fail("curve missing from snapshot")
  }
  snapshot.clear()
  let engine_results = engine.core.get_results().base.additional_results
  match engine_results.get("curve") {
    Some(Vector(values)) => values[0] = -2.0
    _ => fail("curve missing from engine results")
  }
  engine_results.clear()
  match instrument.result("curve") {
    Vector(values) => {
      assert_eq(values, [1.0, 2.0])
      values[0] = -3.0
    }
    _ => fail("curve result should be a vector")
  }
  match instrument.result("curve") {
    Vector(values) => assert_eq(values, [1.0, 2.0])
    _ => fail("curve result should be a vector")
  }
  assert_true(instrument.result("label") is Text("test"))
}

///|
test "instrument swaps pricing engine observations and expires on an evaluation date change" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2026, 2, 1)
    @observe.Settings::set(evaluation_date=Some(date))
    let fixture = BindingTestInstrument::new(maturity=date)
    let instrument : &@valuation.Instrument = fixture
    let first = BindingTestEngine::new(12.5, date)
    let second = BindingTestEngine::new(28.0, date)
    assert_true(instrument.pricing_engine() is None)
    let unbound = Ok(instrument.npv()) catch { error => Err(error) }
    assert_true(
      unbound is Err(@base.QlError::Requirement("null pricing engine")),
    )
    fixture.bind(first)
    assert_eq(instrument.npv(), 12.5)
    fixture.bind(second)
    assert_eq(instrument.npv(), 28.0)
    match instrument.pricing_engine() {
      Some(engine) =>
        assert_true(
          physical_equal(
            @observe.Observable::node(engine),
            @observe.Observable::node(second),
          ),
        )
      None => fail("second pricing engine missing")
    }
    second.value = 32.0
    first.core.update()
    assert_eq(instrument.npv(), 28.0)
    second.core.update()
    assert_eq(instrument.npv(), 32.0)
    let trace = second.core.get_arguments().trace
    trace.clear()
    @observe.Settings::set(evaluation_date=Some(date.add_days(1)))
    assert_eq(instrument.npv(), 0.0)
    assert_eq(instrument.error_estimate(), 0.0)
    assert_true(instrument.additional_results().is_empty())
    let date_result = Ok(instrument.valuation_date()) catch {
      error => Err(error)
    }
    assert_true(
      date_result
      is Err(@base.QlError::Requirement("valuation date not provided")),
    )
    let curve_result = Ok(instrument.result("curve")) catch {
      error => Err(error)
    }
    assert_true(
      curve_result is Err(@base.QlError::Requirement("curve not provided")),
    )
    assert_true(trace.is_empty())
  })
}
