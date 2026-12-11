// Ported from QuantLib v1.44 ql/pricingengines/credit/integralcdsengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/credit/integralcdsengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008, 2009 StatPro Italia srl
// Copyright (C) 2009 Jose Aparicio

///|
/// Integral pricing engine for credit default swaps.
pub struct IntegralCdsEngine {
  priv core_ : @valuation.GenericEngine[
    @credit_inst.CreditDefaultSwapArguments,
    @credit_inst.CreditDefaultSwapResults,
  ]
  priv integration_step_ : @time.Period
  priv probability_ : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ]
  priv recovery_rate_ : Double
  priv discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv include_settlement_date_flows_ : Bool?
}

///|
pub fn IntegralCdsEngine::new(
  integration_step : @time.Period,
  probability : @observe.Handle[&@credit_term.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  include_settlement_date_flows? : Bool,
) -> Self raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @credit_inst.CreditDefaultSwapArguments::new(),
    @credit_inst.CreditDefaultSwapResults::new(),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(probability),
  )
  @observe.Observable::node(core).register_with(
    @observe.Observable::node(discount_curve),
  )
  {
    core_: core,
    integration_step_: integration_step.copy(),
    probability_: probability,
    recovery_rate_: recovery_rate,
    discount_curve_: discount_curve,
    include_settlement_date_flows_: include_settlement_date_flows,
  }
}

///|
pub impl @credit_inst.CreditDefaultSwapEngine for IntegralCdsEngine with fn core(
  self,
) {
  self.core_
}

///|
pub impl @observe.Observable for IntegralCdsEngine with fn node(self) {
  @observe.Observable::node(self.core_)
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralCdsEngine with fn reset(
  self,
) {
  self.core_.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for IntegralCdsEngine with fn calculate(
  self,
) raise {
  @base.ql_require(
    self.integration_step_ != @time.Period::new(0, @time.Days),
    "null period set",
  )
  @base.ql_require(
    !self.discount_curve_.empty(),
    "no discount term structure set",
  )
  @base.ql_require(
    !self.probability_.empty(),
    "no probability term structure set",
  )

  let arguments = self.core_.get_arguments()
  let results = self.core_.get_results()
  let discount_curve = self.discount_curve_.get()
  let probability = self.probability_.get()
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let settlement_date = @curvebase.TermStructure::reference_date(discount_curve)
  let upfront_payment = match arguments.upfront_payment {
    Some(payment) => payment
    None => @base.ql_fail("upfront payment not set")
  }
  let notional = match arguments.notional {
    Some(value) => value
    None => @base.ql_fail("null notional set")
  }
  let spread = match arguments.spread {
    Some(value) => value
    None => @base.ql_fail("spread not set")
  }
  let claim = match arguments.claim {
    Some(value) => value
    None => @base.ql_fail("claim not set")
  }

  let mut upfront_pv_discount = 0.0
  results.upfront_npv = Some(0.0)
  if !@core.CashFlow::has_occurred(
      upfront_payment,
      ref_date=settlement_date,
      include_ref_date=self.include_settlement_date_flows_,
    ) {
    upfront_pv_discount = @yield.YieldTermStructure::discount(
      discount_curve,
      @observe.Event::date(upfront_payment),
    )
    results.upfront_npv = Some(
      upfront_pv_discount * @core.CashFlow::amount(upfront_payment),
    )
  }

  results.accrual_rebate_npv = Some(0.0)
  match arguments.accrual_rebate {
    Some(rebate) =>
      if !@core.CashFlow::has_occurred(
          rebate,
          ref_date=settlement_date,
          include_ref_date=self.include_settlement_date_flows_,
        ) {
        results.accrual_rebate_npv = Some(
          @yield.YieldTermStructure::discount(
            discount_curve,
            @observe.Event::date(rebate),
          ) *
          @core.CashFlow::amount(rebate),
        )
      }
    None => ()
  }

  let mut coupon_leg_npv = 0.0
  let mut default_leg_npv = 0.0
  for index in 0..<arguments.leg.length() {
    let cashflow = arguments.leg[index]
    if @core.CashFlow::has_occurred(
        cashflow,
        ref_date=settlement_date,
        include_ref_date=self.include_settlement_date_flows_,
      ) {
      continue
    }
    let coupon = match @core.CashFlow::as_coupon(cashflow) {
      Some(value) => value
      None => @base.ql_fail("CDS leg cash flow is not a coupon")
    }
    let payment_date = @core.Coupon::date(coupon)
    let start_date = if index == 0 {
      arguments.protection_start
    } else {
      @core.Coupon::accrual_start_date(coupon)
    }
    let end_date = @core.Coupon::accrual_end_date(coupon)
    let effective_start_date = if start_date <= today && today <= end_date {
      today
    } else {
      start_date
    }
    let coupon_amount = @core.CashFlow::amount(cashflow)
    let survival = @credit_term.DefaultProbabilityTermStructure::survival_probability(
      probability, payment_date,
    )
    let payment_discount = @yield.YieldTermStructure::discount(
      discount_curve, payment_date,
    )
    coupon_leg_npv = coupon_leg_npv +
      survival * coupon_amount * payment_discount

    let mut d0 = effective_start_date
    let mut d1_candidate = d0.add_period(self.integration_step_)
    let mut d1 = if d1_candidate < end_date { d1_candidate } else { end_date }
    let mut p0 = @credit_term.DefaultProbabilityTermStructure::default_probability(
      probability, d0,
    )
    while true {
      let discount = if arguments.pays_at_default_time {
        @yield.YieldTermStructure::discount(discount_curve, d1)
      } else {
        payment_discount
      }
      let p1 = @credit_term.DefaultProbabilityTermStructure::default_probability(
        probability, d1,
      )
      let delta_probability = p1 - p0
      if arguments.settles_accrual {
        if arguments.pays_at_default_time {
          coupon_leg_npv = coupon_leg_npv +
            @core.Coupon::accrued_amount(coupon, d1) *
            discount *
            delta_probability
        } else {
          coupon_leg_npv = coupon_leg_npv +
            coupon_amount * discount * delta_probability
        }
      }
      let claim_amount = @credit_inst.Claim::amount(
        claim,
        d1,
        notional,
        self.recovery_rate_,
      )
      default_leg_npv = default_leg_npv +
        claim_amount * discount * delta_probability
      p0 = p1
      d0 = d1
      d1_candidate = d0.add_period(self.integration_step_)
      d1 = if d1_candidate < end_date { d1_candidate } else { end_date }
      if d0 >= end_date {
        break
      }
    }
  }

  let upfront_sign = match arguments.side {
    Some(@base.Seller) => {
      default_leg_npv = -default_leg_npv
      results.accrual_rebate_npv = Some(-results.accrual_rebate_npv.unwrap())
      1.0
    }
    Some(@base.Buyer) => {
      coupon_leg_npv = -coupon_leg_npv
      results.upfront_npv = Some(-results.upfront_npv.unwrap())
      -1.0
    }
    None => @base.ql_fail("unknown protection side")
  }
  results.coupon_leg_npv = Some(coupon_leg_npv)
  results.default_leg_npv = Some(default_leg_npv)
  let accrual_rebate_npv = results.accrual_rebate_npv.unwrap()
  let upfront_npv = results.upfront_npv.unwrap()
  results.instrument_results.set_values(
    value=default_leg_npv + coupon_leg_npv + upfront_npv + accrual_rebate_npv,
  )
  if coupon_leg_npv != 0.0 {
    results.fair_spread = Some(
      -default_leg_npv * spread / (coupon_leg_npv + accrual_rebate_npv),
    )
  } else {
    results.fair_spread = None
  }
  if upfront_pv_discount > 0.0 {
    results.fair_upfront = Some(
      -upfront_sign *
      (default_leg_npv + coupon_leg_npv + accrual_rebate_npv) /
      (upfront_pv_discount * notional),
    )
  } else {
    results.fair_upfront = None
  }
  if spread != 0.0 {
    results.coupon_leg_bps = Some(coupon_leg_npv * 1.0e-4 / spread)
  } else {
    results.coupon_leg_bps = None
  }
  match arguments.upfront {
    Some(upfront) if upfront != 0.0 =>
      results.upfront_bps = Some(upfront_npv * 1.0e-4 / upfront)
    _ => results.upfront_bps = None
  }
}
