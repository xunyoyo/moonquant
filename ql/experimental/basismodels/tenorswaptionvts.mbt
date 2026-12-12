// Ported from QuantLib v1.44 ql/experimental/basismodels/tenorswaptionvts.hpp.
// Ported from QuantLib v1.44 ql/experimental/basismodels/tenorswaptionvts.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Sebastian Schlenkrich

///|
/// Normal swaption volatility transformed from a base Ibor tenor.
pub struct TenorSwaptionVTS {
  priv base_vts_ : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  priv discount_curve_ : @observe.Handle[&@yield.YieldTermStructure]
  priv base_index_ : @indexes.IborIndex
  priv target_index_ : @indexes.IborIndex
  priv base_fixed_frequency_ : @time.Period
  priv target_fixed_frequency_ : @time.Period
  priv base_fixed_day_counter_ : @time.DayCounter
  priv target_fixed_day_counter_ : @time.DayCounter
  priv base_date_fallback_ : @time.Date
  priv min_strike_fallback_ : Double
  priv max_strike_fallback_ : Double
  priv max_swap_tenor_fallback_ : @time.Period
  priv volatility_base_ : @swaption.SwaptionVolatilityStructureBase
}

///|
pub fn TenorSwaptionVTS::new(
  base_vts : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  discount_curve : @observe.Handle[&@yield.YieldTermStructure],
  base_index : @indexes.IborIndex,
  target_index : @indexes.IborIndex,
  base_fixed_frequency : @time.Period,
  target_fixed_frequency : @time.Period,
  base_fixed_day_counter : @time.DayCounter,
  target_fixed_day_counter : @time.DayCounter,
) -> TenorSwaptionVTS raise @base.QlError {
  let source = base_vts.get()
  let base = @swaption.SwaptionVolatilityStructureBase::with_reference_date(
    @curvebase.TermStructure::reference_date(source),
    @curvebase.TermStructure::calendar(source),
    @volatility.VolatilityTermStructure::business_day_convention(source),
    day_counter=@curvebase.TermStructure::day_counter(source),
  )
  {
    base_vts_: base_vts,
    discount_curve_: discount_curve,
    base_index_: base_index,
    target_index_: target_index,
    base_fixed_frequency_: base_fixed_frequency,
    target_fixed_frequency_: target_fixed_frequency,
    base_fixed_day_counter_: base_fixed_day_counter,
    target_fixed_day_counter_: target_fixed_day_counter,
    base_date_fallback_: @curvebase.TermStructure::max_date(source),
    min_strike_fallback_: @volatility.VolatilityTermStructure::min_strike(
      source,
    ),
    max_strike_fallback_: @volatility.VolatilityTermStructure::max_strike(
      source,
    ),
    max_swap_tenor_fallback_: @swaption.SwaptionVolatilityStructure::max_swap_tenor(
      source,
    ),
    volatility_base_: base,
  }
}

///|
pub fn TenorSwaptionVTS::max_date(self : TenorSwaptionVTS) -> @time.Date {
  self.max_date_checked() catch {
    _ => self.base_date_fallback_
  }
}

///|
pub fn TenorSwaptionVTS::max_date_checked(
  self : TenorSwaptionVTS,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.base_vts_.get())
}

///|
pub fn TenorSwaptionVTS::min_strike(self : TenorSwaptionVTS) -> Double {
  self.min_strike_checked() catch {
    _ => self.min_strike_fallback_
  }
}

///|
pub fn TenorSwaptionVTS::min_strike_checked(
  self : TenorSwaptionVTS,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::min_strike(self.base_vts_.get())
}

///|
pub fn TenorSwaptionVTS::max_strike(self : TenorSwaptionVTS) -> Double {
  self.max_strike_checked() catch {
    _ => self.max_strike_fallback_
  }
}

///|
pub fn TenorSwaptionVTS::max_strike_checked(
  self : TenorSwaptionVTS,
) -> Double raise @base.QlError {
  @volatility.VolatilityTermStructure::max_strike(self.base_vts_.get())
}

///|
pub fn TenorSwaptionVTS::max_swap_tenor(
  self : TenorSwaptionVTS,
) -> @time.Period {
  self.max_swap_tenor_checked() catch {
    _ => self.max_swap_tenor_fallback_.copy()
  }
}

///|
pub fn TenorSwaptionVTS::max_swap_tenor_checked(
  self : TenorSwaptionVTS,
) -> @time.Period raise @base.QlError {
  @swaption.SwaptionVolatilityStructure::max_swap_tenor(self.base_vts_.get())
}

///|
pub fn TenorSwaptionVTS::volatility_type(
  _self : TenorSwaptionVTS,
) -> @volatility.VolatilityType {
  @volatility.Normal
}

///|
pub impl @swaption.SwaptionVolatilityStructure for TenorSwaptionVTS with fn swaption_base(
  self,
) {
  self.volatility_base_
}

///|
pub impl @swaption.SwaptionVolatilityStructure for TenorSwaptionVTS with fn max_swap_tenor_parts(
  self,
) {
  let tenor = self.max_swap_tenor()
  (tenor.length(), tenor.units())
}

///|
pub impl @curvebase.TermStructure for TenorSwaptionVTS with fn base(self) {
  self.volatility_base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for TenorSwaptionVTS with fn max_date(self) {
  self.max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for TenorSwaptionVTS with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for TenorSwaptionVTS with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for TenorSwaptionVTS with fn volatility_base(
  self,
) {
  self.volatility_base_.volatility_base()
}

///|
pub impl @observe.Observable for TenorSwaptionVTS with fn node(self) {
  self.volatility_base_.volatility_base().term_structure().node
}

///|
pub fn TenorSwaptionVTS::smile_section_impl(
  self : TenorSwaptionVTS,
  option_time : Double,
  swap_length : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  TenorSwaptionSmileSection::new(self, option_time, swap_length)
}

///|
pub fn TenorSwaptionVTS::volatility_impl(
  self : TenorSwaptionVTS,
  option_time : Double,
  swap_length : Double,
  strike : Double,
) -> Double raise @base.QlError {
  let smile = self.smile_section_impl(option_time, swap_length)
  smile.volatility_as(strike, @volatility.Normal, shift=0.0)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for TenorSwaptionVTS with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
pub impl @swaption.SwaptionVolatilityStructure for TenorSwaptionVTS with fn volatility_impl(
  self,
  option_time,
  swap_length,
  strike,
) raise @base.QlError {
  self.volatility_impl(option_time, swap_length, strike)
}

///|
pub impl @swaption.SwaptionVolatilityStructure for TenorSwaptionVTS with fn smile_section_impl(
  self,
  option_time,
  swap_length,
) raise @base.QlError {
  self.smile_section_impl(option_time, swap_length)
}

///|
/// Protected nested QuantLib implementation containing the tenor transformation.
pub struct TenorSwaptionSmileSection {
  priv smile_base_ : @volatility.SmileSectionBase
  priv base_smile_ : &@volatility.SmileSection
  priv base_swap_rate_ : Double
  priv target_swap_rate_ : Double
  priv final_swap_rate_ : Double
  priv lambda_ : Double
  priv annuity_scaling_ : Double
}

///|
fn TenorSwaptionSmileSection::new(
  vol_ts : TenorSwaptionVTS,
  option_time : Double,
  swap_length : Double,
) -> TenorSwaptionSmileSection raise @base.QlError {
  let base_vts = vol_ts.base_vts_.get()
  let smile_base = @volatility.SmileSectionBase::with_exercise_time(
    option_time,
    day_counter=@curvebase.TermStructure::day_counter(base_vts),
    volatility_type=@volatility.Normal,
  )
  let base_smile = @swaption.SwaptionVolatilityStructure::smile_section_time_length(
    base_vts,
    option_time,
    swap_length,
    extrapolate=true,
  )
  let reference_date = @curvebase.TermStructure::reference_date(vol_ts)
  let day_counter = @curvebase.TermStructure::day_counter(vol_ts)
  let one_day_year = day_counter.year_fraction(
    reference_date,
    reference_date.add_days(1),
  )
  let exercise_days = @ql_math.closest_rounding(0)
    .round(option_time / one_day_year)
    .to_int()
  let exercise_date = reference_date.add_days(exercise_days)
  let effective_date = @indexes.InterestRateIndex::fixing_calendar(
    vol_ts.base_index_,
  ).advance(
    exercise_date,
    @indexes.InterestRateIndex::fixing_days(vol_ts.base_index_),
    @time.Days,
  )
  let months = (swap_length * 12.0).to_int()
  let maturity_date = @indexes.InterestRateIndex::fixing_calendar(
    vol_ts.base_index_,
  ).advance_period(
    effective_date,
    @time.Period::new(months, @time.Months),
    convention=@time.Unadjusted,
  )
  let base_fixed_schedule = @schedules.Schedule::new(
    effective_date,
    maturity_date,
    vol_ts.base_fixed_frequency_,
    @indexes.InterestRateIndex::fixing_calendar(vol_ts.base_index_),
    @time.ModifiedFollowing,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let final_fixed_schedule = @schedules.Schedule::new(
    effective_date,
    maturity_date,
    vol_ts.target_fixed_frequency_,
    @indexes.InterestRateIndex::fixing_calendar(vol_ts.target_index_),
    @time.ModifiedFollowing,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let base_float_schedule = @schedules.Schedule::new(
    effective_date,
    maturity_date,
    @indexes.InterestRateIndex::tenor(vol_ts.base_index_),
    @indexes.InterestRateIndex::fixing_calendar(vol_ts.base_index_),
    @time.ModifiedFollowing,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let target_float_schedule = @schedules.Schedule::new(
    effective_date,
    maturity_date,
    @indexes.InterestRateIndex::tenor(vol_ts.target_index_),
    @indexes.InterestRateIndex::fixing_calendar(vol_ts.base_index_),
    @time.ModifiedFollowing,
    @time.Unadjusted,
    @time.Backward,
    false,
  )
  let base_swap = @coupons_swaps.VanillaSwap::new(
    @swapbase.Payer,
    1.0,
    base_fixed_schedule,
    1.0,
    vol_ts.base_fixed_day_counter_,
    base_float_schedule,
    vol_ts.base_index_,
    0.0,
    @indexes.InterestRateIndex::day_counter(vol_ts.base_index_),
  )
  let target_swap = @coupons_swaps.VanillaSwap::new(
    @swapbase.Payer,
    1.0,
    base_fixed_schedule,
    1.0,
    vol_ts.base_fixed_day_counter_,
    target_float_schedule,
    vol_ts.target_index_,
    0.0,
    @indexes.InterestRateIndex::day_counter(vol_ts.target_index_),
  )
  let final_swap = @coupons_swaps.VanillaSwap::new(
    @swapbase.Payer,
    1.0,
    final_fixed_schedule,
    1.0,
    vol_ts.target_fixed_day_counter_,
    target_float_schedule,
    vol_ts.target_index_,
    0.0,
    @indexes.InterestRateIndex::day_counter(vol_ts.target_index_),
  )
  let base_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=vol_ts.discount_curve_,
  )
  let target_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=vol_ts.discount_curve_,
  )
  let final_engine = @swapbase.DiscountingSwapEngine::new(
    discount_curve=vol_ts.discount_curve_,
  )
  @swapbase.set_swap_pricing_engine(base_swap, base_engine)
  @swapbase.set_swap_pricing_engine(target_swap, target_engine)
  @swapbase.set_swap_pricing_engine(final_swap, final_engine)
  let base_rate = @base.ql_wrap(fn() raise {
    @swapbase.FixedVsFloatingSwap::fair_rate(base_swap)
  })
  let target_rate = @base.ql_wrap(fn() raise {
    @swapbase.FixedVsFloatingSwap::fair_rate(target_swap)
  })
  let final_rate = @base.ql_wrap(fn() raise {
    @swapbase.FixedVsFloatingSwap::fair_rate(final_swap)
  })
  let base_exercise = @valuation.EuropeanExercise::new(exercise_date)
  let target_exercise = @valuation.EuropeanExercise::new(exercise_date)
  let base_swaption = @rates_options.Swaption::new(base_swap, base_exercise)
  let target_swaption = @rates_options.Swaption::new(
    target_swap, target_exercise,
  )
  let base_cfs = SwaptionCashFlows::new(base_swaption, vol_ts.discount_curve_)
  let target_cfs = SwaptionCashFlows::new(
    target_swaption,
    vol_ts.discount_curve_,
  )
  let base_annuity = base_cfs.annuityWeights()
  let base_fixed_times = base_cfs.fixedTimes()
  let mut sum_tau = 0.0
  for weight in base_annuity {
    sum_tau += weight
  }
  let mut sum_tau_delta = 0.0
  for k = 0; k < base_annuity.length(); k = k + 1 {
    sum_tau_delta += base_annuity[k] *
      (base_fixed_times[base_fixed_times.length() - 1] - base_fixed_times[k])
  }
  let base_float_weights = base_cfs.floatWeights()
  let base_float_times = base_cfs.floatTimes()
  let mut sum_w = 0.0
  for weight in base_float_weights {
    sum_w += weight
  }
  let mut sum_w_delta = 0.0
  for k = 0; k < base_float_weights.length(); k = k + 1 {
    sum_w_delta += base_float_weights[k] *
      (base_float_times[base_float_times.length() - 1] - base_float_times[k])
  }
  let denominator = sum_tau_delta * sum_w - sum_w_delta * sum_tau
  let u = -sum_tau / denominator
  let v = sum_tau_delta / denominator
  let terminal_time = base_fixed_times[base_fixed_times.length() - 1]
  let target_float_weights = target_cfs.floatWeights()
  let target_float_times = target_cfs.floatTimes()
  let mut sum_base = 0.0
  let mut sum_target = 0.0
  for k = 1; k < base_float_weights.length() - 1; k = k + 1 {
    sum_base += base_float_weights[k] *
      (u * (terminal_time - base_float_times[k]) + v)
  }
  for k = 1; k < target_float_weights.length() - 1; k = k + 1 {
    sum_target += target_float_weights[k] *
      (u * (terminal_time - target_float_times[k]) + v)
  }
  let lambda = sum_target - sum_base
  let annuity_scaling = @base.ql_wrap(fn() raise {
      @swapbase.FixedVsFloatingSwap::fixed_leg_bps(target_swap)
    }) /
    @base.ql_wrap(fn() raise {
      @swapbase.FixedVsFloatingSwap::fixed_leg_bps(final_swap)
    })
  {
    smile_base_: smile_base,
    base_smile_: base_smile,
    base_swap_rate_: base_rate,
    target_swap_rate_: target_rate,
    final_swap_rate_: final_rate,
    lambda_: lambda,
    annuity_scaling_: annuity_scaling,
  }
}

///|
fn TenorSwaptionSmileSection::min_strike(
  self : TenorSwaptionSmileSection,
) -> Double {
  self.base_smile_.min_strike() + self.target_swap_rate_ - self.base_swap_rate_
}

///|
fn TenorSwaptionSmileSection::max_strike(
  self : TenorSwaptionSmileSection,
) -> Double {
  self.base_smile_.max_strike() + self.target_swap_rate_ - self.base_swap_rate_
}

///|
fn TenorSwaptionSmileSection::atm_level(
  self : TenorSwaptionSmileSection,
) -> Double {
  self.final_swap_rate_
}

///|
fn TenorSwaptionSmileSection::volatility_impl(
  self : TenorSwaptionSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let strike_base = (
      strike -
      (self.target_swap_rate_ - (1.0 + self.lambda_) * self.base_swap_rate_)
    ) /
    (1.0 + self.lambda_) /
    self.annuity_scaling_
  let base_vol = self.base_smile_.volatility_as(
    strike_base,
    @volatility.Normal,
    shift=0.0,
  )
  self.annuity_scaling_ * (1.0 + self.lambda_) * base_vol
}

///|
pub impl @volatility.SmileSection for TenorSwaptionSmileSection with fn base(
  self,
) {
  self.smile_base_
}

///|
pub impl @volatility.SmileSection for TenorSwaptionSmileSection with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.SmileSection for TenorSwaptionSmileSection with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @volatility.SmileSection for TenorSwaptionSmileSection with fn atm_level(
  self,
) raise @base.QlError {
  self.atm_level()
}

///|
pub impl @volatility.SmileSection for TenorSwaptionSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  self.volatility_impl(strike)
}

///|
pub impl @observe.Observable for TenorSwaptionSmileSection with fn node(self) {
  self.smile_base_.node()
}
