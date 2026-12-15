// Ported from QuantLib v1.44 ql/experimental/credit/midpointcdoengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/midpointcdoengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009, 2014 Jose Aparicio

///|
/// Pricing engine for synthetic CDOs using midpoint default times.
pub struct MidPointCDOEngine {
  core : @valuation.GenericEngine[SyntheticCDOArguments, SyntheticCDOResults]
  discount_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn MidPointCDOEngine::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    SyntheticCDOArguments::new(),
    SyntheticCDOResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(discount_curve),
  )
  { core, discount_curve, }
}

///|
pub impl SyntheticCDOEngine for MidPointCDOEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for MidPointCDOEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MidPointCDOEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for MidPointCDOEngine with fn calculate(
  self,
) raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.core)
  let results = @valuation.GenericEngine::get_results(self.core)
  calculate_midpoint_cdo(arguments, results, self.discount_curve)
}

///|
fn calculate_midpoint_cdo(
  arguments : SyntheticCDOArguments,
  results : SyntheticCDOResults,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit raise @base.QlError {
  arguments.validate()
  @base.ql_require(
    arguments.normalized_leg.length() > 0,
    "premium leg is empty",
  )
  let basket = arguments.basket.unwrap()
  let side = arguments.side.unwrap()
  let upfront_rate = arguments.upfront_rate.unwrap()
  let running_rate = arguments.running_rate.unwrap()
  let discount = discount_curve.get()
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  results.premium_value = Some(0.0)
  results.protection_value = Some(0.0)
  results.upfront_premium_value = Some(0.0)
  results.error = 0
  results.expected_tranche_loss = []
  let x_min = basket.attachmentAmount()
  let x_max = basket.detachmentAmount()
  results.x_min = Some(x_min)
  results.x_max = Some(x_max)
  results.remaining_notional = Some(x_max - x_min)
  let inception_notional = basket.trancheNotional()
  let first_cashflow = arguments.normalized_leg[0]
  let mut previous_loss = 0.0
  if !@core.CashFlow::has_occurred(first_cashflow, ref_date=today) {
    let first_coupon = @core.CashFlow::as_coupon(first_cashflow).unwrap()
    previous_loss = basket.expectedTrancheLoss(
      @core.Coupon::accrual_start_date(first_coupon),
    )
  }
  results.expected_tranche_loss.push(previous_loss)
  let mut premium_value = 0.0
  let mut protection_value = 0.0
  for cashflow in arguments.normalized_leg {
    if @core.CashFlow::has_occurred(cashflow, ref_date=today) {
      results.expected_tranche_loss.push(0.0)
      continue
    }
    let coupon = @core.CashFlow::as_coupon(cashflow).unwrap()
    let payment_date = @observe.Event::date(cashflow)
    let accrual_start = @core.Coupon::accrual_start_date(coupon)
    let start_date = if accrual_start >
      @curvebase.TermStructure::reference_date(discount) {
      accrual_start
    } else {
      @curvebase.TermStructure::reference_date(discount)
    }
    let end_date = @core.Coupon::accrual_end_date(coupon)
    let midpoint = start_date.add_days(end_date.days_since(start_date) / 2)
    let expected_loss = basket.expectedTrancheLoss(end_date)
    results.expected_tranche_loss.push(expected_loss)
    premium_value += (inception_notional - expected_loss) /
      inception_notional *
      @core.CashFlow::amount(cashflow) *
      @yield.YieldTermStructure::discount(discount, payment_date)
    protection_value += @yield.YieldTermStructure::discount(discount, midpoint) *
      (expected_loss - previous_loss)
    previous_loss = expected_loss
  }
  let mut upfront_value = 0.0
  if !@core.CashFlow::has_occurred(first_cashflow, ref_date=today) {
    let first_coupon = @core.CashFlow::as_coupon(first_cashflow).unwrap()
    let accrual_start = @core.Coupon::accrual_start_date(first_coupon)
    upfront_value = inception_notional *
      upfront_rate *
      @yield.YieldTermStructure::discount(discount, accrual_start)
  }
  if side is @base.Buyer {
    premium_value = -premium_value
    protection_value = -protection_value
    upfront_value = -upfront_value
  }
  results.premium_value = Some(premium_value)
  results.protection_value = Some(protection_value)
  results.upfront_premium_value = Some(upfront_value)
  let fair_premium = if premium_value != 0.0 {
    -(protection_value + upfront_value) * running_rate / premium_value
  } else {
    0.0
  }
  results.instrument_results = @valuation.InstrumentResults::new(
    value=premium_value - protection_value + upfront_value,
    additional_results={
      "fairPremium": @valuation.AdditionalResult::Real(fair_premium),
      "premiumLegNPV": @valuation.AdditionalResult::Real(
        premium_value + upfront_value,
      ),
      "protectionLegNPV": @valuation.AdditionalResult::Real(protection_value),
    },
  )
}
