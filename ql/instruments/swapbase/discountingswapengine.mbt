// Ported from QuantLib v1.44 ql/pricingengines/swap/discountingswapengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swap/discountingswapengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 StatPro Italia srl
// Copyright (C) 2011 Ferdinando Ametrano

///|
/// Discounting engine for swaps, evaluated at the discount curve reference
/// date unless explicit settlement or NPV dates are supplied.
pub struct DiscountingSwapEngine {
  core : @valuation.GenericEngine[SwapArguments, SwapResults]
  discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  include_settlement_date_flows : Bool?
  settlement_date : @time.Date
  npv_date : @time.Date
}

///|
pub fn DiscountingSwapEngine::new(
  discount_curve? : @observe.Handle[&@yield.YieldTermStructure],
  include_settlement_date_flows? : Bool,
  settlement_date? : @time.Date,
  npv_date? : @time.Date,
) -> Self raise @base.QlError {
  let discount_curve = match discount_curve {
    Some(curve) => curve
    None =>
      @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
        @observe.Observable::node(curve)
      })
  }
  let core = @valuation.GenericEngine::new(
    SwapArguments::new(),
    SwapResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(discount_curve),
  )
  {
    core,
    discount_curve,
    include_settlement_date_flows,
    settlement_date: settlement_date.unwrap_or(Default::default()),
    npv_date: npv_date.unwrap_or(Default::default()),
  }
}

///|
pub fn DiscountingSwapEngine::discount_curve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve
}

///|
pub impl SwapEngine for DiscountingSwapEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for DiscountingSwapEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingSwapEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub fn DiscountingSwapEngine::calculate(
  self : Self,
) -> Unit raise @base.QlError {
  @base.ql_require(
    !self.discount_curve.empty(),
    "discounting term structure handle is empty",
  )
  let curve = self.discount_curve.get()
  let results = self.core.get_results()
  results.instrument_results.set_values(value=0.0)
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let settlement_date = if @base.is_null(self.settlement_date) {
    reference_date
  } else {
    @base.ql_require(
      self.settlement_date >= reference_date,
      "settlement date (" +
      Show::to_string(self.settlement_date) +
      ") before discount curve reference date (" +
      Show::to_string(reference_date) +
      ")",
    )
    self.settlement_date
  }
  let valuation_date = if @base.is_null(self.npv_date) {
    reference_date
  } else {
    @base.ql_require(
      self.npv_date >= reference_date,
      "npv date (" +
      Show::to_string(self.npv_date) +
      ") before discount curve reference date (" +
      Show::to_string(reference_date) +
      ")",
    )
    self.npv_date
  }
  results.instrument_results.set_values(value=0.0, valuation_date~)
  results.npv_date_discount = Some(curve.discount(valuation_date))
  let arguments = self.core.get_arguments()
  let leg_count = arguments.legs.length()
  results.leg_npv = Array::make(leg_count, @base.null())
  results.leg_bps = Array::make(leg_count, @base.null())
  results.start_discounts = Array::make(leg_count, @base.null())
  results.end_discounts = Array::make(leg_count, @base.null())
  let include_ref_date_flows = match self.include_settlement_date_flows {
    Some(include_flows) => include_flows
    None => @observe.Settings::current().include_reference_date_events()
  }
  for index in 0..<leg_count {
    let leg = arguments.legs[index]
    try {
      let (leg_npv, leg_bps) = @core.CashFlows::npvbps(
        leg,
        curve,
        include_settlement_date_flows=Some(include_ref_date_flows),
        settlement_date~,
        npv_date=valuation_date,
      )
      let payer = arguments.payer[index]
      results.leg_npv[index] = leg_npv * payer
      results.leg_bps[index] = leg_bps * payer
      if !leg.is_empty() {
        let start_date = @core.CashFlows::startDate(leg)
        if start_date >= reference_date {
          results.start_discounts[index] = curve.discount(start_date)
        }
        let end_date = @core.CashFlows::maturityDate(leg)
        if end_date >= reference_date {
          results.end_discounts[index] = curve.discount(end_date)
        }
      }
    } catch {
      error =>
        @base.ql_fail(
          Show::to_string(@base.ordinal(index + 1)) + " leg: " + error.message(),
        )
    }
    let prior_value = results.instrument_results.value.unwrap_or(0.0)
    results.instrument_results.set_values(
      value=prior_value + results.leg_npv[index],
      valuation_date~,
    )
  }
}

///|
pub impl @valuation.AbstractPricingEngine for DiscountingSwapEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
