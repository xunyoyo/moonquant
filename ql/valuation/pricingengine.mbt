// Ported from QuantLib v1.44 `ql/pricingengine.hpp`.
// Ported from QuantLib v1.44 ql/instrument.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
// Copyright (C) 2007 StatPro Italia srl

///|
/// The C++ interface is named PricingEngine, but that name is already used by
/// the existing callback object in this package. D0049 approves this name.
pub(open) trait AbstractPricingEngine: @observe.Observable {
  fn reset(Self) -> Unit
  fn calculate(Self) -> Unit raise
  fn publish_self(Self) -> Unit = _
}

///|
impl AbstractPricingEngine with fn publish_self(_self) {
  ()
}

///|
pub(open) trait PricingEngineArguments {
  fn validate(Self) -> Unit raise
}

///|
pub(open) trait PricingEngineResults {
  fn reset(Self) -> Unit
}

///|
pub struct GenericEngine[A, R] {
  node : @observe.Node
  arguments : A
  results : R
}

///|
pub fn[A, R] GenericEngine::new(
  arguments : A,
  results : R,
) -> GenericEngine[A, R] {
  { node: @observe.Node::new(), arguments, results, }
}

///|
pub impl[A, R] @observe.Observable for GenericEngine[A, R] with fn node(self) {
  self.node
}

///|
pub fn[A, R] GenericEngine::get_arguments(self : GenericEngine[A, R]) -> A {
  self.arguments
}

///|
pub fn[A, R] GenericEngine::get_results(self : GenericEngine[A, R]) -> R {
  self.results
}

///|
pub fn[A, R : PricingEngineResults] GenericEngine::reset(
  self : GenericEngine[A, R],
) -> Unit {
  PricingEngineResults::reset(self.results)
}

///|
pub fn[A, R] GenericEngine::update(self : GenericEngine[A, R]) -> Unit {
  self.node.touch()
}

///|
/// D0068 maps the engine's additional values to a typed result enum.
pub(all) enum AdditionalResult {
  Real(Double)
  Text(String)
  Date(@time.Date)
  Vector(Array[Double])
}

///|
fn AdditionalResult::copy(self : AdditionalResult) -> AdditionalResult {
  match self {
    Vector(values) => Vector(values.copy())
    _ => self
  }
}

///|
/// Base results shared by instrument pricing engines. `None` represents an
/// unset value, error estimate, or valuation date.
pub struct InstrumentResults {
  mut value : Double?
  mut error_estimate : Double?
  mut valuation_date : @time.Date?
  additional_results : Map[String, AdditionalResult]
}

///|
pub fn InstrumentResults::new(
  value? : Double,
  error_estimate? : Double,
  valuation_date? : @time.Date,
  additional_results~ : Map[String, AdditionalResult] = {},
) -> InstrumentResults {
  { value, error_estimate, valuation_date, additional_results, }
}

///|
/// Replaces the three scalar results. Omitted fields are unset.
pub fn InstrumentResults::set_values(
  self : InstrumentResults,
  value? : Double,
  error_estimate? : Double,
  valuation_date? : @time.Date,
) -> Unit {
  self.value = value
  self.error_estimate = error_estimate
  self.valuation_date = valuation_date
}

///|
pub impl PricingEngineResults for InstrumentResults with fn reset(self) {
  self.set_values()
  self.additional_results.clear()
}

///|
pub(open) trait InstrumentEngineResults {
  fn instrument_results(Self) -> InstrumentResults
}

///|
pub impl InstrumentEngineResults for InstrumentResults with fn instrument_results(
  self,
) {
  self
}

///|
/// Binds the engine's typed arguments and results to the instrument (D0068).
pub struct EngineBinding {
  priv engine : &AbstractPricingEngine
  priv run : (InstrumentBase) -> Unit raise
  priv prepare : () -> (() -> Double raise) raise
}

///|
/// The typed core and tool-family traits provide the compile-time checks
/// corresponding to the C++ `dynamic_cast` and wrong-engine-type errors (K0035).
#warnings("-unused_trait_bound")
pub fn[
  A : PricingEngineArguments,
  R : PricingEngineResults + InstrumentEngineResults,
] EngineBinding::new(
  engine : &AbstractPricingEngine,
  core : GenericEngine[A, R],
  setup : (A) -> Unit raise,
  fetch : (R) -> Unit raise,
) -> EngineBinding {
  let run = fn(instrument : InstrumentBase) raise {
    engine.reset()
    let arguments = core.get_arguments()
    setup(arguments)
    PricingEngineArguments::validate(arguments)
    engine.calculate()
    let results = core.get_results()
    instrument.set_results(InstrumentEngineResults::instrument_results(results))
    fetch(results)
  }
  // The result-family bound guarantees InstrumentEngineResults at compile time,
  // corresponding to the C++ dynamic_cast in impliedvolatility.cpp (K0035).
  let prepare = fn() raise {
    let arguments = core.get_arguments()
    setup(arguments)
    PricingEngineArguments::validate(arguments)
    fn() raise {
      engine.calculate()
      let results = core.get_results()
      let value = InstrumentEngineResults::instrument_results(results).value
      match value {
        Some(value) => value
        None => @base.ql_fail("pricing engine does not supply needed results")
      }
    }
  }
  { engine, run, prepare, }
}

///|
/// Prepare arguments once and return a closure that recalculates the engine price.
pub fn EngineBinding::price_function(
  self : EngineBinding,
) -> (() -> Double raise) raise {
  (self.prepare)()
}
