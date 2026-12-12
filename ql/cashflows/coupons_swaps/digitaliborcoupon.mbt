// Ported from QuantLib v1.44 ql/cashflows/digitaliborcoupon.hpp.
// Ported from QuantLib v1.44 ql/cashflows/digitaliborcoupon.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
pub struct DigitalIborLeg {
  schedule : @schedules.Schedule
  index : @indexes.IborIndex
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
  mut fixing_convention : @time.BusinessDayConvention
  mut payment_lag : Int32
  mut payment_calendar : @time.Calendar
  mut in_arrears : Bool
  mut call_position : @valuation.Position
  mut put_position : @valuation.Position
  mut call_atm : Bool
  mut put_atm : Bool
  mut naked_option : Bool
  mut replication : @core.DigitalReplication
}

///|
pub fn DigitalIborLeg::new(
  schedule : @schedules.Schedule,
  index : @indexes.IborIndex,
) -> DigitalIborLeg {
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
    fixing_convention: @time.Preceding,
    payment_lag: 0,
    payment_calendar: @time.Calendar::new(),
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
pub fn DigitalIborLeg::with_notionals(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.notionals = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_notional(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.notionals = [value]
  self
}

///|
pub fn DigitalIborLeg::with_fixing_days(
  self : DigitalIborLeg,
  values : Array[Int32],
) -> DigitalIborLeg {
  self.fixing_days = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_fixing_day(
  self : DigitalIborLeg,
  value : Int32,
) -> DigitalIborLeg {
  self.fixing_days = [value]
  self
}

///|
pub fn DigitalIborLeg::with_gearings(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.gearings = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_gearing(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.gearings = [value]
  self
}

///|
pub fn DigitalIborLeg::with_spreads(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.spreads = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_spread(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.spreads = [value]
  self
}

///|
pub fn DigitalIborLeg::with_call_strikes(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.call_strikes = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_call_strike(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.call_strikes = [value]
  self
}

///|
pub fn DigitalIborLeg::with_put_strikes(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.put_strikes = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_put_strike(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.put_strikes = [value]
  self
}

///|
pub fn DigitalIborLeg::with_call_payoffs(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.call_payoffs = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_call_payoff(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.call_payoffs = [value]
  self
}

///|
pub fn DigitalIborLeg::with_put_payoffs(
  self : DigitalIborLeg,
  values : Array[Double],
) -> DigitalIborLeg {
  self.put_payoffs = values.copy()
  self
}

///|
pub fn DigitalIborLeg::with_put_payoff(
  self : DigitalIborLeg,
  value : Double,
) -> DigitalIborLeg {
  self.put_payoffs = [value]
  self
}

///|
pub fn DigitalIborLeg::with_payment_day_counter(
  self : DigitalIborLeg,
  value : @time.DayCounter,
) -> DigitalIborLeg {
  self.payment_day_counter = value
  self
}

///|
pub fn DigitalIborLeg::with_payment_adjustment(
  self : DigitalIborLeg,
  value : @time.BusinessDayConvention,
) -> DigitalIborLeg {
  self.payment_adjustment = value
  self
}

///|
pub fn DigitalIborLeg::with_payment_lag(
  self : DigitalIborLeg,
  value : Int32,
) -> DigitalIborLeg {
  self.payment_lag = value
  self
}

///|
pub fn DigitalIborLeg::with_payment_calendar(
  self : DigitalIborLeg,
  value : @time.Calendar,
) -> DigitalIborLeg {
  self.payment_calendar = value
  self
}

///|
pub fn DigitalIborLeg::with_fixing_convention(
  self : DigitalIborLeg,
  value : @time.BusinessDayConvention,
) -> DigitalIborLeg {
  self.fixing_convention = value
  self
}

///|
pub fn DigitalIborLeg::in_arrears(
  self : DigitalIborLeg,
  flag~ : Bool = true,
) -> DigitalIborLeg {
  self.in_arrears = flag
  self
}

///|
pub fn DigitalIborLeg::with_call_atm(
  self : DigitalIborLeg,
  flag~ : Bool = true,
) -> DigitalIborLeg {
  self.call_atm = flag
  self
}

///|
pub fn DigitalIborLeg::with_put_atm(
  self : DigitalIborLeg,
  flag~ : Bool = true,
) -> DigitalIborLeg {
  self.put_atm = flag
  self
}

///|
pub fn DigitalIborLeg::with_long_call_option(
  self : DigitalIborLeg,
  flag~ : Bool = true,
) -> DigitalIborLeg {
  self.call_position = if flag { @valuation.Long } else { @valuation.Short }
  self
}

///|
pub fn DigitalIborLeg::with_long_put_option(
  self : DigitalIborLeg,
  flag~ : Bool = true,
) -> DigitalIborLeg {
  self.put_position = if flag { @valuation.Long } else { @valuation.Short }
  self
}

///|
pub fn DigitalIborLeg::with_naked_option(
  self : DigitalIborLeg,
  flag~ : Bool = true,
) -> DigitalIborLeg {
  self.naked_option = flag
  self
}

///|
pub fn DigitalIborLeg::with_replication(
  self : DigitalIborLeg,
  value : @core.DigitalReplication,
) -> DigitalIborLeg {
  self.replication = value
  self
}

///|
pub fn DigitalIborLeg::build(
  self : DigitalIborLeg,
) -> Array[&@core.CashFlow] raise @base.QlError {
  let plain_coupon = fn(
    spec : @core.FloatingCouponSpec,
  ) -> &@core.Coupon raise {
    IborCouponBase::new(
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
      fixing_convention=spec.fixing_convention,
    )
  }
  let digital_coupon = fn(
    spec : @core.DigitalCouponSpec,
  ) -> &@core.Coupon raise {
    let underlying = match as_floating_rate_coupon(spec.underlying) {
      Some(value) => value
      None => @base.ql_fail("DigitalIborLeg: underlying is not floating-rate")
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
