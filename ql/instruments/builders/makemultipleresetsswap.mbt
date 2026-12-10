// Ported from QuantLib v1.44 ql/instruments/makemultipleresetsswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/makemultipleresetsswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Zain Mughal

///|
pub using @swaps {type MultipleResetsSwap}

///|
/// Builds multiple-resets swaps. By default the fixed leg frequency matches
/// the coupon period implied by the index tenor and the resets per coupon.
pub struct MakeMultipleResetsSwap {
  priv mut tenor : @time.Period
  priv ibor_index : @indexes.IborIndex
  priv resets_per_coupon : Int32
  priv mut fixed_rate : Double
  priv mut forward_start : @time.Period
  priv mut settlement_days : @base.Natural
  priv mut effective_date : @time.Date
  priv mut termination_date : @time.Date
  priv mut swap_type : @swapbase.SwapType
  priv mut nominal : Double
  priv mut fixed_frequency : @time.Frequency
  priv mut fixed_day_count : @time.DayCounter
  priv mut fixed_convention : @time.BusinessDayConvention
  priv mut spread : Double
  priv mut averaging_method : @core.RateAveraging
  priv mut bind_engine : ((MultipleResetsSwap) -> Unit raise @base.QlError)?
}

///|
pub fn MakeMultipleResetsSwap::new(
  tenor : @time.Period,
  ibor_index : @indexes.IborIndex,
  resets_per_coupon : Int32,
) -> Self {
  {
    tenor: tenor.copy(),
    ibor_index,
    resets_per_coupon,
    fixed_rate: @base.null(),
    forward_start: Default::default(),
    settlement_days: @base.null(),
    effective_date: @base.null(),
    termination_date: @base.null(),
    swap_type: @swapbase.Payer,
    nominal: 1.0,
    fixed_frequency: @time.NoFrequency,
    fixed_day_count: @indexes.InterestRateIndex::day_counter(ibor_index),
    fixed_convention: @time.ModifiedFollowing,
    spread: 0.0,
    averaging_method: @core.Compound,
    bind_engine: None,
  }
}

///|
pub fn MakeMultipleResetsSwap::receive_fixed(
  self : Self,
  flag~ : Bool = true,
) -> Self {
  self.with_type(if flag { @swapbase.Receiver } else { @swapbase.Payer })
}

///|
pub fn MakeMultipleResetsSwap::with_type(
  self : Self,
  value : @swapbase.SwapType,
) -> Self {
  self.swap_type = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_nominal(
  self : Self,
  value : Double,
) -> Self {
  self.nominal = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_fixed_rate(
  self : Self,
  value : Double,
) -> Self {
  self.fixed_rate = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_settlement_days(
  self : Self,
  value : @base.Natural,
) -> Self {
  self.settlement_days = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_effective_date(
  self : Self,
  date : @time.Date,
) -> Self {
  self.effective_date = date
  self
}

///|
pub fn MakeMultipleResetsSwap::with_termination_date(
  self : Self,
  date : @time.Date,
) -> Self {
  self.termination_date = date
  if !@base.is_null(date) {
    self.tenor = Default::default()
  }
  self
}

///|
pub fn MakeMultipleResetsSwap::with_forward_start(
  self : Self,
  value : @time.Period,
) -> Self {
  self.forward_start = value.copy()
  self
}

///|
pub fn MakeMultipleResetsSwap::with_fixed_leg_frequency(
  self : Self,
  value : @time.Frequency,
) -> Self {
  self.fixed_frequency = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_fixed_leg_day_count(
  self : Self,
  value : @time.DayCounter,
) -> Self {
  self.fixed_day_count = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_fixed_leg_convention(
  self : Self,
  value : @time.BusinessDayConvention,
) -> Self {
  self.fixed_convention = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_floating_leg_spread(
  self : Self,
  value : Double,
) -> Self {
  self.spread = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_averaging_method(
  self : Self,
  value : @core.RateAveraging,
) -> Self {
  self.averaging_method = value
  self
}

///|
pub fn MakeMultipleResetsSwap::with_discounting_term_structure(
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
/// Selects the swap pricing engine. Passing `None` restores automatic discounting.
pub fn MakeMultipleResetsSwap::with_pricing_engine(
  self : Self,
  engine : &@swapbase.SwapEngine?,
) -> Self {
  self.bind_engine = engine.map(engine => {
    swap => @swapbase.set_swap_pricing_engine(swap, engine)
  })
  self
}

///|
/// Selects a pricing engine that takes fixed-versus-floating swap arguments.
/// This is the second typed binding for C++ `withPricingEngine` (K0035).
pub fn MakeMultipleResetsSwap::with_fixed_vs_floating_pricing_engine(
  self : Self,
  engine : &@swapbase.FixedVsFloatingSwapEngine,
) -> Self {
  self.bind_engine = Some(swap => {
    @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, engine)
  })
  self
}

///|
fn MakeMultipleResetsSwap::start_date(
  self : Self,
  calendar : @time.Calendar,
) -> @time.Date raise @base.QlError {
  if !@base.is_null(self.effective_date) {
    @base.ql_require(
      @base.is_null(self.settlement_days),
      "withEffectiveDate and withSettlementDays are mutually exclusive",
    )
    return self.effective_date
  }
  let settlement_days = if @base.is_null(self.settlement_days) {
    @indexes.InterestRateIndex::fixing_days(self.ibor_index)
  } else {
    self.settlement_days.reinterpret_as_int()
  }
  let reference_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let spot_date = calendar.advance(
    calendar.adjust(reference_date),
    settlement_days,
    @time.Days,
  )
  let convention = if self.forward_start.length() < 0 {
    @time.Preceding
  } else {
    @time.Following
  }
  calendar.advance_period(spot_date, self.forward_start, convention~)
}

///|
fn MakeMultipleResetsSwap::attach_engine(
  self : Self,
  swap : MultipleResetsSwap,
  require_curve : Bool,
) -> Unit raise @base.QlError {
  match self.bind_engine {
    Some(bind) => bind(swap)
    None => {
      let curve = self.ibor_index.ibor_base().term_structure_
      if curve.empty() {
        if require_curve {
          let index_name = @indexes.InterestRateIndex::name(self.ibor_index)
          @base.ql_require(
            false,
            "null term structure set to this instance of \{index_name}",
          )
        }
      } else {
        let engine = @swapbase.DiscountingSwapEngine::new(
          discount_curve=curve,
          include_settlement_date_flows=false,
        )
        @swapbase.set_swap_pricing_engine(swap, engine)
      }
    }
  }
}

///|
pub fn MakeMultipleResetsSwap::build(
  self : Self,
) -> MultipleResetsSwap raise @base.QlError {
  let calendar = @indexes.InterestRateIndex::fixing_calendar(self.ibor_index)
  let convention = self.ibor_index.business_day_convention()
  let start_date = self.start_date(calendar)
  // Let the schedules adjust the end date after generating backwards from it.
  let end_date = if @base.is_null(self.termination_date) {
    start_date.add_period(self.tenor)
  } else {
    self.termination_date
  }
  let reset_tenor = @indexes.InterestRateIndex::tenor(self.ibor_index)
  let fixed_frequency = if self.fixed_frequency == @time.NoFrequency {
    reset_tenor.multiply(self.resets_per_coupon).frequency()
  } else {
    self.fixed_frequency
  }
  let fixed_schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    @time.Period::from_frequency(fixed_frequency),
    calendar,
    self.fixed_convention,
    self.fixed_convention,
    @time.Backward,
    false,
  )
  let full_reset_schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    reset_tenor,
    calendar,
    convention,
    convention,
    @time.Backward,
    false,
  )
  let make_swap = fixed_rate => {
    MultipleResetsSwap::new(
      self.swap_type,
      self.nominal,
      fixed_schedule,
      fixed_rate,
      self.fixed_day_count,
      full_reset_schedule,
      self.ibor_index,
      self.resets_per_coupon,
      spread=self.spread,
      averaging_method=self.averaging_method,
    )
  }
  let fixed_rate = if @base.is_null(self.fixed_rate) {
    let temporary_swap = make_swap(0.0)
    self.attach_engine(temporary_swap, true)
    @base.ql_wrap(() => @swapbase.FixedVsFloatingSwap::fair_rate(temporary_swap))
  } else {
    self.fixed_rate
  }
  let swap = make_swap(fixed_rate)
  self.attach_engine(swap, false)
  swap
}
