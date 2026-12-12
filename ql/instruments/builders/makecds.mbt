// Ported from QuantLib v1.44 ql/instruments/makecds.hpp.
// Ported from QuantLib v1.44 ql/instruments/makecds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Jose Aparicio
// Copyright (C) 2014 Peter Caspers

///|
/// Builds standard market credit default swaps.
pub struct MakeCreditDefaultSwap {
  priv tenor : @time.Period?
  priv term_date : @time.Date?
  priv schedule : @schedules.Schedule?
  priv running_spread : Double
  priv mut side : @base.Side
  priv mut nominal : Double
  priv mut upfront_rate : Double
  priv mut coupon_tenor : @time.Period
  priv mut rule : @time.DateGeneration
  priv mut convention : @time.BusinessDayConvention
  priv mut day_counter : @time.DayCounter
  priv mut settles_accrual : Bool
  priv mut pays_at_default_time : Bool
  priv mut protection_start : @time.Date
  priv mut upfront_date : @time.Date
  priv mut claim : &@credit.Claim?
  priv mut last_period_day_counter : @time.DayCounter
  priv mut rebates_accrual : Bool
  priv mut trade_date : @time.Date
  priv mut cash_settlement_days : Int32
  priv mut engine : &@credit.CreditDefaultSwapEngine?
}

///|
fn make_cds_builder(
  tenor : @time.Period?,
  term_date : @time.Date?,
  schedule : @schedules.Schedule?,
  running_spread : Double,
) -> MakeCreditDefaultSwap {
  {
    tenor,
    term_date,
    schedule,
    running_spread,
    side: @base.Buyer,
    nominal: 1.0,
    upfront_rate: 0.0,
    coupon_tenor: @time.Period::new(3, @time.Months),
    rule: @time.CDS,
    convention: @time.Following,
    day_counter: @daycounters.Actual360::new().to_day_counter(),
    settles_accrual: true,
    pays_at_default_time: true,
    protection_start: Default::default(),
    upfront_date: Default::default(),
    claim: None,
    last_period_day_counter: @daycounters.Actual360::new(include_last_day=true).to_day_counter(),
    rebates_accrual: true,
    trade_date: Default::default(),
    cash_settlement_days: 3,
    engine: None,
  }
}

///|
pub fn MakeCreditDefaultSwap::new(
  tenor : @time.Period,
  running_spread : Double,
) -> MakeCreditDefaultSwap {
  make_cds_builder(Some(tenor.copy()), None, None, running_spread)
}

///|
pub fn MakeCreditDefaultSwap::new_with_term_date(
  term_date : @time.Date,
  running_spread : Double,
) -> MakeCreditDefaultSwap {
  make_cds_builder(None, Some(term_date), None, running_spread)
}

///|
pub fn MakeCreditDefaultSwap::new_with_schedule(
  schedule : @schedules.Schedule,
  running_spread : Double,
) -> MakeCreditDefaultSwap {
  make_cds_builder(None, None, Some(schedule), running_spread)
}

///|
pub fn MakeCreditDefaultSwap::with_side(
  self : Self,
  value : @base.Side,
) -> Self {
  self.side = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_nominal(self : Self, value : Double) -> Self {
  self.nominal = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_upfront_rate(
  self : Self,
  value : Double,
) -> Self {
  self.upfront_rate = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_coupon_tenor(
  self : Self,
  value : @time.Period,
) -> Self {
  self.coupon_tenor = value.copy()
  self
}

///|
pub fn MakeCreditDefaultSwap::with_date_generation_rule(
  self : Self,
  value : @time.DateGeneration,
) -> Self {
  self.rule = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.convention = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_day_counter(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.day_counter = value
  self
}

///|
pub fn MakeCreditDefaultSwap::settle_accrual(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.settles_accrual = value
  self
}

///|
pub fn MakeCreditDefaultSwap::pay_at_default_time(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.pays_at_default_time = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_protection_start(
  self : Self,
  value : @time.Date,
) -> Self {
  self.protection_start = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_upfront_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.upfront_date = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_claim(
  self : Self,
  value : &@credit.Claim?,
) -> Self {
  self.claim = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_last_period_day_counter(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.last_period_day_counter = value
  self
}

///|
pub fn MakeCreditDefaultSwap::rebate_accrual(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.rebates_accrual = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_trade_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.trade_date = value
  self
}

///|
pub fn MakeCreditDefaultSwap::with_cash_settlement_days(
  self : Self,
  value : @base.Natural,
) -> Self {
  self.cash_settlement_days = value.reinterpret_as_int()
  self
}

///|
pub fn MakeCreditDefaultSwap::with_pricing_engine(
  self : Self,
  value : &@credit.CreditDefaultSwapEngine?,
) -> Self {
  self.engine = value
  self
}

///|
pub fn MakeCreditDefaultSwap::build(
  self : Self,
) -> @credit.CreditDefaultSwap raise @base.QlError {
  let trade_date = if @base.is_null(self.trade_date) {
    match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @time.Date::todays_date()
    }
  } else {
    self.trade_date
  }
  let calendar_impl : &@time.CalendarImpl = @calendars.WeekendsOnly::new()
  let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
  let upfront_date = if @base.is_null(self.upfront_date) {
    calendar.advance(trade_date, self.cash_settlement_days, @time.Days)
  } else {
    self.upfront_date
  }
  let protection_start = if @base.is_null(self.protection_start) {
    match self.schedule {
      Some(schedule) => schedule.at(0)
      None if self.rule == @time.CDS2015 || self.rule == @time.CDS => trade_date
      None => trade_date.add_days(1)
    }
  } else {
    self.protection_start
  }
  let schedule = match self.schedule {
    Some(schedule) => schedule
    None => {
      let end = match self.tenor {
        Some(tenor) =>
          if self.rule == @time.CDS2015 ||
            self.rule == @time.CDS ||
            self.rule == @time.OldCDS {
            @credit.cdsMaturity(trade_date, tenor, self.rule)
          } else {
            trade_date.add_period(tenor)
          }
        None =>
          match self.term_date {
            Some(date) => date
            None => @base.ql_fail("CDS builder has no maturity or schedule")
          }
      }
      @schedules.Schedule::new(
        protection_start,
        end,
        self.coupon_tenor,
        calendar,
        self.convention,
        @time.Unadjusted,
        self.rule,
        false,
      )
    }
  }
  let cds = @base.ql_wrap(fn() raise {
    match self.claim {
      Some(claim) =>
        @credit.CreditDefaultSwap::with_upfront(
          self.side,
          self.nominal,
          self.upfront_rate,
          self.running_spread,
          schedule,
          self.convention,
          self.day_counter,
          settles_accrual=self.settles_accrual,
          pays_at_default_time=self.pays_at_default_time,
          protection_start~,
          upfront_date~,
          claim~,
          last_period_day_counter=self.last_period_day_counter,
          rebates_accrual=self.rebates_accrual,
          trade_date~,
          cash_settlement_days=self.cash_settlement_days,
        )
      None =>
        @credit.CreditDefaultSwap::with_upfront(
          self.side,
          self.nominal,
          self.upfront_rate,
          self.running_spread,
          schedule,
          self.convention,
          self.day_counter,
          settles_accrual=self.settles_accrual,
          pays_at_default_time=self.pays_at_default_time,
          protection_start~,
          upfront_date~,
          last_period_day_counter=self.last_period_day_counter,
          rebates_accrual=self.rebates_accrual,
          trade_date~,
          cash_settlement_days=self.cash_settlement_days,
        )
    }
  })
  match self.engine {
    Some(engine) => @credit.CreditDefaultSwap::set_pricing_engine(cds, engine)
    None => ()
  }
  cds
}
