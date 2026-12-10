// Ported from QuantLib v1.44 ql/cashflows/digitalcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/digitalcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Giorgio Facchinetti

///|
pub struct DigitalCouponBase {
  underlying_coupon : &FloatingRateCoupon
  floating : FloatingRateCouponBase
  call_strike : Double
  put_strike : Double
  call_position : Double
  put_position : Double
  is_call_atm_included : Bool
  is_put_atm_included : Bool
  call_digital_payoff : Double
  put_digital_payoff : Double
  call_left_epsilon : Double
  call_right_epsilon : Double
  put_left_epsilon : Double
  put_right_epsilon : Double
  has_call_strike : Bool
  has_put_strike : Bool
  is_call_cash_or_nothing : Bool
  is_put_cash_or_nothing : Bool
  replication_type : @core.ReplicationType
  naked_option : Bool
}

///|
pub(open) trait DigitalCoupon: FloatingRateCoupon {
  fn digital_coupon_base(Self) -> DigitalCouponBase
  fn callStrike(Self) -> Double = _
  fn putStrike(Self) -> Double = _
  fn callDigitalPayoff(Self) -> Double = _
  fn putDigitalPayoff(Self) -> Double = _
  fn hasCall(Self) -> Bool = _
  fn hasPut(Self) -> Bool = _
  fn hasCollar(Self) -> Bool = _
  fn isLongCall(Self) -> Bool = _
  fn isLongPut(Self) -> Bool = _
  fn underlying(Self) -> &FloatingRateCoupon = _
  fn callOptionRate(Self) -> Double raise @base.QlError = _
  fn putOptionRate(Self) -> Double raise @base.QlError = _
  fn callPayoff(Self) -> Double raise @base.QlError = _
  fn putPayoff(Self) -> Double raise @base.QlError = _
}

///|
pub fn DigitalCouponBase::new(
  underlying : &FloatingRateCoupon,
  call_strike~ : Double = @base.null(),
  call_position~ : @valuation.Position = @valuation.Long,
  is_call_atm_included~ : Bool = false,
  call_digital_payoff~ : Double = @base.null(),
  put_strike~ : Double = @base.null(),
  put_position~ : @valuation.Position = @valuation.Long,
  is_put_atm_included~ : Bool = false,
  put_digital_payoff~ : Double = @base.null(),
  replication~ : @core.DigitalReplication = @core.DigitalReplication::new(),
  naked_option~ : Bool = false,
) -> DigitalCouponBase raise @base.QlError {
  let gap = replication.gap()
  @base.ql_require(gap > 0.0, "Non positive epsilon not allowed")
  @base.ql_require(
    !@base.is_null(put_strike) || @base.is_null(put_digital_payoff),
    "Put Cash rate not allowed if put strike is null",
  )
  @base.ql_require(
    !@base.is_null(call_strike) || @base.is_null(call_digital_payoff),
    "Call Cash rate not allowed if call strike is null",
  )
  let call_position_value = if call_position == @valuation.Long {
    1.0
  } else {
    -1.0
  }
  let put_position_value = if put_position == @valuation.Long {
    1.0
  } else {
    -1.0
  }
  let half_gap = gap / 2.0
  let (call_left, call_right, put_left, put_right) = match
    replication.replication_type() {
    @core.ReplicationType::Central => (half_gap, half_gap, half_gap, half_gap)
    @core.ReplicationType::Sub =>
      (
        if call_position == @valuation.Long {
          0.0
        } else {
          gap
        },
        if call_position == @valuation.Long {
          gap
        } else {
          0.0
        },
        if put_position == @valuation.Long {
          gap
        } else {
          0.0
        },
        if put_position == @valuation.Long {
          0.0
        } else {
          gap
        },
      )
    @core.ReplicationType::Super =>
      (
        if call_position == @valuation.Long {
          gap
        } else {
          0.0
        },
        if call_position == @valuation.Long {
          0.0
        } else {
          gap
        },
        if put_position == @valuation.Long {
          0.0
        } else {
          gap
        },
        if put_position == @valuation.Long {
          gap
        } else {
          0.0
        },
      )
  }
  let floating = FloatingRateCouponBase::new(
    @observe.Event::date(underlying),
    @core.Coupon::nominal(underlying),
    @core.Coupon::accrual_start_date(underlying),
    @core.Coupon::accrual_end_date(underlying),
    FloatingRateCoupon::fixingDays(underlying),
    FloatingRateCoupon::index(underlying),
    gearing=FloatingRateCoupon::gearing(underlying),
    spread=FloatingRateCoupon::spread(underlying),
    reference_period_start=@core.Coupon::reference_period_start(underlying),
    reference_period_end=@core.Coupon::reference_period_end(underlying),
    day_counter=@core.Coupon::day_counter(underlying),
    is_in_arrears=FloatingRateCoupon::isInArrears(underlying),
    ex_coupon_date=@core.CashFlow::ex_coupon_date(underlying),
    fixing_convention=FloatingRateCoupon::fixingConvention(underlying),
  )
  ignore(
    floating.coupon.cashflow.lazy_base
    .node()
    .register_with(@observe.Observable::node(underlying)),
  )
  {
    underlying_coupon: underlying,
    floating,
    call_strike,
    put_strike,
    call_position: call_position_value,
    put_position: put_position_value,
    is_call_atm_included,
    is_put_atm_included,
    call_digital_payoff,
    put_digital_payoff,
    call_left_epsilon: call_left,
    call_right_epsilon: call_right,
    put_left_epsilon: put_left,
    put_right_epsilon: put_right,
    has_call_strike: !@base.is_null(call_strike),
    has_put_strike: !@base.is_null(put_strike),
    is_call_cash_or_nothing: !@base.is_null(call_digital_payoff),
    is_put_cash_or_nothing: !@base.is_null(put_digital_payoff),
    replication_type: replication.replication_type(),
    naked_option,
  }
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn digital_pricer_underlying(
  self,
) {
  Some(self.underlying_coupon)
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn floating_rate_base(
  self,
) {
  self.floating
}

///|
pub impl DigitalCoupon for DigitalCouponBase with fn digital_coupon_base(self) {
  self
}

///|
impl DigitalCoupon with fn callStrike(self) {
  if DigitalCoupon::digital_coupon_base(self).has_call_strike {
    DigitalCoupon::digital_coupon_base(self).call_strike
  } else {
    @base.null()
  }
}

///|
impl DigitalCoupon with fn putStrike(self) {
  if DigitalCoupon::digital_coupon_base(self).has_put_strike {
    DigitalCoupon::digital_coupon_base(self).put_strike
  } else {
    @base.null()
  }
}

///|
impl DigitalCoupon with fn callDigitalPayoff(self) {
  if DigitalCoupon::digital_coupon_base(self).is_call_cash_or_nothing {
    DigitalCoupon::digital_coupon_base(self).call_digital_payoff
  } else {
    @base.null()
  }
}

///|
impl DigitalCoupon with fn putDigitalPayoff(self) {
  if DigitalCoupon::digital_coupon_base(self).is_put_cash_or_nothing {
    DigitalCoupon::digital_coupon_base(self).put_digital_payoff
  } else {
    @base.null()
  }
}

///|
impl DigitalCoupon with fn hasCall(self) {
  DigitalCoupon::digital_coupon_base(self).has_call_strike
}

///|
impl DigitalCoupon with fn hasPut(self) {
  DigitalCoupon::digital_coupon_base(self).has_put_strike
}

///|
impl DigitalCoupon with fn hasCollar(self) {
  DigitalCoupon::hasCall(self) && DigitalCoupon::hasPut(self)
}

///|
impl DigitalCoupon with fn isLongCall(self) {
  DigitalCoupon::digital_coupon_base(self).call_position == 1.0
}

///|
impl DigitalCoupon with fn isLongPut(self) {
  DigitalCoupon::digital_coupon_base(self).put_position == 1.0
}

///|
impl DigitalCoupon with fn underlying(self) {
  DigitalCoupon::digital_coupon_base(self).underlying_coupon
}

///|
impl DigitalCoupon with fn callPayoff(self) raise @base.QlError {
  let base = DigitalCoupon::digital_coupon_base(self)
  if !base.has_call_strike {
    0.0
  } else {
    let rate = FloatingRateCoupon::rate(base.underlying_coupon)
    let difference = rate - base.call_strike
    let distance = if difference > 0.0 { difference } else { -difference }
    let is_in_the_money = difference > 1.0e-16
    let is_included_at_the_money = base.is_call_atm_included &&
      distance <= 1.0e-16
    if is_in_the_money || is_included_at_the_money {
      if base.is_call_cash_or_nothing {
        base.call_digital_payoff
      } else {
        rate
      }
    } else {
      0.0
    }
  }
}

///|
impl DigitalCoupon with fn putPayoff(self) raise @base.QlError {
  let base = DigitalCoupon::digital_coupon_base(self)
  if !base.has_put_strike {
    0.0
  } else {
    let rate = FloatingRateCoupon::rate(base.underlying_coupon)
    let difference = base.put_strike - rate
    let distance = if difference > 0.0 { difference } else { -difference }
    let is_in_the_money = difference > 1.0e-16
    let is_included_at_the_money = base.is_put_atm_included &&
      distance <= 1.0e-16
    if is_in_the_money || is_included_at_the_money {
      if base.is_put_cash_or_nothing {
        base.put_digital_payoff
      } else {
        rate
      }
    } else {
      0.0
    }
  }
}

///|
impl DigitalCoupon with fn callOptionRate(self) raise @base.QlError {
  let base = DigitalCoupon::digital_coupon_base(self)
  if !base.has_call_strike {
    0.0
  } else {
    let step = if base.is_call_cash_or_nothing {
      base.call_digital_payoff
    } else {
      base.call_strike
    }
    let next = CappedFlooredCouponBase::new(
      base.underlying_coupon,
      cap=base.call_strike + base.call_right_epsilon,
    )
    let previous = CappedFlooredCouponBase::new(
      base.underlying_coupon,
      cap=base.call_strike - base.call_left_epsilon,
    )
    let step_rate = step *
      (
        (FloatingRateCoupon::rate(next) - FloatingRateCoupon::rate(previous)) /
        (base.call_left_epsilon + base.call_right_epsilon)
      )
    if base.is_call_cash_or_nothing {
      step_rate
    } else {
      let at_strike = CappedFlooredCouponBase::new(
        base.underlying_coupon,
        cap=base.call_strike,
      )
      step_rate +
      FloatingRateCoupon::rate(base.underlying_coupon) -
      FloatingRateCoupon::rate(at_strike)
    }
  }
}

///|
impl DigitalCoupon with fn putOptionRate(self) raise @base.QlError {
  let base = DigitalCoupon::digital_coupon_base(self)
  if !base.has_put_strike {
    0.0
  } else {
    let step = if base.is_put_cash_or_nothing {
      base.put_digital_payoff
    } else {
      base.put_strike
    }
    let next = CappedFlooredCouponBase::new(
      base.underlying_coupon,
      floor=base.put_strike + base.put_right_epsilon,
    )
    let previous = CappedFlooredCouponBase::new(
      base.underlying_coupon,
      floor=base.put_strike - base.put_left_epsilon,
    )
    let step_rate = step *
      (
        (FloatingRateCoupon::rate(next) - FloatingRateCoupon::rate(previous)) /
        (base.put_left_epsilon + base.put_right_epsilon)
      )
    if base.is_put_cash_or_nothing {
      step_rate
    } else {
      let at_strike = CappedFlooredCouponBase::new(
        base.underlying_coupon,
        floor=base.put_strike,
      )
      step_rate +
      FloatingRateCoupon::rate(base.underlying_coupon) -
      FloatingRateCoupon::rate(at_strike)
    }
  }
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn rate(self) raise @base.QlError {
  let base = DigitalCoupon::digital_coupon_base(self)
  let lazy_base = base.floating.coupon.cashflow.lazy_base
  lazy_base.calculate(() => FloatingRateCoupon::performCalculations(self)) catch {
    @base.QlError::_ as error => raise error
    error => @base.ql_fail(error.to_string())
  }
  base.floating.rate
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn performCalculations(
  self,
) raise @base.QlError {
  let base = DigitalCoupon::digital_coupon_base(self)
  let underlying = base.underlying_coupon
  let pricer = match FloatingRateCoupon::pricer(underlying) {
    Some(value) => value
    None => @base.ql_fail("pricer not set")
  }
  let fixing_date = FloatingRateCoupon::fixingDate(underlying)
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  let underlying_rate = if base.naked_option {
    0.0
  } else {
    FloatingRateCoupon::rate(underlying)
  }
  if fixing_date < today ||
    (
      fixing_date == today &&
      @observe.Settings::current().enforces_todays_historic_fixings()
    ) {
    base.floating.rate = underlying_rate +
      base.call_position * DigitalCoupon::callPayoff(self) +
      base.put_position * DigitalCoupon::putPayoff(self)
  } else if fixing_date == today &&
    @curvebase.Index::has_historical_fixing(
      FloatingRateCoupon::index(underlying),
      fixing_date,
    ) {
    base.floating.rate = underlying_rate +
      base.call_position * DigitalCoupon::callPayoff(self) +
      base.put_position * DigitalCoupon::putPayoff(self)
  } else {
    ignore(pricer)
    base.floating.rate = underlying_rate +
      base.call_position * DigitalCoupon::callOptionRate(self) +
      base.put_position * DigitalCoupon::putOptionRate(self)
  }
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn setPricer(
  self,
  pricer,
) raise @base.QlError {
  let floating = FloatingRateCoupon::floating_rate_base(self)
  match floating.pricer {
    Some(previous) =>
      ignore(
        @observe.Observable::node(self).unregister_with(
          @observe.Observable::node(previous),
        ),
      )
    None => ()
  }
  floating.pricer = Some(pricer)
  ignore(
    @observe.Observable::node(self).register_with(
      @observe.Observable::node(pricer),
    ),
  )
  @observe.LazyObjectBehavior::update(self)
  FloatingRateCoupon::setPricer(
    DigitalCoupon::digital_coupon_base(self).underlying_coupon,
    pricer,
  )
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn pricer(self) {
  FloatingRateCoupon::pricer(
    DigitalCoupon::digital_coupon_base(self).underlying_coupon,
  )
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn convexityAdjustment(
  self,
) raise @base.QlError {
  FloatingRateCoupon::convexityAdjustment(
    DigitalCoupon::digital_coupon_base(self).underlying_coupon,
  )
}

///|
pub impl FloatingRateCoupon for DigitalCouponBase with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}

///|
pub impl @core.Coupon for DigitalCouponBase with fn coupon_base(self) {
  self.floating.coupon
}

///|
pub impl @core.Coupon for DigitalCouponBase with fn day_counter(self) {
  self.floating.day_counter
}

///|
pub impl @core.Coupon for DigitalCouponBase with fn rate(self) raise @base.QlError {
  FloatingRateCoupon::rate(self)
}

///|
pub impl @core.Coupon for DigitalCouponBase with fn accrued_amount(self, date) raise @base.QlError {
  FloatingRateCoupon::accruedAmount(self, date)
}

///|
pub impl @core.CashFlow for DigitalCouponBase with fn cashflow_base(self) {
  self.floating.coupon.cashflow
}

///|
pub impl @core.CashFlow for DigitalCouponBase with fn amount(self) raise @base.QlError {
  FloatingRateCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
pub impl @core.CashFlow for DigitalCouponBase with fn as_coupon(self) {
  Some(self)
}

///|
pub impl @core.CashFlow for DigitalCouponBase with fn publish_self(self) {
  publish_floating_rate_coupon(self)
}

///|
pub impl @observe.Observable for DigitalCouponBase with fn node(self) {
  self.floating.coupon.cashflow.lazy_base.node()
}

///|
pub impl @observe.Event for DigitalCouponBase with fn date(self) {
  self.floating.coupon.payment_date
}

///|
pub impl @observe.LazyObjectBehavior for DigitalCouponBase with fn base(self) {
  self.floating.coupon.cashflow.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for DigitalCouponBase with fn perform_calculations(
  self,
) raise {
  FloatingRateCoupon::performCalculations(self)
}

///|
pub impl @observe.LazyObjectBehavior for DigitalCouponBase with fn deep_update(
  self,
) {
  @observe.LazyObjectBehavior::deep_update(
    DigitalCoupon::digital_coupon_base(self).underlying_coupon,
  )
  @observe.LazyObjectBehavior::update(self)
}

///|
pub type DigitalIborCoupon = DigitalCouponBase

///|
pub type DigitalCmsCoupon = DigitalCouponBase

///|
pub type DigitalCmsSpreadCoupon = DigitalCouponBase
