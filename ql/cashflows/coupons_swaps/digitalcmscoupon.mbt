// Ported from QuantLib v1.44 ql/cashflows/digitalcmscoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/digitalcmscoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
pub struct DigitalCmsLeg {
  schedule : @schedules.Schedule
  index : &SwapIndex
  mut notionals : Array[Double]
  mut fixing_days : Array[Int32]
  mut gearings : Array[Double]
  mut spreads : Array[Double]
  mut call_strikes : Array[Double]
  mut call_payoffs : Array[Double]
  mut put_strikes : Array[Double]
  mut put_payoffs : Array[Double]
  mut payment_day_counter : @time.DayCounter
  mut payment_adjustment : @time.BusinessDayConvention
  mut in_arrears : Bool
  mut call_position : @valuation.Position
  mut put_position : @valuation.Position
  mut call_atm : Bool
  mut put_atm : Bool
  mut naked_option : Bool
  mut replication : @core.DigitalReplication
}

///|
pub fn DigitalCmsLeg::new(
  schedule : @schedules.Schedule,
  index : &SwapIndex,
) -> DigitalCmsLeg {
  {
    schedule,
    index,
    notionals: [],
    fixing_days: [],
    gearings: [],
    spreads: [],
    call_strikes: [],
    call_payoffs: [],
    put_strikes: [],
    put_payoffs: [],
    payment_day_counter: @time.DayCounter::new(),
    payment_adjustment: @time.Following,
    in_arrears: false,
    call_position: @valuation.Long,
    put_position: @valuation.Long,
    call_atm: false,
    put_atm: false,
    naked_option: false,
    replication: @core.DigitalReplication::new(),
  }
}

///|
pub fn DigitalCmsLeg::with_notionals(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.notionals = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_notional(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.notionals = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_fixing_days(
  self : DigitalCmsLeg,
  values : Array[Int32],
) -> DigitalCmsLeg {
  self.fixing_days = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_fixing_day(
  self : DigitalCmsLeg,
  value : Int32,
) -> DigitalCmsLeg {
  self.fixing_days = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_gearings(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.gearings = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_gearing(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.gearings = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_spreads(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.spreads = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_spread(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.spreads = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_call_strikes(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.call_strikes = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_call_strike(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.call_strikes = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_put_strikes(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.put_strikes = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_put_strike(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.put_strikes = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_call_payoffs(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.call_payoffs = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_call_payoff(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.call_payoffs = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_put_payoffs(
  self : DigitalCmsLeg,
  values : Array[Double],
) -> DigitalCmsLeg {
  self.put_payoffs = values.copy()
  self
}

///|
pub fn DigitalCmsLeg::with_put_payoff(
  self : DigitalCmsLeg,
  value : Double,
) -> DigitalCmsLeg {
  self.put_payoffs = [value]
  self
}

///|
pub fn DigitalCmsLeg::with_payment_day_counter(
  self : DigitalCmsLeg,
  value : @time.DayCounter,
) -> DigitalCmsLeg {
  self.payment_day_counter = value
  self
}

///|
pub fn DigitalCmsLeg::with_payment_adjustment(
  self : DigitalCmsLeg,
  value : @time.BusinessDayConvention,
) -> DigitalCmsLeg {
  self.payment_adjustment = value
  self
}

///|
pub fn DigitalCmsLeg::in_arrears(
  self : DigitalCmsLeg,
  flag~ : Bool = true,
) -> DigitalCmsLeg {
  self.in_arrears = flag
  self
}

///|
pub fn DigitalCmsLeg::with_call_atm(
  self : DigitalCmsLeg,
  flag~ : Bool = true,
) -> DigitalCmsLeg {
  self.call_atm = flag
  self
}

///|
pub fn DigitalCmsLeg::with_put_atm(
  self : DigitalCmsLeg,
  flag~ : Bool = true,
) -> DigitalCmsLeg {
  self.put_atm = flag
  self
}

///|
pub fn DigitalCmsLeg::with_long_call_option(
  self : DigitalCmsLeg,
  flag~ : Bool = true,
) -> DigitalCmsLeg {
  self.call_position = if flag { @valuation.Long } else { @valuation.Short }
  self
}

///|
pub fn DigitalCmsLeg::with_long_put_option(
  self : DigitalCmsLeg,
  flag~ : Bool = true,
) -> DigitalCmsLeg {
  self.put_position = if flag { @valuation.Long } else { @valuation.Short }
  self
}

///|
pub fn DigitalCmsLeg::with_naked_option(
  self : DigitalCmsLeg,
  flag~ : Bool = true,
) -> DigitalCmsLeg {
  self.naked_option = flag
  self
}

///|
pub fn DigitalCmsLeg::with_replication(
  self : DigitalCmsLeg,
  value : @core.DigitalReplication,
) -> DigitalCmsLeg {
  self.replication = value
  self
}

///|
pub fn DigitalCmsLeg::build(
  self : DigitalCmsLeg,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let plain_coupon = fn(
    spec : @core.FloatingCouponSpec,
  ) -> &@core.Coupon raise {
    CmsCouponBase::new(
      spec.payment_date,
      spec.nominal,
      spec.accrual_start_date,
      spec.accrual_end_date,
      spec.fixing_days,
      self.index,
      gearing=spec.gearing,
      spread=spec.spread,
      reference_period_start=spec.reference_period_start,
      reference_period_end=spec.reference_period_end,
      day_counter=spec.payment_day_counter,
      is_in_arrears=spec.is_in_arrears,
      ex_coupon_date=spec.ex_coupon_date,
    )
  }
  let digital_coupon = fn(
    spec : @core.DigitalCouponSpec,
  ) -> &@core.Coupon raise {
    let underlying = match as_floating_rate_coupon(spec.underlying) {
      Some(value) => value
      None => @base.ql_fail("DigitalCmsLeg: underlying is not floating-rate")
    }
    DigitalCouponBase::new(
      underlying,
      call_strike=spec.call_strike,
      call_position=spec.call_position,
      is_call_atm_included=spec.is_call_atm_included,
      call_digital_payoff=spec.call_digital_payoff,
      put_strike=spec.put_strike,
      put_position=spec.put_position,
      is_put_atm_included=spec.is_put_atm_included,
      put_digital_payoff=spec.put_digital_payoff,
      replication=spec.replication,
      naked_option=spec.naked_option,
    )
  }
  @base.ql_wrap(fn() raise {
    @core.floating_digital_leg(
      self.schedule,
      self.notionals,
      () => @indexes.InterestRateIndex::fixing_days(self.index),
      self.payment_day_counter,
      self.payment_adjustment,
      self.fixing_days,
      self.gearings,
      self.spreads,
      self.in_arrears,
      self.call_strikes,
      self.call_position,
      self.call_atm,
      self.call_payoffs,
      self.put_strikes,
      self.put_position,
      self.put_atm,
      self.put_payoffs,
      self.replication,
      plain_coupon,
      digital_coupon,
      naked_option=self.naked_option,
    )
  })
}
