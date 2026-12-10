// Ported from QuantLib v1.44 ql/instruments/makevanillaswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/makevanillaswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007, 2010 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2006 StatPro Italia srl

///|
pub struct MakeVanillaSwap {
  priv index : @indexes.IborIndex
  priv mut swap_tenor : @time.Period
  priv mut nominal : Double
  priv mut swap_type : @swapbase.SwapType
  priv mut fixed_rate : Double
  priv mut forward_start : @time.Period
  priv mut settlement_days : Int32?
  priv mut settlement_calendar : @time.Calendar
  priv mut effective_date : @time.Date
  priv mut termination_date : @time.Date
  priv mut payment_convention : @time.BusinessDayConvention?
  priv mut fixed_leg_tenor : @time.Period
  priv mut fixed_leg_calendar : @time.Calendar
  priv mut fixed_leg_convention : @time.BusinessDayConvention
  priv mut fixed_leg_termination_date_convention : @time.BusinessDayConvention
  priv mut fixed_leg_rule : @time.DateGeneration
  priv mut fixed_leg_end_of_month : Bool
  priv mut fixed_leg_first_date : @time.Date
  priv mut fixed_leg_next_to_last_date : @time.Date
  priv mut fixed_leg_day_count : @time.DayCounter
  priv mut floating_leg_tenor : @time.Period
  priv mut floating_leg_calendar : @time.Calendar
  priv mut floating_leg_convention : @time.BusinessDayConvention
  priv mut floating_leg_termination_date_convention : @time.BusinessDayConvention
  priv mut floating_leg_rule : @time.DateGeneration
  priv mut floating_leg_end_of_month : Bool
  priv mut floating_leg_first_date : @time.Date
  priv mut floating_leg_next_to_last_date : @time.Date
  priv mut floating_leg_day_count : @time.DayCounter
  priv mut maturity_end_of_month : Bool?
  priv mut floating_leg_spread : Double
  priv mut indexed_coupons : Bool?
  priv mut pricing_engine : &@swapbase.SwapEngine?
}

///|
pub fn MakeVanillaSwap::new(
  tenor : @time.Period,
  index : @indexes.IborIndex,
  fixed_rate~ : Double = @base.null(),
  forward_start~ : @time.Period = Default::default(),
) -> Self {
  let calendar = @curvebase.Index::fixing_calendar(index)
  let convention = index.business_day_convention()
  {
    index,
    swap_tenor: tenor.copy(),
    nominal: 1.0,
    swap_type: @swapbase.Payer,
    fixed_rate,
    forward_start: forward_start.copy(),
    settlement_days: None,
    settlement_calendar: @time.Calendar::new(),
    effective_date: @base.null(),
    termination_date: @base.null(),
    payment_convention: None,
    fixed_leg_tenor: Default::default(),
    fixed_leg_calendar: calendar,
    fixed_leg_convention: @time.ModifiedFollowing,
    fixed_leg_termination_date_convention: @time.ModifiedFollowing,
    fixed_leg_rule: @time.Backward,
    fixed_leg_end_of_month: false,
    fixed_leg_first_date: @base.null(),
    fixed_leg_next_to_last_date: @base.null(),
    fixed_leg_day_count: @time.DayCounter::new(),
    floating_leg_tenor: @indexes.InterestRateIndex::tenor(index),
    floating_leg_calendar: calendar,
    floating_leg_convention: convention,
    floating_leg_termination_date_convention: convention,
    floating_leg_rule: @time.Backward,
    floating_leg_end_of_month: false,
    floating_leg_first_date: @base.null(),
    floating_leg_next_to_last_date: @base.null(),
    floating_leg_day_count: @indexes.InterestRateIndex::day_counter(index),
    maturity_end_of_month: None,
    floating_leg_spread: 0.0,
    indexed_coupons: None,
    pricing_engine: None,
  }
}

///|
pub fn MakeVanillaSwap::with_nominal(self : Self, value : Double) -> Self {
  self.nominal = value
  self
}

///|
pub fn MakeVanillaSwap::with_type(
  self : Self,
  value : @swapbase.SwapType,
) -> Self {
  self.swap_type = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_rate(self : Self, value : Double) -> Self {
  self.fixed_rate = value
  self
}

///|
pub fn MakeVanillaSwap::with_forward_start(
  self : Self,
  value : @time.Period,
) -> Self {
  self.forward_start = value
  self
}

///|
pub fn MakeVanillaSwap::with_settlement_days(
  self : Self,
  value : Int32,
) -> Self {
  self.settlement_days = Some(value)
  self
}

///|
pub fn MakeVanillaSwap::with_settlement_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.settlement_calendar = value
  self
}

///|
pub fn MakeVanillaSwap::with_effective_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.effective_date = value
  self
}

///|
pub fn MakeVanillaSwap::with_payment_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.payment_convention = Some(value)
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_tenor(
  self : Self,
  value : @time.Period,
) -> Self {
  self.fixed_leg_tenor = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.fixed_leg_calendar = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.fixed_leg_convention = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_termination_date_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.fixed_leg_termination_date_convention = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_rule(
  self : Self,
  value : @time.DateGeneration,
) -> Self {
  self.fixed_leg_rule = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_end_of_month(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.fixed_leg_end_of_month = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_first_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.fixed_leg_first_date = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_next_to_last_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.fixed_leg_next_to_last_date = value
  self
}

///|
pub fn MakeVanillaSwap::with_fixed_leg_day_count(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.fixed_leg_day_count = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_tenor(
  self : Self,
  value : @time.Period,
) -> Self {
  self.floating_leg_tenor = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_calendar(
  self : Self,
  value : @time.Calendar,
) -> Self {
  self.floating_leg_calendar = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.floating_leg_convention = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_termination_date_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.floating_leg_termination_date_convention = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_rule(
  self : Self,
  value : @time.DateGeneration,
) -> Self {
  self.floating_leg_rule = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_end_of_month(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.floating_leg_end_of_month = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_first_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.floating_leg_first_date = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_next_to_last_date(
  self : Self,
  value : @time.Date,
) -> Self {
  self.floating_leg_next_to_last_date = value
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_day_count(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.floating_leg_day_count = value
  self
}

///|
pub fn MakeVanillaSwap::with_maturity_end_of_month(
  self : Self,
  value~ : Bool = true,
) -> Self {
  self.maturity_end_of_month = Some(value)
  self
}

///|
pub fn MakeVanillaSwap::with_floating_leg_spread(
  self : Self,
  value : Double,
) -> Self {
  self.floating_leg_spread = value
  self
}

///|
pub fn MakeVanillaSwap::receive_fixed(self : Self, flag~ : Bool = true) -> Self {
  self.with_type(if flag { @swapbase.Receiver } else { @swapbase.Payer })
}

///|
pub fn MakeVanillaSwap::with_termination_date(
  self : Self,
  date : @time.Date,
) -> Self {
  self.termination_date = date
  if !@base.is_null(date) {
    self.swap_tenor = Default::default()
  }
  self
}

///|
pub fn MakeVanillaSwap::with_rule(
  self : Self,
  rule : @time.DateGeneration,
) -> Self {
  self.fixed_leg_rule = rule
  self.floating_leg_rule = rule
  self
}

///|
pub fn MakeVanillaSwap::with_indexed_coupons(
  self : Self,
  indexed~ : Bool? = Some(true),
) -> Self {
  self.indexed_coupons = indexed
  self
}

///|
pub fn MakeVanillaSwap::with_at_par_coupons(
  self : Self,
  at_par~ : Bool = true,
) -> Self {
  self.with_indexed_coupons(indexed=Some(!at_par))
}

///|
/// The SwapEngine trait checks engine compatibility at compile time (K0035).
pub fn MakeVanillaSwap::with_pricing_engine(
  self : Self,
  engine : &@swapbase.SwapEngine?,
) -> Self {
  self.pricing_engine = engine
  self
}

///|
pub fn MakeVanillaSwap::with_discounting_term_structure(
  self : Self,
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  let engine : &@swapbase.SwapEngine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=curve,
    include_settlement_date_flows=false,
  )
  self.with_pricing_engine(Some(engine))
}

///|
fn MakeVanillaSwap::start_date(self : Self) -> @time.Date raise @base.QlError {
  if !@base.is_null(self.effective_date) {
    @base.ql_require(
      self.settlement_days is None,
      "cannot set both an explicit effective date and settlement days; use one or the other",
    )
    return self.effective_date
  }
  let today = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let spot_date = match self.settlement_days {
    Some(days) => {
      let calendar = if self.settlement_calendar.empty() {
        self.floating_leg_calendar
      } else {
        self.settlement_calendar
      }
      calendar.advance(today, days, @time.Days)
    }
    None => {
      let calendar = @curvebase.Index::fixing_calendar(self.index)
      @indexes.InterestRateIndex::value_date(self.index, calendar.adjust(today))
    }
  }
  let date = spot_date.add_period(self.forward_start)
  let length = self.forward_start.length()
  if length < 0 {
    self.floating_leg_calendar.adjust(date, convention=@time.Preceding)
  } else if length > 0 {
    self.floating_leg_calendar.adjust(date, convention=@time.Following)
  } else {
    date
  }
}

///|
fn MakeVanillaSwap::end_date(
  self : Self,
  start : @time.Date,
) -> @time.Date raise @base.QlError {
  if !@base.is_null(self.termination_date) {
    return self.termination_date
  }
  let end = start.add_period(self.swap_tenor)
  let end_of_month = self.maturity_end_of_month.unwrap_or(
    self.floating_leg_end_of_month,
  )
  if end_of_month &&
    @schedules.allows_end_of_month(self.swap_tenor) &&
    self.floating_leg_calendar.is_end_of_month(start) {
    self.floating_leg_calendar.end_of_month(end)
  } else {
    end
  }
}

///|
fn MakeVanillaSwap::fixed_tenor(
  self : Self,
  start : @time.Date,
  end : @time.Date,
) -> @time.Period raise @base.QlError {
  if self.fixed_leg_tenor.length() != 0 {
    return self.fixed_leg_tenor
  }
  let tenor = if self.swap_tenor.length() == 0 && end > start {
    @time.Period::new((12 * end.days_since(start) + 182) / 365, @time.Months)
  } else {
    self.swap_tenor
  }
  let currency = @indexes.InterestRateIndex::currency(self.index).code()
  match currency {
    "EUR" | "USD" | "CHF" | "SEK" => @time.Period::new(1, @time.Years)
    "GBP" =>
      if tenor.less_equal(@time.Period::new(1, @time.Years)) {
        @time.Period::new(1, @time.Years)
      } else {
        @time.Period::new(6, @time.Months)
      }
    "JPY" => @time.Period::new(6, @time.Months)
    "AUD" =>
      if tenor.greater_equal(@time.Period::new(4, @time.Years)) {
        @time.Period::new(6, @time.Months)
      } else {
        @time.Period::new(3, @time.Months)
      }
    "HKD" => @time.Period::new(3, @time.Months)
    _ => @base.ql_fail("unknown fixed leg default tenor for " + currency)
  }
}

///|
fn MakeVanillaSwap::fixed_day_count(
  self : Self,
) -> @time.DayCounter raise @base.QlError {
  if !self.fixed_leg_day_count.empty() {
    return self.fixed_leg_day_count
  }
  let currency = @indexes.InterestRateIndex::currency(self.index).code()
  match currency {
    "USD" => @daycounters.Actual360::new().to_day_counter()
    "EUR" | "CHF" | "SEK" =>
      @daycounters.Thirty360::new(BondBasis).to_day_counter()
    "GBP" | "JPY" | "AUD" | "HKD" | "THB" =>
      @daycounters.Actual365Fixed::new().to_day_counter()
    _ => @base.ql_fail("unknown fixed leg day counter for " + currency)
  }
}

///|
pub fn MakeVanillaSwap::build(self : Self) -> VanillaSwap raise {
  let start = self.start_date()
  let end = self.end_date(start)
  let fixed_schedule = @schedules.Schedule::new(
    start,
    end,
    self.fixed_tenor(start, end),
    self.fixed_leg_calendar,
    self.fixed_leg_convention,
    self.fixed_leg_termination_date_convention,
    self.fixed_leg_rule,
    self.fixed_leg_end_of_month,
    first_date=self.fixed_leg_first_date,
    next_to_last_date=self.fixed_leg_next_to_last_date,
  )
  let floating_schedule = @schedules.Schedule::new(
    start,
    end,
    self.floating_leg_tenor,
    self.floating_leg_calendar,
    self.floating_leg_convention,
    self.floating_leg_termination_date_convention,
    self.floating_leg_rule,
    self.floating_leg_end_of_month,
    first_date=self.floating_leg_first_date,
    next_to_last_date=self.floating_leg_next_to_last_date,
  )
  let fixed_day_count = self.fixed_day_count()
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
  let make_swap = (nominal, fixed_rate) => {
    VanillaSwap::new(
      self.swap_type,
      nominal,
      fixed_schedule,
      fixed_rate,
      fixed_day_count,
      floating_schedule,
      self.index,
      self.floating_leg_spread,
      self.floating_leg_day_count,
      payment_convention?=self.payment_convention,
      use_indexed_coupons?=self.indexed_coupons,
    )
  }
  let fixed_rate = if @base.is_null(self.fixed_rate) {
    let swap = make_swap(100.0, 0.0)
    @swapbase.set_swap_pricing_engine(swap, engine)
    @swapbase.FixedVsFloatingSwap::fair_rate(swap)
  } else {
    self.fixed_rate
  }
  let swap = make_swap(self.nominal, fixed_rate)
  @swapbase.set_swap_pricing_engine(swap, engine)
  swap
}
