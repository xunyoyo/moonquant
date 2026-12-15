// Ported from QuantLib v1.44 ql/experimental/credit/integralntdengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/integralntdengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Shared state for integral nth-to-default engines. These members are
/// protected in the C++ engine.
pub struct IntegralNtdEngineBase {
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
  priv integration_step_size : @time.Period
}

///|
pub fn IntegralNtdEngineBase::new(
  integration_step_size : @time.Period,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self {
  { discount_curve, integration_step_size: integration_step_size.copy(), }
}

///|
pub fn IntegralNtdEngineBase::discount_curve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve
}

///|
pub fn IntegralNtdEngineBase::integration_step_size(
  self : Self,
) -> @time.Period {
  self.integration_step_size.copy()
}

///|
/// Integrates the probability of triggering an nth-to-default contract.
pub struct IntegralNtdEngine {
  priv core : @valuation.GenericEngine[
    NthToDefaultArguments,
    NthToDefaultResults,
  ]
  priv base : IntegralNtdEngineBase
}

///|
pub fn IntegralNtdEngine::new(
  integration_step : @time.Period,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    NthToDefaultArguments::new(),
    NthToDefaultResults::new(),
  )
  { core, base: IntegralNtdEngineBase::new(integration_step, discount_curve), }
}

///|
pub fn IntegralNtdEngine::base(self : Self) -> IntegralNtdEngineBase {
  self.base
}

///|
pub impl NthToDefaultEngine for IntegralNtdEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for IntegralNtdEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralNtdEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralNtdEngine with fn calculate(
  self,
) raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.core)
  let results = @valuation.GenericEngine::get_results(self.core)
  calculate_integral_ntd(arguments, results, self.base)
}

///|
fn calculate_integral_ntd(
  arguments : NthToDefaultArguments,
  results : NthToDefaultResults,
  engine : IntegralNtdEngineBase,
) -> Unit raise @base.QlError {
  arguments.validate()
  @base.ql_require(arguments.premium_leg.length() > 0, "premium leg is empty")
  let basket = arguments.basket.unwrap()
  let ntd_order = arguments.ntd_order.unwrap()
  let notional = arguments.notional.unwrap()
  let side = arguments.side.unwrap()
  let upfront_rate = arguments.upfront_rate.unwrap()
  let premium_rate = arguments.premium_rate.unwrap()
  let discount_curve = engine.discount_curve().get()
  let reference_date = @curvebase.TermStructure::reference_date(discount_curve)
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  results.error_estimate = Some(@base.null())
  results.premium_value = Some(0.0)
  results.upfront_premium_value = Some(0.0)
  let mut accrual_value = 0.0
  let mut claim_value = 0.0

  // QuantLib v1.44 hardcodes the homogeneous basket path in this engine.
  let one_day = @time.Period::new(1, @time.Days)
  for cashflow in arguments.premium_leg {
    let payment_date = @observe.Event::date(cashflow)
    if payment_date > reference_date {
      let probability_non_triggered = 1.0 -
        basket.probAtLeastNEvents(ntd_order, payment_date)
      let cashflow_amount = @core.CashFlow::amount(cashflow)
      let discount = @yield.YieldTermStructure::discount(
        discount_curve, payment_date,
      )
      let premium_value = results.premium_value.unwrap() +
        cashflow_amount * discount * probability_non_triggered
      results.premium_value = Some(premium_value)

      // The C++ cast may return null. A fixed-rate coupon is first needed
      // here, after the payment probability and premium have been evaluated.
      guard @core.as_fixed_rate_coupon(cashflow) is Some(coupon) else {
        @base.ql_fail(
          "nth-to-default premium cash flow on \{payment_date} is not a fixed-rate coupon",
        )
      }
      let accrual_start = @core.Coupon::accrual_start_date(coupon)
      let mut date = if accrual_start >= reference_date {
        accrual_start
      } else {
        reference_date
      }
      let mut default_probability_0 = basket.probAtLeastNEvents(ntd_order, date)
      let mut step_size = engine.integration_step_size()
      let mut keep_integrating = true
      while keep_integrating {
        let discount = @yield.YieldTermStructure::discount(discount_curve, date)
        let default_probability_1 = basket.probAtLeastNEvents(ntd_order, date)
        let default_probability_change = default_probability_1 -
          default_probability_0
        let claim = basket.claim()
        let recovery = basket.recoveryRate(date, 0)
        claim_value -= default_probability_change *
          @instruments_credit.Claim::amount(claim, date, notional, recovery) *
          discount
        if arguments.settle_premium_accrual {
          accrual_value += @core.FixedRateCoupon::accrued_amount(coupon, date) *
            discount *
            default_probability_change
        }
        default_probability_0 = default_probability_1

        let step_date = date.add_period(step_size)
        if step_size != one_day &&
          step_date > @core.Coupon::accrual_end_date(coupon) {
          step_size = one_day
          date = date.add_period(step_size)
        } else {
          date = step_date
        }
        keep_integrating = date <= @core.Coupon::accrual_end_date(coupon)
      }
    }
  }

  let first_cashflow = arguments.premium_leg[0]
  let mut upfront_value = 0.0
  if !@core.CashFlow::has_occurred(first_cashflow, ref_date=today) {
    let undiscounted_upfront = basket.remainingNotional() * upfront_rate
    guard @core.as_fixed_rate_coupon(first_cashflow) is Some(first_coupon) else {
      @base.ql_fail("nth-to-default upfront requires a first fixed-rate coupon")
    }
    upfront_value = undiscounted_upfront *
      @yield.YieldTermStructure::discount(
        discount_curve,
        @core.Coupon::accrual_start_date(first_coupon),
      )
  }
  let mut premium_value = results.premium_value.unwrap()
  if side is @base.Buyer {
    premium_value = -premium_value
    accrual_value = -accrual_value
    claim_value = -claim_value
    upfront_value = -upfront_value
  }
  results.premium_value = Some(premium_value)
  results.upfront_premium_value = Some(upfront_value)
  results.protection_value = Some(claim_value)
  let fair_premium = -premium_rate *
    claim_value /
    (premium_value + accrual_value)
  results.fair_premium = Some(fair_premium)
  let null_error : Double = @base.null()
  results.instrument_results = @valuation.InstrumentResults::new(
    value=premium_value + accrual_value + claim_value + upfront_value,
    error_estimate=null_error,
    additional_results={
      "fairPremium": @valuation.AdditionalResult::Real(fair_premium),
      "premiumLegNPV": @valuation.AdditionalResult::Real(
        premium_value + upfront_value,
      ),
      "protectionLegNPV": @valuation.AdditionalResult::Real(claim_value),
    },
  )
}
