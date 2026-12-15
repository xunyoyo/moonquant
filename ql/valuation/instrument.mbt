// Ported from QuantLib v1.44 ql/instrument.hpp.
// Ported from QuantLib v1.44 ql/instrument.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Holds the protected result, engine and lazy state of a C++ instrument (K0016).
pub struct InstrumentBase {
  priv lazy_state : @observe.LazyObjectBase
  priv mut binding : EngineBinding?
  priv mut results : InstrumentResults
}

///|
pub fn InstrumentBase::new() -> InstrumentBase raise @base.QlError {
  let lazy_state = @observe.LazyObjectBase::new()
  lazy_state.node().register_with(@observe.Settings::node())
  { lazy_state, binding: None, results: InstrumentResults::new(), }
}

///|
pub fn InstrumentBase::node(self : InstrumentBase) -> @observe.Node {
  self.lazy_state.node()
}

///|
/// 对应 C++ 派生类对 protected NPV_ 的直接赋值（如 pathmultiassetoption.cpp:38-40）。
pub fn InstrumentBase::set_npv(self : InstrumentBase, value : Double) -> Unit {
  self.results.value = Some(value)
}

///|
/// Stores the C++ protected pricing results for direct calculations and expiry
/// overrides. The instrument takes a snapshot of the map and vector values.
pub fn InstrumentBase::set_results(
  self : InstrumentBase,
  results : InstrumentResults,
) -> Unit {
  self.results = {
    value: results.value,
    error_estimate: results.error_estimate,
    valuation_date: results.valuation_date,
    additional_results: results.additional_results.map(fn(_, value) {
      value.copy()
    }),
  }
}

///|
/// Runs the default C++ protected `performCalculations` implementation.
pub fn InstrumentBase::perform_calculations(
  self : InstrumentBase,
) -> Unit raise {
  match self.binding {
    Some(binding) => (binding.run)(self)
    None => @base.ql_require(false, "null pricing engine")
  }
}

///|
/// Resets the current engine and prepares its arguments for calibration (D0409).
pub fn InstrumentBase::setup_engine_arguments(
  self : InstrumentBase,
) -> Unit raise {
  guard self.binding is Some(binding) else {
    @base.ql_fail("null pricing engine")
  }
  AbstractPricingEngine::reset(binding.engine)
  ignore((binding.prepare)())
}

///|
fn InstrumentBase::replace_engine(
  self : InstrumentBase,
  binding : EngineBinding?,
) -> Unit raise @base.QlError {
  let node = self.node()
  let previous_node = self.binding.map(fn(previous) {
    @observe.Observable::node(previous.engine)
  })
  if previous_node is Some(previous) &&
    !physical_equal(previous, @observe.Settings::node()) {
    ignore(node.unregister_with(previous))
  }
  if binding is Some(next) {
    errdefer (if previous_node is Some(previous) {
      node.register_with(previous)
    })
    node.register_with(@observe.Observable::node(next.engine))
  }
  self.binding = binding
}

///|
/// Complete instrument behavior. Implementations share the base state and
/// supply the instrument's expiry condition.
pub(open) trait Instrument: @observe.Observable {
  fn base(Self) -> InstrumentBase
  fn is_expired(Self) -> Bool raise
  fn publish_self(Self) -> Unit = _
  fn calculate(Self) -> Unit raise = _
  fn setup_expired(Self) -> Unit raise = _
  fn perform_calculations(Self) -> Unit raise = _
  fn set_pricing_engine(Self, EngineBinding?) -> Unit raise @base.QlError = _
  fn pricing_engine(Self) -> &AbstractPricingEngine? = _
  fn npv(Self) -> Double raise = _
  fn error_estimate(Self) -> Double raise = _
  fn valuation_date(Self) -> @time.Date raise = _
  fn result(Self, String) -> AdditionalResult raise = _
  fn additional_results(Self) -> @sorted_map.SortedMap[String, AdditionalResult] raise = _
  fn recalculate(Self) -> Unit raise = _
  fn freeze(Self) -> Unit = _
  fn unfreeze(Self) -> Unit = _
  fn is_calculated(Self) -> Bool = _
  fn set_calculated(Self, Bool) -> Unit = _
  fn forward_first_notification_only(Self) -> Unit = _
  fn always_forward_notifications(Self) -> Unit = _
  fn update(Self) -> Unit = _
  // QuantLib Observer::deepUpdate is virtual and defaults to update().
  fn deep_update(Self) -> Unit = _
}

///|
impl Instrument with fn publish_self(_self) {
  ()
}

///|
impl Instrument with fn calculate(self) {
  let lazy_state = self.base().lazy_state
  if !lazy_state.is_calculated() {
    if self.is_expired() {
      self.setup_expired()
      lazy_state.set_calculated(true)
    } else {
      lazy_state.calculate(fn() raise { self.perform_calculations() })
    }
  }
}

///|
impl Instrument with fn setup_expired(self) {
  self.base().results = InstrumentResults::new(value=0.0, error_estimate=0.0)
}

///|
impl Instrument with fn perform_calculations(self) {
  self.base().perform_calculations()
}

///|
impl Instrument with fn set_pricing_engine(self, binding) {
  self.base().replace_engine(binding)
  self.update()
}

///|
impl Instrument with fn pricing_engine(self) {
  self.base().binding.map(fn(binding) { binding.engine })
}

///|
impl Instrument with fn npv(self) {
  self.calculate()
  let value = self.base().results.value
  @base.ql_require(value is Some(_), "NPV not provided")
  value.unwrap()
}

///|
impl Instrument with fn error_estimate(self) {
  self.calculate()
  let estimate = self.base().results.error_estimate
  @base.ql_require(estimate is Some(_), "error estimate not provided")
  estimate.unwrap()
}

///|
impl Instrument with fn valuation_date(self) {
  self.calculate()
  let date = self.base().results.valuation_date.unwrap_or(@base.null())
  @base.ql_require(!@base.is_null(date), "valuation date not provided")
  date
}

///|
impl Instrument with fn result(self, tag) {
  self.calculate()
  let value = self.base().results.additional_results.get(tag)
  @base.ql_require(value is Some(_), "\{tag} not provided")
  value.unwrap().copy()
}

///|
// K0033 maps the const reference to an independent snapshot in std::map order.
impl Instrument with fn additional_results(self) {
  self.calculate()
  let snapshot = @sorted_map.SortedMap([])
  for key, value in self.base().results.additional_results {
    snapshot.set(key, value.copy())
  }
  snapshot
}

///|
impl Instrument with fn recalculate(self) {
  self.base().lazy_state.recalculate(fn() raise { self.calculate() })
}

///|
impl Instrument with fn freeze(self) {
  self.base().lazy_state.freeze()
}

///|
impl Instrument with fn unfreeze(self) {
  self.base().lazy_state.unfreeze()
}

///|
impl Instrument with fn is_calculated(self) {
  self.base().lazy_state.is_calculated()
}

///|
impl Instrument with fn set_calculated(self, calculated) {
  self.base().lazy_state.set_calculated(calculated)
}

///|
impl Instrument with fn forward_first_notification_only(self) {
  self.base().lazy_state.forward_first_notification_only()
}

///|
impl Instrument with fn always_forward_notifications(self) {
  self.base().lazy_state.always_forward_notifications()
}

///|
impl Instrument with fn update(self) {
  self.base().lazy_state.update()
}

///|
impl Instrument with fn deep_update(self) {
  self.update()
}
