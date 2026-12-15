// Ported from QuantLib v1.44 ql/experimental/credit/integralcdoengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/integralcdoengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009, 2014 Jose Aparicio

///|
/// Shared state for integral synthetic CDO engines. These members are
/// protected in the C++ engine.
pub struct IntegralCDOEngineBase {
  priv step_size : @time.Period
  priv discount_curve : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn IntegralCDOEngineBase::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  step_size? : @time.Period,
) -> Self {
  {
    step_size: match step_size {
      Some(period) => period.copy()
      None => @time.Period::new(3, @time.Months)
    },
    discount_curve,
  }
}

///|
pub fn IntegralCDOEngineBase::step_size(self : Self) -> @time.Period {
  self.step_size.copy()
}

///|
pub fn IntegralCDOEngineBase::discount_curve(
  self : Self,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve
}

///|
/// Integrates expected tranche loss over each premium accrual period.
pub struct IntegralCDOEngine {
  priv core : @valuation.GenericEngine[
    SyntheticCDOArguments,
    SyntheticCDOResults,
  ]
  priv base : IntegralCDOEngineBase
}

///|
pub fn IntegralCDOEngine::new(
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  step_size? : @time.Period,
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    SyntheticCDOArguments::new(),
    SyntheticCDOResults::new(),
  )
  { core, base: IntegralCDOEngineBase::new(discount_curve, step_size?), }
}

///|
pub fn IntegralCDOEngine::base(self : Self) -> IntegralCDOEngineBase {
  self.base
}

///|
pub impl SyntheticCDOEngine for IntegralCDOEngine with fn core(self) {
  self.core
}

///|
pub impl @observe.Observable for IntegralCDOEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralCDOEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralCDOEngine with fn calculate(
  self,
) raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.core)
  let results = @valuation.GenericEngine::get_results(self.core)
  calculate_integral_cdo(arguments, results, self.base)
}

///|
fn calculate_integral_cdo(
  arguments : SyntheticCDOArguments,
  results : SyntheticCDOResults,
  engine : IntegralCDOEngineBase,
) -> Unit raise @base.QlError {
  arguments.validate()
  @base.ql_require(
    arguments.normalized_leg.length() > 0,
    "premium leg is empty",
  )
  let basket = arguments.basket.unwrap()
  let side = arguments.side.unwrap()
  let running_rate = arguments.running_rate.unwrap()
  let upfront_rate = arguments.upfront_rate.unwrap()
  let discount_curve = engine.discount_curve().get()
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }

  results.protection_value = Some(0.0)
  results.premium_value = Some(0.0)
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
    match @core.CashFlow::as_coupon(first_cashflow) {
      Some(first_coupon) =>
        previous_loss = basket.expectedTrancheLoss(
          @core.Coupon::accrual_start_date(first_coupon),
        )
      None => ()
    }
  }
  results.expected_tranche_loss.push(previous_loss)

  let mut premium_value = 0.0
  let mut protection_value = 0.0
  for cashflow in arguments.normalized_leg {
    if @core.CashFlow::has_occurred(cashflow, ref_date=today) {
      results.expected_tranche_loss.push(0.0)
      continue
    }
    let coupon = match @core.CashFlow::as_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("unexpired synthetic CDO cash flow is not a coupon")
    }
    let accrual_start = @core.Coupon::accrual_start_date(coupon)
    let payment_date = @observe.Event::date(cashflow)
    let mut previous_date = accrual_start
    let mut date = accrual_start
    let mut expected_loss = previous_loss
    let mut keep_integrating = true
    while keep_integrating {
      let current_date = if previous_date > today {
        previous_date
      } else {
        today
      }
      let next_date = current_date.add_period(engine.step_size())
      date = if next_date > payment_date { payment_date } else { next_date }
      expected_loss = basket.expectedTrancheLoss(date)
      premium_value += (inception_notional - expected_loss) *
        running_rate *
        arguments.day_counter.unwrap().year_fraction(previous_date, date) *
        @yield.YieldTermStructure::discount(discount_curve, date)
      if expected_loss < previous_loss {
        results.error += 1
      }
      protection_value += (expected_loss - previous_loss) *
        @yield.YieldTermStructure::discount(discount_curve, date)
      previous_loss = expected_loss
      previous_date = date
      keep_integrating = date < payment_date
    }
    results.expected_tranche_loss.push(expected_loss)
  }

  let mut upfront_value = 0.0
  if !@core.CashFlow::has_occurred(first_cashflow, ref_date=today) {
    match @core.CashFlow::as_coupon(first_cashflow) {
      Some(first_coupon) =>
        upfront_value = inception_notional *
          upfront_rate *
          @yield.YieldTermStructure::discount(
            discount_curve,
            @core.Coupon::accrual_start_date(first_coupon),
          )
      None => ()
    }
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
  let null_error : Double = @base.null()
  results.instrument_results = @valuation.InstrumentResults::new(
    value=premium_value - protection_value + upfront_value,
    error_estimate=null_error,
    additional_results={
      "fairPremium": @valuation.AdditionalResult::Real(fair_premium),
      "premiumLegNPV": @valuation.AdditionalResult::Real(
        premium_value + upfront_value,
      ),
      "protectionLegNPV": @valuation.AdditionalResult::Real(protection_value),
    },
  )
}
