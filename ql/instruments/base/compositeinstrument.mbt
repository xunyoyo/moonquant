// Ported from QuantLib v1.44 ql/instruments/compositeinstrument.hpp.
// Ported from QuantLib v1.44 ql/instruments/compositeinstrument.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
/// Aggregate of instruments whose NPV is the weighted sum of its components.
pub struct CompositeInstrument {
  instrument_base : @valuation.InstrumentBase
  components : Array[(&@valuation.Instrument, Double)]
}

///|
pub fn CompositeInstrument::new() -> CompositeInstrument raise @base.QlError {
  { instrument_base: @valuation.InstrumentBase::new(), components: [], }
}

///|
pub impl @observe.Observable for CompositeInstrument with fn node(self) {
  self.instrument_base.node()
}

///|
pub impl @valuation.Instrument for CompositeInstrument with fn base(self) {
  self.instrument_base
}

///|
pub impl @valuation.Instrument for CompositeInstrument with fn is_expired(self) raise {
  for (component, _) in self.components {
    if !@valuation.Instrument::is_expired(component) {
      return false
    }
  }
  true
}

///|
pub impl @valuation.Instrument for CompositeInstrument with fn perform_calculations(
  self,
) raise {
  let mut value = 0.0
  for (component, multiplier) in self.components {
    value = value + multiplier * @valuation.Instrument::npv(component)
  }
  self.instrument_base.set_results(@valuation.InstrumentResults::new(value~))
}

///|
/// Add an instrument and register it as an observable component.
pub fn CompositeInstrument::add(
  self : CompositeInstrument,
  instrument : &@valuation.Instrument,
  multiplier~ : Double = 1.0,
) -> Unit raise @base.QlError {
  let node = @observe.Observable::node(self)
  let instrument_node = @observe.Observable::node(instrument)
  node.register_with(instrument_node)
  self.components.push((instrument, multiplier))
  @valuation.Instrument::update(self)
  @valuation.Instrument::always_forward_notifications(instrument)
}

///|
/// Short an instrument from the composite.
pub fn CompositeInstrument::subtract(
  self : CompositeInstrument,
  instrument : &@valuation.Instrument,
  multiplier~ : Double = 1.0,
) -> Unit raise @base.QlError {
  self.add(instrument, multiplier=-multiplier)
}

///|
/// Propagate a deep update to every component before invalidating this object.
pub impl @valuation.Instrument for CompositeInstrument with fn deep_update(self) {
  for (component, _) in self.components {
    @valuation.Instrument::deep_update(component)
  }
  @valuation.Instrument::update(self)
}
