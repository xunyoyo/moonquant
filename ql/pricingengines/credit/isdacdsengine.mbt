// Ported from QuantLib v1.44 ql/pricingengines/credit/isdacdsengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/credit/isdacdsengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio
// Copyright (C) 2014 Peter Caspers

///|
pub(all) enum NumericalFix {
  None
  Taylor
}

///|
pub(all) enum AccrualBias {
  HalfDayBias
  NoBias
}

///|
pub(all) enum ForwardsInCouponPeriod {
  Flat
  Piecewise
}

///|
pub struct IsdaCdsEngine {
  priv core_ : @valuation.GenericEngine[
    @credit_inst.CreditDefaultSwapArguments,
    @credit_inst.CreditDefaultSwapResults,
  ]
  priv probability_ : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ]
  priv recovery_rate_ : Double
  priv discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv include_settlement_date_flows_ : Bool?
  priv numerical_fix_ : NumericalFix
  priv accrual_bias_ : AccrualBias
  priv forwards_in_coupon_period_ : ForwardsInCouponPeriod
}

///|
pub fn IsdaCdsEngine::new(
  probability : @observe.Handle[&@credit_term.DefaultProbabilityTermStructure],
  recovery_rate : Double,
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  include_settlement_date_flows? : Bool,
  numerical_fix~ : NumericalFix = Taylor,
  accrual_bias~ : AccrualBias = HalfDayBias,
  forwards_in_coupon_period~ : ForwardsInCouponPeriod = Piecewise,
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
    probability_: probability,
    recovery_rate_: recovery_rate,
    discount_curve_: discount_curve,
    include_settlement_date_flows_: include_settlement_date_flows,
    numerical_fix_: numerical_fix,
    accrual_bias_: accrual_bias,
    forwards_in_coupon_period_: forwards_in_coupon_period,
  }
}

///|
pub fn IsdaCdsEngine::isdaCreditCurve(
  self : IsdaCdsEngine,
) -> @observe.Handle[&@credit_term.DefaultProbabilityTermStructure] {
  self.probability_
}

///|
pub fn IsdaCdsEngine::isdaRateCurve(
  self : IsdaCdsEngine,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.discount_curve_
}

///|
pub impl @credit_inst.CreditDefaultSwapEngine for IsdaCdsEngine with fn core(
  self,
) {
  self.core_
}

///|
pub impl @observe.Observable for IsdaCdsEngine with fn node(self) {
  @observe.Observable::node(self.core_)
}

///|
pub impl @valuation.AbstractPricingEngine for IsdaCdsEngine with fn reset(self) {
  self.core_.reset()
}

///|
fn sorted_union(
  left : Array[@time.Date],
  right : Array[@time.Date],
) -> Array[@time.Date] {
  let result = left.copy()
  result.append(right)
  result.sort()
  let unique : Array[@time.Date] = []
  for date in result {
    if unique.is_empty() || unique[unique.length() - 1] != date {
      unique.push(date)
    }
  }
  unique
}

///|
pub impl @valuation.AbstractPricingEngine for IsdaCdsEngine with fn calculate(
  self,
) raise {
  @base.ql_require(
    !self.discount_curve_.empty(),
    "no discount term structure set",
  )
  @base.ql_require(
    !self.probability_.empty(),
    "no probability term structure set",
  )
  let discount_curve = self.discount_curve_.get()
  let probability = self.probability_.get()
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let dc1 = @daycounters.Actual360::new().to_day_counter()
  let dc2 = @daycounters.Actual360::new(include_last_day=true).to_day_counter()
  @base.ql_require(
    @curvebase.TermStructure::day_counter(discount_curve).equal(dc),
    "yield term structure day counter should be Act/365(Fixed)",
  )
  @base.ql_require(
    @curvebase.TermStructure::day_counter(probability).equal(dc),
    "probability term structure day counter should be Act/365(Fixed)",
  )
  let eval_date = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  @base.ql_require(
    @curvebase.TermStructure::reference_date(discount_curve) == eval_date,
    "yield term structure reference date should be evaluation date",
  )
  @base.ql_require(
    @curvebase.TermStructure::reference_date(probability) == eval_date,
    "probability term structure reference date should be evaluation date",
  )
  @base.ql_require(
    self.numerical_fix_ is None || self.numerical_fix_ is Taylor,
    "numerical fix must be None or Taylor",
  )
  @base.ql_require(
    self.accrual_bias_ is HalfDayBias || self.accrual_bias_ is NoBias,
    "accrual bias must be HalfDayBias or NoBias",
  )
  @base.ql_require(
    self.forwards_in_coupon_period_ is Flat ||
    self.forwards_in_coupon_period_ is Piecewise,
    "forwards in coupon period must be Flat or Piecewise",
  )
  let args = self.core_.get_arguments()
  let results = self.core_.get_results()
  @base.ql_require(
    args.settles_accrual,
    "ISDA engine not compatible with non accrual paying CDS",
  )
  @base.ql_require(
    args.pays_at_default_time,
    "ISDA engine not compatible with end period payment",
  )
  let claim = match args.claim {
    Some(claim) => claim
    None =>
      @base.ql_fail("ISDA engine not compatible with non face value claim")
  }
  @base.ql_require(
    @credit_inst.Claim::as_face_value_claim(claim) is Some(_),
    "ISDA engine not compatible with non face value claim",
  )
  let notional = args.notional.unwrap()
  let spread = args.spread.unwrap()
  let effective_start = if args.protection_start > eval_date {
    args.protection_start
  } else {
    eval_date.add_days(1)
  }
  ignore(
    @yield.YieldTermStructure::discount_time(
      discount_curve,
      0.0,
      extrapolate=true,
    ),
  )
  ignore(
    @credit_term.DefaultProbabilityTermStructure::default_probability_time(
      probability,
      0.0,
      extrapolate=true,
    ),
  )
  let y_dates = match
    @yield.YieldTermStructure::curve_description(discount_curve) {
    Some(@yield.YieldCurveDescription::DiscountCurve(kind, dates)) =>
      if kind is @interpolations.InterpolationKind::LogLinearKind {
        dates
      } else {
        @base.ql_fail("Yield curve must be flat forward interpolated")
      }
    Some(@yield.YieldCurveDescription::ForwardCurve(kind, dates)) =>
      if kind is @interpolations.InterpolationKind::BackwardFlatKind ||
        kind is @interpolations.InterpolationKind::ForwardFlatKind {
        dates
      } else {
        @base.ql_fail("Yield curve must be flat forward interpolated")
      }
    Some(@yield.YieldCurveDescription::FlatForward) => []
    None => @base.ql_fail("Yield curve must be flat forward interpolated")
  }
  let c_dates = match
    @credit_term.DefaultProbabilityTermStructure::curve_description(probability) {
    Some(
      @credit_term.DefaultCurveDescription::SurvivalProbabilityCurve(
        kind,
        dates,
      ),
    ) =>
      if kind is @interpolations.InterpolationKind::LogLinearKind {
        dates
      } else {
        @base.ql_fail("Credit curve must be flat forward interpolated")
      }
    Some(@credit_term.DefaultCurveDescription::HazardRateCurve(kind, dates)) =>
      if kind is @interpolations.InterpolationKind::BackwardFlatKind {
        dates
      } else {
        @base.ql_fail("Credit curve must be flat forward interpolated")
      }
    Some(@credit_term.DefaultCurveDescription::FlatHazardRate) => []
    None => @base.ql_fail("Credit curve must be flat forward interpolated")
  }
  let union = sorted_union(y_dates, c_dates)
  let nodes = if union.is_empty() { [args.maturity] } else { union }
  let n_fix = if self.numerical_fix_ is None { 1.0e-50 } else { 0.0 }
  let mut protection_npv = 0.0
  let mut p0 = @yield.YieldTermStructure::discount(
    discount_curve,
    effective_start.add_days(-1),
  )
  let mut q0 = @credit_term.DefaultProbabilityTermStructure::survival_probability(
    probability,
    effective_start.add_days(-1),
  )
  let mut index = 0
  while index < nodes.length() && nodes[index] <= effective_start {
    index += 1
  }
  while index < nodes.length() {
    let d1 = if nodes[index] > args.maturity {
      args.maturity
    } else {
      nodes[index]
    }
    let p1 = @yield.YieldTermStructure::discount(discount_curve, d1)
    let q1 = @credit_term.DefaultProbabilityTermStructure::survival_probability(
      probability, d1,
    )
    let fhat = @math.ln(p0) - @math.ln(p1)
    let hhat = @math.ln(q0) - @math.ln(q1)
    let fhphh = fhat + hhat
    if fhphh < 1.0e-4 && self.numerical_fix_ is Taylor {
      let square = fhphh * fhphh
      protection_npv += p0 *
        q0 *
        hhat *
        (
          1.0 -
          0.5 * fhphh +
          square / 6.0 -
          square * fhphh / 24.0 +
          square * square / 120.0
        )
    } else {
      protection_npv += hhat / (fhphh + n_fix) * (p0 * q0 - p1 * q1)
    }
    p0 = p1
    q0 = q1
    if d1 == args.maturity {
      break
    }
    index += 1
  }
  results.default_leg_npv = Some(
    protection_npv *
    @credit_inst.Claim::amount(
      claim,
      Default::default(),
      notional,
      self.recovery_rate_,
    ),
  )
  let mut premium_npv = 0.0
  let mut accrual_npv = 0.0
  for cashflow in args.leg {
    let coupon = match @core.CashFlow::as_coupon(cashflow) {
      Some(coupon) => coupon
      None => @base.ql_fail("ISDA engine requires fixed-rate coupons")
    }
    let coupon_dc = @core.Coupon::day_counter(coupon)
    @base.ql_require(
      coupon_dc.equal(dc) || coupon_dc.equal(dc1) || coupon_dc.equal(dc2),
      "ISDA engine requires a coupon day counter Act/365Fixed or Act/360",
    )
    let coupon_date = @core.Coupon::date(coupon)
    if !@core.CashFlow::has_occurred(
        cashflow,
        ref_date=effective_start,
        include_ref_date=self.include_settlement_date_flows_,
      ) {
      premium_npv += @core.CashFlow::amount(cashflow) *
        @yield.YieldTermStructure::discount(discount_curve, coupon_date) *
        @credit_term.DefaultProbabilityTermStructure::survival_probability(
          probability,
          coupon_date.add_days(-1),
        )
    }
    if !@observe.Event::has_occurred(
        @observe.SimpleEvent::new(@core.Coupon::accrual_end_date(coupon)),
        ref_date=effective_start,
        include_ref_date=Some(false),
      ) {
      let accrual_start = @core.Coupon::accrual_start_date(coupon)
      let start = if accrual_start > effective_start {
        accrual_start
      } else {
        effective_start
      }
      let start = start.add_days(-1)
      let end = coupon_date.add_days(-1)
      let t_start = @curvebase.TermStructure::time_from_reference(
          discount_curve,
          accrual_start.add_days(-1),
        ) -
        (if self.accrual_bias_ is HalfDayBias { 1.0 / 730.0 } else { 0.0 })
      let local_nodes : Array[@time.Date] = [start]
      if self.forwards_in_coupon_period_ is Piecewise {
        for node in nodes {
          if node > start && node < end {
            local_nodes.push(node)
          }
        }
      }
      local_nodes.push(end)
      let mut t0 = @curvebase.TermStructure::time_from_reference(
        discount_curve,
        local_nodes[0],
      )
      let mut pp0 = @yield.YieldTermStructure::discount(
        discount_curve,
        local_nodes[0],
      )
      let mut qq0 = @credit_term.DefaultProbabilityTermStructure::survival_probability(
        probability,
        local_nodes[0],
      )
      let mut this_accrual = 0.0
      for local_index in 1..<local_nodes.length() {
        let t1 = @curvebase.TermStructure::time_from_reference(
          discount_curve,
          local_nodes[local_index],
        )
        let pp1 = @yield.YieldTermStructure::discount(
          discount_curve,
          local_nodes[local_index],
        )
        let qq1 = @credit_term.DefaultProbabilityTermStructure::survival_probability(
          probability,
          local_nodes[local_index],
        )
        let fhat = @math.ln(pp0) - @math.ln(pp1)
        let hhat = @math.ln(qq0) - @math.ln(qq1)
        let fhphh = fhat + hhat
        if fhphh < 1.0e-4 && self.numerical_fix_ is Taylor {
          let square = fhphh * fhphh
          this_accrual += hhat *
            pp0 *
            qq0 *
            (
              (t0 - t_start) *
              (1.0 - 0.5 * fhphh + square / 6.0 - square * fhphh / 24.0) +
              (t1 - t0) *
              (0.5 - fhphh / 3.0 + square / 8.0 - square * fhphh / 30.0)
            )
        } else {
          this_accrual += hhat /
            (fhphh + n_fix) *
            (
              (t1 - t0) *
              ((pp0 * qq0 - pp1 * qq1) / (fhphh + n_fix) - pp1 * qq1) +
              (t0 - t_start) * (pp0 * qq0 - pp1 * qq1)
            )
        }
        t0 = t1
        pp0 = pp1
        qq0 = qq1
      }
      accrual_npv += this_accrual *
        notional *
        @core.Coupon::rate(coupon) *
        365.0 /
        360.0
    }
  }
  results.coupon_leg_npv = Some(premium_npv + accrual_npv)
  let upfront_payment = args.upfront_payment.unwrap()
  let upfront_discount = if !@core.CashFlow::has_occurred(
      upfront_payment,
      ref_date=eval_date,
      include_ref_date=self.include_settlement_date_flows_,
    ) {
    @yield.YieldTermStructure::discount(
      discount_curve,
      @observe.Event::date(upfront_payment),
    )
  } else {
    0.0
  }
  results.upfront_npv = Some(
    if upfront_discount != 0.0 {
      upfront_discount * @core.CashFlow::amount(upfront_payment)
    } else {
      0.0
    },
  )
  results.accrual_rebate_npv = Some(0.0)
  match args.accrual_rebate {
    Some(rebate) if @core.CashFlow::amount(rebate) != 0.0 &&
      !@core.CashFlow::has_occurred(
        rebate,
        ref_date=eval_date,
        include_ref_date=self.include_settlement_date_flows_,
      ) =>
      results.accrual_rebate_npv = Some(
        @yield.YieldTermStructure::discount(
          discount_curve,
          @observe.Event::date(rebate),
        ) *
        @core.CashFlow::amount(rebate),
      )
    _ => ()
  }
  let mut upfront_sign = 1.0
  match args.side {
    Some(@base.Seller) => {
      results.default_leg_npv = Some(-results.default_leg_npv.unwrap())
      results.accrual_rebate_npv = Some(-results.accrual_rebate_npv.unwrap())
    }
    Some(@base.Buyer) => {
      results.coupon_leg_npv = Some(-results.coupon_leg_npv.unwrap())
      results.upfront_npv = Some(-results.upfront_npv.unwrap())
      upfront_sign = -1.0
    }
    None => @base.ql_fail("unknown protection side")
  }
  let default_npv = results.default_leg_npv.unwrap()
  let coupon_npv = results.coupon_leg_npv.unwrap()
  let upfront_npv = results.upfront_npv.unwrap()
  let rebate_npv = results.accrual_rebate_npv.unwrap()
  results.instrument_results.set_values(
    value=default_npv + coupon_npv + upfront_npv + rebate_npv,
  )
  if coupon_npv != 0.0 {
    results.fair_spread = Some(
      -default_npv * spread / (coupon_npv + rebate_npv),
    )
  } else {
    results.fair_spread = None
  }
  if upfront_discount * notional != 0.0 {
    results.fair_upfront = Some(
      -upfront_sign *
      (default_npv + coupon_npv + rebate_npv) /
      (upfront_discount * notional),
    )
  } else {
    results.fair_upfront = None
  }
  if spread != 0.0 {
    results.coupon_leg_bps = Some(coupon_npv * 1.0e-4 / spread)
  } else {
    results.coupon_leg_bps = None
  }
  match args.upfront {
    Some(upfront) if upfront != 0.0 =>
      results.upfront_bps = Some(upfront_npv * 1.0e-4 / upfront)
    _ => results.upfront_bps = None
  }
}
