// Ported from QuantLib v1.44 ql/pricingengines/swaption/discretizedswaption.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swaption/discretizedswaption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2007 StatPro Italia srl
// Copyright (C) 2021, 2022 Ralf Konrad Eckel

///|
/// A swaption represented on a lattice.
pub struct DiscretizedSwaption {
  priv option : @lattice.DiscretizedOption
  priv last_payment : @base.Time
}

///|
/// Constructs a discretized swaption after snapping nearby schedule dates to exercise dates.
pub fn DiscretizedSwaption::new(
  arguments : @rates_options.SwaptionArguments,
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
) -> DiscretizedSwaption raise @base.QlError {
  let swap = match arguments.swap {
    Some(swap) => swap
    None => @base.ql_fail("swap not set")
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("exercise not set")
  }
  let settlement_method = match arguments.settlement_method {
    Some(settlement_method) => settlement_method
    None => @base.ql_fail("settlement method not set")
  }
  let (snapped_arguments, fixed_adjustments, floating_adjustments) = prepare_swaption_with_snapped_dates(
    arguments, swap, exercise, settlement_method,
  )
  let snapped_exercise = match snapped_arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("exercise not set")
  }
  @base.ql_require(
    !snapped_arguments.fixed_pay_dates.is_empty(),
    "fixed pay dates are empty",
  )
  @base.ql_require(
    !snapped_arguments.floating_pay_dates.is_empty(),
    "floating pay dates are empty",
  )
  let last_fixed_payment = day_counter.year_fraction(
    reference_date,
    snapped_arguments.fixed_pay_dates[snapped_arguments.fixed_pay_dates.length() -
    1],
  )
  let last_floating_payment = day_counter.year_fraction(
    reference_date,
    snapped_arguments.floating_pay_dates[snapped_arguments.floating_pay_dates.length() -
    1],
  )
  let last_payment = if last_fixed_payment > last_floating_payment {
    last_fixed_payment
  } else {
    last_floating_payment
  }
  let exercise_dates = @valuation.Exercise::dates(snapped_exercise)
  let exercise_times = Array::make(exercise_dates.length(), 0.0)
  for i in 0..<exercise_dates.length() {
    exercise_times[i] = day_counter.year_fraction(
      reference_date,
      exercise_dates[i],
    )
  }
  let placeholder = @lattice.DiscretizedDiscountBond::new()
  let option = @lattice.DiscretizedOption::new(
    placeholder,
    @valuation.Exercise::type_(snapped_exercise),
    exercise_times,
  )
  let underlying = @swap_lattice.DiscretizedSwap::new(
    fixed_vs_floating_arguments(snapped_arguments),
    reference_date,
    day_counter,
    fixed_coupon_adjustments=fixed_adjustments,
    floating_coupon_adjustments=floating_adjustments,
  )
  @lattice.DiscretizedOption::set_underlying(option, underlying)
  { option, last_payment, }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwaption with fn base(self) {
  @lattice.DiscretizedAsset::base(self.option)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwaption with fn reset(
  self,
  size,
) raise {
  let underlying = @lattice.DiscretizedOption::underlying(self.option)
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  @lattice.DiscretizedAsset::initialize(underlying, lattice, self.last_payment)
  @lattice.DiscretizedOption::reset_values(self.option, size)
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwaption with fn mandatory_times(
  self,
) raise {
  @lattice.DiscretizedAsset::mandatory_times(self.option)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwaption with fn post_adjust_values_impl(
  self,
) raise {
  @lattice.DiscretizedAsset::post_adjust_values_impl(self.option)
}

///|
fn within_previous_week(
  date1 : @time.Date,
  date2 : @time.Date,
) -> Bool raise @base.QlError {
  date2 >= date1.add_days(-7) && date2 <= date1
}

///|
fn within_next_week(
  date1 : @time.Date,
  date2 : @time.Date,
) -> Bool raise @base.QlError {
  date2 >= date1 && date2 <= date1.add_days(7)
}

///|
fn within_one_week(
  date1 : @time.Date,
  date2 : @time.Date,
) -> Bool raise @base.QlError {
  within_previous_week(date1, date2) || within_next_week(date1, date2)
}

///|
fn prepare_swaption_with_snapped_dates(
  arguments : @rates_options.SwaptionArguments,
  swap : &@swapbase.FixedVsFloatingSwap,
  exercise : &@valuation.Exercise,
  settlement_method : @rates_options.SettlementMethod,
) -> (
  @rates_options.SwaptionArguments,
  Array[@lattice.CouponAdjustment],
  Array[@lattice.CouponAdjustment],
) raise @base.QlError {
  let fixed_dates = @swapbase.FixedVsFloatingSwap::fixed_schedule(swap).dates()
  let floating_dates = @swapbase.FixedVsFloatingSwap::floating_schedule(swap).dates()
  let fixed_adjustments = Array::make(
    @swapbase.FixedVsFloatingSwap::fixed_leg(swap).length(),
    @lattice.CouponAdjustment::Pre,
  )
  let floating_adjustments = Array::make(
    @swapbase.FixedVsFloatingSwap::floating_leg(swap).length(),
    @lattice.CouponAdjustment::Pre,
  )
  for exercise_date in @valuation.Exercise::dates(exercise) {
    for j in 0..<(fixed_dates.length() - 1) {
      let unadjusted_date = fixed_dates[j]
      if exercise_date != unadjusted_date &&
        within_one_week(exercise_date, unadjusted_date) {
        fixed_dates[j] = exercise_date
        if within_previous_week(exercise_date, unadjusted_date) {
          fixed_adjustments[j] = @lattice.CouponAdjustment::Post
        }
      }
    }
    for j in 0..<(floating_dates.length() - 1) {
      let unadjusted_date = floating_dates[j]
      if exercise_date != unadjusted_date &&
        within_one_week(exercise_date, unadjusted_date) {
        floating_dates[j] = exercise_date
        if within_previous_week(exercise_date, unadjusted_date) {
          floating_adjustments[j] = @lattice.CouponAdjustment::Post
        }
      }
    }
  }
  let fixed_schedule = @schedules.Schedule::from_dates(fixed_dates)
  let floating_schedule = @schedules.Schedule::from_dates(floating_dates)
  let snapped_swap = @coupons_swaps.VanillaSwap::new(
    @swapbase.FixedVsFloatingSwap::type_(swap),
    @base.ql_wrap(fn() raise { @swapbase.FixedVsFloatingSwap::nominal(swap) }),
    fixed_schedule,
    @swapbase.FixedVsFloatingSwap::fixed_rate(swap),
    @swapbase.FixedVsFloatingSwap::fixed_day_count(swap),
    floating_schedule,
    @swapbase.FixedVsFloatingSwap::ibor_index(swap),
    @swapbase.FixedVsFloatingSwap::spread(swap),
    @swapbase.FixedVsFloatingSwap::floating_day_count(swap),
    payment_convention=@swapbase.FixedVsFloatingSwap::payment_convention(swap),
  )
  let snapped_swaption = @rates_options.Swaption::new(
    snapped_swap,
    exercise,
    delivery=arguments.settlement_type,
    settlement_method~,
  )
  let snapped_arguments = @rates_options.SwaptionArguments::new()
  @rates_options.Swaption::setupArguments(snapped_swaption, snapped_arguments)
  (snapped_arguments, fixed_adjustments, floating_adjustments)
}

///|
fn fixed_vs_floating_arguments(
  arguments : @rates_options.SwaptionArguments,
) -> @swapbase.FixedVsFloatingSwapArguments {
  {
    legs: arguments.legs,
    payer: arguments.payer,
    swap_type: arguments.swap_type,
    nominal: arguments.nominal,
    fixed_nominals: arguments.fixed_nominals,
    fixed_reset_dates: arguments.fixed_reset_dates,
    fixed_pay_dates: arguments.fixed_pay_dates,
    floating_nominals: arguments.floating_nominals,
    floating_accrual_times: arguments.floating_accrual_times,
    floating_reset_dates: arguments.floating_reset_dates,
    floating_fixing_dates: arguments.floating_fixing_dates,
    floating_pay_dates: arguments.floating_pay_dates,
    fixed_coupons: arguments.fixed_coupons,
    floating_spreads: arguments.floating_spreads,
    floating_coupons: arguments.floating_coupons,
  }
}
