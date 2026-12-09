// Ported from QuantLib v1.44 ql/pricingengines/forward/discountingfxforwardengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/forward/discountingfxforwardengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Chirag Desai

///|
/// Discounting engine for FX forwards using the two currency discount curves.
pub struct DiscountingFxForwardEngine {
  core : @valuation.GenericEngine[
    @forwards.FxForwardArguments,
    @forwards.FxForwardResults,
  ]
  source_currency_discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  target_currency_discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  spot_fx : @observe.Handle[&@quotes.Quote]
}

///|
pub fn DiscountingFxForwardEngine::new(
  source_currency_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  target_currency_discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  spot_fx : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @forwards.FxForwardArguments::new(),
    @forwards.FxForwardResults::new(),
  )
  @observe.Node::register_with(
    @observe.Observable::node(core),
    @observe.Observable::node(source_currency_discount_curve),
  )
  @observe.Node::register_with(
    @observe.Observable::node(core),
    @observe.Observable::node(target_currency_discount_curve),
  )
  @observe.Node::register_with(
    @observe.Observable::node(core),
    @observe.Observable::node(spot_fx),
  )
  {
    core,
    source_currency_discount_curve,
    target_currency_discount_curve,
    spot_fx,
  }
}

///|
pub fn DiscountingFxForwardEngine::calculate(self : Self) -> Unit raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.core)
  let results = @valuation.GenericEngine::get_results(self.core)
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  @base.ql_require(
    !self.source_currency_discount_curve.empty(),
    "source currency discount curve handle is empty",
  )
  @base.ql_require(
    !self.target_currency_discount_curve.empty(),
    "target currency discount curve handle is empty",
  )
  @base.ql_require(!self.spot_fx.empty(), "spot FX quote handle is empty")
  let source_curve = self.source_currency_discount_curve.get()
  let target_curve = self.target_currency_discount_curve.get()
  let settlement = arguments.settlement_date
  let maturity = arguments.maturity_date
  let source_ref_date = @curvebase.TermStructure::reference_date(source_curve)
  let target_ref_date = @curvebase.TermStructure::reference_date(target_curve)
  @base.ql_require(
    source_ref_date <= settlement,
    "source currency discount curve reference date must be on or before settlement date",
  )
  @base.ql_require(
    target_ref_date <= settlement,
    "target currency discount curve reference date must be on or before settlement date",
  )
  let spot = self.spot_fx.get().value()
  @base.ql_require(spot > 0.0, "spot FX rate must be positive")
  let source_discount = source_curve.discount(maturity) /
    source_curve.discount(settlement)
  let target_discount = target_curve.discount(maturity) /
    target_curve.discount(settlement)
  let source_settlement_discount = source_curve.discount(settlement)
  let target_settlement_discount = target_curve.discount(settlement)
  // D0243 uses public setters to write the FX forward results across packages.
  results.set_fair_forward_rate(spot * source_discount / target_discount)
  let source_pv = arguments.source_nominal.unwrap() * source_discount
  let target_pv = arguments.target_nominal.unwrap() * target_discount
  let target_pv_source = target_pv / spot
  let settlement_npv = if arguments.pay_source_currency {
    -source_pv + target_pv_source
  } else {
    source_pv - target_pv_source
  }
  let source_npv = settlement_npv * source_settlement_discount
  let target_npv = settlement_npv * spot * target_settlement_discount
  results.instrument_results.set_values(value=source_npv)
  results.set_npv_source_currency(source_npv)
  results.set_npv_target_currency(target_npv)
  let additional = results.instrument_results.additional_results
  additional.set("spotFx", @valuation.AdditionalResult::Real(spot))
  additional.set(
    "sourceCurrencyDiscountFactor",
    @valuation.AdditionalResult::Real(source_discount),
  )
  additional.set(
    "targetCurrencyDiscountFactor",
    @valuation.AdditionalResult::Real(target_discount),
  )
  additional.set(
    "sourceCurrencySettlementDiscountFactor",
    @valuation.AdditionalResult::Real(source_settlement_discount),
  )
  additional.set(
    "targetCurrencySettlementDiscountFactor",
    @valuation.AdditionalResult::Real(target_settlement_discount),
  )
  additional.set(
    "sourceCurrencyPV",
    @valuation.AdditionalResult::Real(source_pv),
  )
  additional.set(
    "targetCurrencyPV",
    @valuation.AdditionalResult::Real(target_pv),
  )
}

///|
pub fn DiscountingFxForwardEngine::sourceCurrencyDiscountCurve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.source_currency_discount_curve
}

///|
pub fn DiscountingFxForwardEngine::targetCurrencyDiscountCurve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.target_currency_discount_curve
}

///|
pub fn DiscountingFxForwardEngine::spotFx(
  self : Self,
) -> @observe.Handle[&@quotes.Quote] {
  self.spot_fx
}

///|
pub impl @observe.Observable for DiscountingFxForwardEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingFxForwardEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingFxForwardEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @forwards.FxForwardEngine for DiscountingFxForwardEngine with fn core(
  self,
) {
  self.core
}
