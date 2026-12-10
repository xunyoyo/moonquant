// Ported from QuantLib v1.44 ql/pricingengines/bond/discountingbondengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/bond/discountingbondengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2009 StatPro Italia srl

///|
/// Discounts bond cash flows to the settlement date.
pub struct DiscountingBondEngine {
  priv core : @valuation.GenericEngine[BondArguments, BondResults]
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv include_settlement_date_flows : Bool?
}

///|
/// Read-only view of the engine's shared discount-curve handle.
pub struct DiscountCurve {
  priv handle : @observe.Handle[&@yield.YieldTermStructure]
}

///|
fn DiscountCurve::from_handle(
  handle : @observe.Handle[&@yield.YieldTermStructure],
) -> Self {
  { handle, }
}

///|
pub fn DiscountCurve::empty(self : Self) -> Bool {
  self.handle.empty()
}

///|
pub fn DiscountCurve::get(
  self : Self,
) -> &@yield.YieldTermStructure raise @base.QlError {
  self.handle.get()
}

///|
pub impl @observe.Observable for DiscountCurve with fn node(self) {
  @observe.Observable::node(self.handle)
}

///|
pub fn DiscountingBondEngine::new(
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  include_settlement_date_flows? : Bool,
) -> Self raise @base.QlError {
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None =>
      @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
        @observe.Observable::node(curve)
      })
  }
  let core = @valuation.GenericEngine::new(
    BondArguments::new(),
    BondResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(discount_curve),
  )
  { core, discount_curve, include_settlement_date_flows, }
}

///|
pub fn DiscountingBondEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.discount_curve.empty(),
    "discounting term structure handle is empty",
  )
  let curve = self.discount_curve.get()
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let include_reference_date_flows = self.include_settlement_date_flows.unwrap_or(
    @observe.Settings::current().include_reference_date_events(),
  )
  let npv = @core.CashFlows::npv(
    arguments.cashflows,
    curve,
    include_settlement_date_flows=Some(include_reference_date_flows),
    settlement_date=reference_date,
    npv_date=reference_date,
  )
  results.instrument_results.set_values(
    value=npv,
    valuation_date=reference_date,
  )
  let settlement_value = if !include_reference_date_flows &&
    reference_date == arguments.settlement_date {
    npv
  } else {
    @core.CashFlows::npv(
      arguments.cashflows,
      curve,
      include_settlement_date_flows=Some(false),
      settlement_date=arguments.settlement_date,
      npv_date=arguments.settlement_date,
    )
  }
  results.settlement_value = Some(settlement_value)
}

///|
pub fn DiscountingBondEngine::discountCurve(self : Self) -> DiscountCurve {
  DiscountCurve::from_handle(self.discount_curve)
}

///|
pub impl BondEngine for DiscountingBondEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for DiscountingBondEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingBondEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingBondEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
