// Ported from QuantLib v1.44 ql/instruments/simplifynotificationgraph.hpp.
// Ported from QuantLib v1.44 ql/instruments/simplifynotificationgraph.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Peter Caspers

///|
/// Replaces an instrument's direct cash-flow registrations with registrations
/// to each cash flow's observables. Coupon pricers must already be set and stay
/// unchanged, cash flows must only forward notifications, and the leg must not
/// change after this call.
///
/// Set `unregister_coupons` only when cash flows are not queried directly and
/// the instrument is deep-updated before reading results.
pub fn simplifyNotificationGraph(
  instrument : &@valuation.Instrument,
  leg : @core.Leg,
  unregister_coupons? : Bool,
) -> Unit raise @base.QlError {
  let unregister_coupons = unregister_coupons.unwrap_or(false)
  let instrument_node = @observe.Observable::node(instrument)
  for cashflow in leg {
    let cashflow_node = @observe.Observable::node(cashflow)
    ignore(instrument_node.unregister_with(cashflow_node))
    instrument_node.register_with_observables(cashflow_node)
    if unregister_coupons {
      cashflow_node.unregister_with_all()
    }
  }
}

///|
pub fn simplifyNotificationGraphForSwap(
  swap : &@swap.Swap,
  unregister_coupons? : Bool,
) -> Unit raise @base.QlError {
  for leg in swap.legs() {
    simplifyNotificationGraph(swap, leg, unregister_coupons?)
  }
}

///|
pub fn simplifyNotificationGraphForBond(
  bond : &@bonds.Bond,
  unregister_coupons? : Bool,
) -> Unit raise @base.QlError {
  simplifyNotificationGraph(bond, bond.cashflows(), unregister_coupons?)
}
