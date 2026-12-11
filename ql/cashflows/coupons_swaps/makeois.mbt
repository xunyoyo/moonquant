// Ported from QuantLib v1.44 ql/instruments/makeois.hpp.
// Ported from QuantLib v1.44 ql/instruments/makeois.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2014, 2015 Ferdinando Ametrano
// Copyright (C) 2015 Paolo Mazzocchi
// Copyright (C) 2017 Joseph Jeisman
// Copyright (C) 2017 Fabrice Lecuyer
// Copyright (C) 2026 Sergio Araujo

///|
pub struct MakeOIS {
  priv index : @indexes.OvernightIndex
  priv mut tenor : @time.Period
  priv mut settlement_days : Int32?
  priv mut termination_date : @time.Date
  priv mut fixed_end_of_month : Bool
  priv mut overnight_end_of_month : Bool
  priv mut maturity_end_of_month : Bool?
  priv mut default_end_of_month : Bool
  priv mut pricing_engine : &@swapbase.SwapEngine?
  priv mut swap_type : @swapbase.SwapType
  priv mut nominal : Double
  priv mut fixed_rate : Double
  priv mut forward_start : @time.Period
  priv mut settlement_calendar : @time.Calendar
  priv mut effective_date : @time.Date
  priv mut payment_calendar : @time.Calendar
  priv mut payment_adjustment : @time.BusinessDayConvention
  priv mut payment_lag : Int32
  priv mut fixed_calendar : @time.Calendar
  priv mut overnight_calendar : @time.Calendar
  priv mut fixed_frequency : @time.Frequency
  priv mut overnight_frequency : @time.Frequency
  priv mut fixed_convention : @time.BusinessDayConvention
  priv mut overnight_convention : @time.BusinessDayConvention
  priv mut fixed_termination_convention : @time.BusinessDayConvention
  priv mut overnight_termination_convention : @time.BusinessDayConvention
  priv mut fixed_rule : @time.DateGeneration
  priv mut overnight_rule : @time.DateGeneration
  priv mut fixed_day_count : @time.DayCounter
  priv mut overnight_spread : Double
  priv mut telescopic_value_dates : Bool
  priv mut averaging_method : @core.RateAveraging
  priv mut lookback_days : Int32
  priv mut lockout_days : Int32
  priv mut observation_shift : Bool
  priv mut rounding_precision : Int32?
}

///|
pub fn MakeOIS::new(
  tenor : @time.Period,
  index : @indexes.OvernightIndex,
  fixed_rate~ : Double = @base.null(),
  forward_start~ : @time.Period = Default::default(),
) -> Self {
  let calendar = @curvebase.Index::fixing_calendar(index)
  {
    index,
    tenor: tenor.copy(),
    settlement_days: None,
    termination_date: @base.null(),
    fixed_end_of_month: false,
    overnight_end_of_month: false,
    maturity_end_of_month: None,
    default_end_of_month: true,
    pricing_engine: None,
    swap_type: @swapbase.Payer,
    nominal: 1.0,
    fixed_rate,
    forward_start: forward_start.copy(),
    settlement_calendar: @time.Calendar::new(),
    effective_date: @base.null(),
    payment_calendar: @time.Calendar::new(),
    payment_adjustment: @time.Following,
    payment_lag: 0,
    fixed_calendar: calendar,
    overnight_calendar: calendar,
    fixed_frequency: @time.Annual,
    overnight_frequency: @time.Annual,
    fixed_convention: @time.ModifiedFollowing,
    overnight_convention: @time.ModifiedFollowing,
    fixed_termination_convention: @time.ModifiedFollowing,
    overnight_termination_convention: @time.ModifiedFollowing,
    fixed_rule: @time.Backward,
    overnight_rule: @time.Backward,
    fixed_day_count: @indexes.InterestRateIndex::day_counter(index),
    overnight_spread: 0.0,
    telescopic_value_dates: false,
    averaging_method: @core.Compound,
    lookback_days: @base.null(),
    lockout_days: 0,
    observation_shift: false,
    rounding_precision: None,
  }
}

///|
pub fn MakeOIS::with_type(self : Self, value : @swapbase.SwapType) -> Self {
  self.swap_type = value
  self
}

///|
pub fn MakeOIS::with_nominal(self : Self, value : Double) -> Self {
  self.nominal = value
  self
}

///|
pub fn MakeOIS::with_fixed_rate(self : Self, value : Double) -> Self {
  self.fixed_rate = value
  self
}

///|
pub fn MakeOIS::with_forward_start(self : Self, value : @time.Period) -> Self {
  self.forward_start = value.copy()
  self
}

///|
pub fn MakeOIS::with_settlement_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.settlement_calendar = value
  self
}

///|
pub fn MakeOIS::with_effective_date(self : Self, value : @time.Date) -> Self {
  self.effective_date = value
  self
}

///|
pub fn MakeOIS::with_payment_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.payment_calendar = value
  self
}

///|
pub fn MakeOIS::with_payment_adjustment(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.payment_adjustment = value
  self
}

///|
pub fn MakeOIS::with_payment_lag(self : Self, value : Int32) -> Self {
  self.payment_lag = value
  self
}

///|
pub fn MakeOIS::with_fixed_leg_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.fixed_calendar = value
  self
}

///|
pub fn MakeOIS::with_overnight_leg_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.overnight_calendar = value
  self
}

///|
pub fn MakeOIS::with_fixed_leg_payment_frequency(
  self : Self,
  value : @time.Frequency,
) -> Self {
  self.fixed_frequency = value
  self
}

///|
pub fn MakeOIS::with_overnight_leg_payment_frequency(
  self : Self,
  value : @time.Frequency,
) -> Self {
  self.overnight_frequency = value
  self
}

///|
pub fn MakeOIS::with_fixed_leg_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.fixed_convention = value
  self
}

///|
pub fn MakeOIS::with_overnight_leg_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.overnight_convention = value
  self
}

///|
pub fn MakeOIS::with_fixed_leg_termination_date_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.fixed_termination_convention = value
  self
}

///|
pub fn MakeOIS::with_overnight_leg_termination_date_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.overnight_termination_convention = value
  self
}

///|
pub fn MakeOIS::with_fixed_leg_rule(
  self : Self,
  value : @time.DateGeneration,
) -> Self {
  self.fixed_rule = value
  self
}

///|
pub fn MakeOIS::with_overnight_leg_rule(
  self : Self,
  value : @time.DateGeneration,
) -> Self {
  self.overnight_rule = value
  self
}

///|
pub fn MakeOIS::with_fixed_leg_day_count(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.fixed_day_count = value
  self
}

///|
pub fn MakeOIS::with_overnight_leg_spread(self : Self, value : Double) -> Self {
  self.overnight_spread = value
  self
}

///|
pub fn MakeOIS::with_telescopic_value_dates(self : Self, value : Bool) -> Self {
  self.telescopic_value_dates = value
  self
}

///|
pub fn MakeOIS::with_averaging_method(
  self : Self,
  value : @core.RateAveraging,
) -> Self {
  self.averaging_method = value
  self
}

///|
pub fn MakeOIS::with_lookback_days(self : Self, value : Int32) -> Self {
  self.lookback_days = value
  self
}

///|
pub fn MakeOIS::with_lockout_days(self : Self, value : Int32) -> Self {
  self.lockout_days = value
  self
}

///|
pub fn MakeOIS::with_observation_shift(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.observation_shift = value
  self
}

///|
pub fn MakeOIS::with_rounding_precision(self : Self, value : Int32?) -> Self {
  self.rounding_precision = value
  self
}

///|
pub fn MakeOIS::with_calendar(self : Self, value : @time.Calendar) -> Self {
  self.with_fixed_leg_calendar(value).with_overnight_leg_calendar(value)
}

///|
pub fn MakeOIS::with_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.with_fixed_leg_convention(value).with_overnight_leg_convention(value)
}

///|
pub fn MakeOIS::with_termination_date_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self
  .with_fixed_leg_termination_date_convention(value)
  .with_overnight_leg_termination_date_convention(value)
}

///|
pub fn MakeOIS::with_end_of_month(self : Self, value~ : Bool = true) -> Self {
  self
  .with_fixed_leg_end_of_month(value~)
  .with_overnight_leg_end_of_month(value~)
}

///|
pub fn MakeOIS::with_rule(self : Self, value : @time.DateGeneration) -> Self {
  self.with_fixed_leg_rule(value).with_overnight_leg_rule(value)
}

///|
pub fn MakeOIS::with_payment_frequency(
  self : Self,
  value : @time.Frequency,
) -> Self {
  self
  .with_fixed_leg_payment_frequency(value)
  .with_overnight_leg_payment_frequency(value)
}

///|
pub fn MakeOIS::receive_fixed(self : Self, value~ : Bool = true) -> Self {
  self.with_type(if value { @swapbase.Receiver } else { @swapbase.Payer })
}

///|
pub fn MakeOIS::with_settlement_days(self : Self, value : Int32) -> Self {
  self.settlement_days = Some(value)
  self
}

///|
pub fn MakeOIS::with_termination_date(self : Self, value : @time.Date) -> Self {
  self.termination_date = value
  if !@base.is_null(value) {
    self.tenor = Default::default()
  }
  self
}

///|
pub fn MakeOIS::with_fixed_leg_end_of_month(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.fixed_end_of_month = value
  self.default_end_of_month = false
  self
}

///|
pub fn MakeOIS::with_overnight_leg_end_of_month(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.overnight_end_of_month = value
  self.default_end_of_month = false
  self
}

///|
pub fn MakeOIS::with_maturity_end_of_month(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.maturity_end_of_month = Some(value)
  self.default_end_of_month = false
  self
}

///|
pub fn MakeOIS::with_pricing_engine(
  self : Self,
  engine : &@swapbase.SwapEngine,
) -> Self {
  self.pricing_engine = Some(engine)
  self
}

///|
pub fn MakeOIS::with_discounting_term_structure(
  self : Self,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  self.with_pricing_engine(
    @swapbase.DiscountingSwapEngine::new(
      discount_curve=curve,
      include_settlement_date_flows=false,
    ),
  )
}

///|
fn MakeOIS::start_date(self : Self) -> @time.Date raise @base.QlError {
  @base.ql_require(
    @base.is_null(self.effective_date) || self.settlement_days is None,
    "cannot set both an explicit effective date and settlement days; use one or the other",
  )
  if !@base.is_null(self.effective_date) {
    return self.effective_date
  }
  let today = @observe.Settings::current()
    .evaluation_date()
    .unwrap_or(@time.Date::todays_date())
  let settlement_calendar = if self.settlement_calendar.empty() {
    self.overnight_calendar
  } else {
    self.settlement_calendar
  }
  let settlement_days = match self.settlement_days {
    Some(days) => days
    // QuantLib v1.44 ql/instruments/makeois.cpp:65 checks the index type.
    // OvernightIndex carries the index family name in place of that type.
    None =>
      match @indexes.InterestRateIndex::family_name(self.index) {
        "Sonia" => 0
        "CORRA" => 1
        _ => 2
      }
  }
  let spot = settlement_calendar.advance(today, settlement_days, @time.Days)
  self.overnight_calendar.adjust(
    spot.add_period(self.forward_start),
    convention=if self.forward_start.length() < 0 {
      @time.Preceding
    } else {
      @time.Following
    },
  )
}

///|
fn ois_schedule(
  start : @time.Date,
  end : @time.Date,
  frequency : @time.Frequency,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  termination_convention : @time.BusinessDayConvention,
  rule : @time.DateGeneration,
  end_of_month : Bool,
) -> @schedules.Schedule raise @base.QlError {
  let once = frequency == @time.Once || rule == @time.Zero
  @schedules.Schedule::new(
    start,
    end,
    @time.Period::from_frequency(if once { @time.Once } else { frequency }),
    calendar,
    convention,
    termination_convention,
    if once {
      @time.Zero
    } else {
      rule
    },
    end_of_month,
  )
}

///|
pub fn MakeOIS::build(self : Self) -> OvernightIndexedSwap raise {
  let start = self.start_date()
  let (fixed_eom, overnight_eom, maturity_eom) = if self.default_end_of_month {
    let eom = self.overnight_calendar.is_end_of_month(start)
    (eom, eom, eom)
  } else {
    (
      self.fixed_end_of_month,
      self.overnight_end_of_month,
      self.maturity_end_of_month.unwrap_or(self.overnight_end_of_month),
    )
  }
  let end = if @base.is_null(self.termination_date) {
    let maturity = start.add_period(self.tenor)
    if maturity_eom &&
      @schedules.allows_end_of_month(self.tenor) &&
      self.overnight_calendar.is_end_of_month(start) {
      self.overnight_calendar.end_of_month(maturity)
    } else {
      maturity
    }
  } else {
    self.termination_date
  }
  let fixed_schedule = ois_schedule(
    start,
    end,
    self.fixed_frequency,
    self.fixed_calendar,
    self.fixed_convention,
    self.fixed_termination_convention,
    self.fixed_rule,
    fixed_eom,
  )
  let overnight_schedule = ois_schedule(
    start,
    end,
    self.overnight_frequency,
    self.overnight_calendar,
    self.overnight_convention,
    self.overnight_termination_convention,
    self.overnight_rule,
    overnight_eom,
  )
  let engine : &@swapbase.SwapEngine = match self.pricing_engine {
    Some(engine) => engine
    None => {
      let forwarding = self.index.ibor_base().term_structure_
      if @base.is_null(self.fixed_rate) {
        @base.ql_require(
          !forwarding.empty(),
          "null term structure set to this instance of " +
          @curvebase.Index::name(self.index),
        )
      }
      @swapbase.DiscountingSwapEngine::new(
        discount_curve=forwarding,
        include_settlement_date_flows=false,
      )
    }
  }
  let make_swap = rate => {
    OvernightIndexedSwap::new(
      self.swap_type,
      self.nominal,
      fixed_schedule,
      rate,
      self.fixed_day_count,
      self.index,
      overnight_schedule~,
      spread=self.overnight_spread,
      payment_lag=self.payment_lag,
      payment_adjustment=self.payment_adjustment,
      payment_calendar=self.payment_calendar,
      telescopic_value_dates=self.telescopic_value_dates,
      averaging_method=self.averaging_method,
      lookback_days=self.lookback_days,
      lockout_days=self.lockout_days,
      observation_shift=self.observation_shift,
      rounding_precision?=self.rounding_precision,
    )
  }
  let rate = if @base.is_null(self.fixed_rate) {
    let temp = make_swap(0.0)
    @swapbase.set_swap_pricing_engine(temp, engine)
    @swapbase.FixedVsFloatingSwap::fair_rate(temp)
  } else {
    self.fixed_rate
  }
  let swap = make_swap(rate)
  @swapbase.set_swap_pricing_engine(swap, engine)
  swap
}
