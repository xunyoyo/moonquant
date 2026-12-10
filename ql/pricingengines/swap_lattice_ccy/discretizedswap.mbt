// Ported from QuantLib v1.44 ql/pricingengines/swap/discretizedswap.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/swap/discretizedswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2007 StatPro Italia srl
// Copyright (C) 2022 Ralf Konrad Eckel

///|
/// Swap cash flows represented on a lattice.
pub struct DiscretizedSwap {
  priv base : @lattice.DiscretizedAssetBase
  priv swap_type : @swapbase.SwapType
  priv nominal : Double
  priv fixed_coupons : Array[Double]
  priv floating_accrual_times : Array[Double]
  priv floating_spreads : Array[Double]
  priv floating_coupons : Array[Double]
  priv fixed_reset_times : Array[@base.Time]
  priv fixed_pay_times : Array[@base.Time]
  priv fixed_coupon_adjustments : Array[@lattice.CouponAdjustment]
  priv fixed_reset_time_is_in_past : Array[Bool]
  priv floating_reset_times : Array[@base.Time]
  priv floating_pay_times : Array[@base.Time]
  priv floating_coupon_adjustments : Array[@lattice.CouponAdjustment]
  priv floating_reset_time_is_in_past : Array[Bool]
}

///|
/// Creates a discretized swap. Omitted coupon adjustment arrays default to Pre.
pub fn DiscretizedSwap::new(
  arguments : @swapbase.FixedVsFloatingSwapArguments,
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  fixed_coupon_adjustments? : Array[@lattice.CouponAdjustment],
  floating_coupon_adjustments? : Array[@lattice.CouponAdjustment],
) -> DiscretizedSwap raise @base.QlError {
  let fixed_adjustments = match fixed_coupon_adjustments {
    Some(adjustments) => adjustments.copy()
    None =>
      Array::make(
        arguments.fixed_pay_dates.length(),
        @lattice.CouponAdjustment::Pre,
      )
  }
  let floating_adjustments = match floating_coupon_adjustments {
    Some(adjustments) => adjustments.copy()
    None =>
      Array::make(
        arguments.floating_pay_dates.length(),
        @lattice.CouponAdjustment::Pre,
      )
  }
  @base.ql_require(
    fixed_adjustments.length() == arguments.fixed_pay_dates.length(),
    "The fixed coupon adjustments must have the same size as the number of fixed coupons.",
  )
  @base.ql_require(
    floating_adjustments.length() == arguments.floating_pay_dates.length(),
    "The floating coupon adjustments must have the same size as the number of floating coupons.",
  )

  let include_today = match
    @observe.Settings::current().include_todays_cash_flows() {
    Some(include) => include
    None => false
  }
  let fixed_reset_times = Array::make(arguments.fixed_reset_dates.length(), 0.0)
  let fixed_pay_times = Array::make(arguments.fixed_reset_dates.length(), 0.0)
  let fixed_reset_time_is_in_past = Array::make(
    arguments.fixed_reset_dates.length(),
    false,
  )
  for i in 0..<arguments.fixed_reset_dates.length() {
    let reset_time = day_counter.year_fraction(
      reference_date,
      arguments.fixed_reset_dates[i],
    )
    let pay_time = day_counter.year_fraction(
      reference_date,
      arguments.fixed_pay_dates[i],
    )
    let reset_is_in_past = reset_time < 0.0 &&
      (pay_time > 0.0 || (include_today && pay_time == 0.0))
    fixed_reset_times[i] = reset_time
    fixed_pay_times[i] = pay_time
    fixed_reset_time_is_in_past[i] = reset_is_in_past
    if reset_is_in_past {
      fixed_adjustments[i] = @lattice.CouponAdjustment::Post
    }
  }

  let floating_reset_times = Array::make(
    arguments.floating_reset_dates.length(),
    0.0,
  )
  let floating_pay_times = Array::make(
    arguments.floating_reset_dates.length(),
    0.0,
  )
  let floating_reset_time_is_in_past = Array::make(
    arguments.floating_reset_dates.length(),
    false,
  )
  for i in 0..<arguments.floating_reset_dates.length() {
    let reset_time = day_counter.year_fraction(
      reference_date,
      arguments.floating_reset_dates[i],
    )
    let pay_time = day_counter.year_fraction(
      reference_date,
      arguments.floating_pay_dates[i],
    )
    let reset_is_in_past = reset_time < 0.0 &&
      (pay_time > 0.0 || (include_today && pay_time == 0.0))
    floating_reset_times[i] = reset_time
    floating_pay_times[i] = pay_time
    floating_reset_time_is_in_past[i] = reset_is_in_past
    if reset_is_in_past {
      floating_adjustments[i] = @lattice.CouponAdjustment::Post
    }
  }

  {
    base: @lattice.DiscretizedAssetBase::new(),
    swap_type: arguments.swap_type,
    nominal: arguments.nominal,
    fixed_coupons: arguments.fixed_coupons.copy(),
    floating_accrual_times: arguments.floating_accrual_times.copy(),
    floating_spreads: arguments.floating_spreads.copy(),
    floating_coupons: arguments.floating_coupons.copy(),
    fixed_reset_times,
    fixed_pay_times,
    fixed_coupon_adjustments: fixed_adjustments,
    fixed_reset_time_is_in_past,
    floating_reset_times,
    floating_pay_times,
    floating_coupon_adjustments: floating_adjustments,
    floating_reset_time_is_in_past,
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwap with fn base(self) {
  self.base
}

///|
/// Resets lattice values to zero and applies cash flows due at the current time.
pub impl @lattice.DiscretizedAsset for DiscretizedSwap with fn reset(self, size) raise {
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=0.0),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
pub fn DiscretizedSwap::mandatory_times(
  self : DiscretizedSwap,
) -> Array[@base.Time] {
  let times = Array::new()
  for time in self.fixed_reset_times {
    if time >= 0.0 {
      times.push(time)
    }
  }
  for time in self.fixed_pay_times {
    if time >= 0.0 {
      times.push(time)
    }
  }
  for time in self.floating_reset_times {
    if time >= 0.0 {
      times.push(time)
    }
  }
  for time in self.floating_pay_times {
    if time >= 0.0 {
      times.push(time)
    }
  }
  times
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwap with fn mandatory_times(
  self,
) {
  self.mandatory_times()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwap with fn pre_adjust_values_impl(
  self,
) raise {
  for i in 0..<self.floating_reset_times.length() {
    let time = self.floating_reset_times[i]
    if self.floating_coupon_adjustments[i] == @lattice.CouponAdjustment::Pre &&
      time >= 0.0 &&
      self.base.is_on_time(time) {
      self.add_floating_coupon(i)
    }
  }
  for i in 0..<self.fixed_reset_times.length() {
    let time = self.fixed_reset_times[i]
    if self.fixed_coupon_adjustments[i] == @lattice.CouponAdjustment::Pre &&
      time >= 0.0 &&
      self.base.is_on_time(time) {
      self.add_fixed_coupon(i)
    }
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedSwap with fn post_adjust_values_impl(
  self,
) raise {
  for i in 0..<self.floating_reset_times.length() {
    let time = self.floating_reset_times[i]
    if self.floating_coupon_adjustments[i] == @lattice.CouponAdjustment::Post &&
      time >= 0.0 &&
      self.base.is_on_time(time) {
      self.add_floating_coupon(i)
    }
  }
  for i in 0..<self.fixed_reset_times.length() {
    let time = self.fixed_reset_times[i]
    if self.fixed_coupon_adjustments[i] == @lattice.CouponAdjustment::Post &&
      time >= 0.0 &&
      self.base.is_on_time(time) {
      self.add_fixed_coupon(i)
    }
  }

  for i in 0..<self.fixed_pay_times.length() {
    let time = self.fixed_pay_times[i]
    if self.fixed_reset_time_is_in_past[i] && self.base.is_on_time(time) {
      let coupon = self.fixed_coupons[i]
      let values = @lattice.DiscretizedAsset::values_mut(self)
      for j in 0..<values.length() {
        values[j] = match self.swap_type {
          Payer => values[j] - coupon
          Receiver => values[j] + coupon
        }
      }
    }
  }

  for i in 0..<self.floating_pay_times.length() {
    let time = self.floating_pay_times[i]
    if self.floating_reset_time_is_in_past[i] && self.base.is_on_time(time) {
      let coupon = self.floating_coupons[i]
      @base.ql_require(
        !@base.is_null(coupon),
        "current floating coupon not given",
      )
      let values = @lattice.DiscretizedAsset::values_mut(self)
      for j in 0..<values.length() {
        values[j] = match self.swap_type {
          Payer => values[j] + coupon
          Receiver => values[j] - coupon
        }
      }
    }
  }
}

///|
fn DiscretizedSwap::add_fixed_coupon(
  self : DiscretizedSwap,
  index : Int32,
) -> Unit raise {
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  let bond = @lattice.DiscretizedDiscountBond::new()
  @lattice.DiscretizedAsset::initialize(
    bond,
    lattice,
    self.fixed_pay_times[index],
  )
  @lattice.DiscretizedAsset::rollback(
    bond,
    @lattice.DiscretizedAsset::time(self),
  )
  let bond_values = @lattice.DiscretizedAsset::values(bond)
  let values = @lattice.DiscretizedAsset::values_mut(self)
  let fixed_coupon = self.fixed_coupons[index]
  for j in 0..<values.length() {
    let coupon = fixed_coupon * bond_values[j]
    values[j] = match self.swap_type {
      Payer => values[j] - coupon
      Receiver => values[j] + coupon
    }
  }
}

///|
fn DiscretizedSwap::add_floating_coupon(
  self : DiscretizedSwap,
  index : Int32,
) -> Unit raise {
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  let bond = @lattice.DiscretizedDiscountBond::new()
  @lattice.DiscretizedAsset::initialize(
    bond,
    lattice,
    self.floating_pay_times[index],
  )
  @lattice.DiscretizedAsset::rollback(
    bond,
    @lattice.DiscretizedAsset::time(self),
  )

  let nominal = self.nominal
  @base.ql_require(
    !@base.is_null(nominal),
    "non-constant nominals are not supported yet",
  )
  let bond_values = @lattice.DiscretizedAsset::values(bond)
  let values = @lattice.DiscretizedAsset::values_mut(self)
  let accrual_time = self.floating_accrual_times[index]
  let spread = self.floating_spreads[index]
  let accrued_spread = nominal * accrual_time * spread
  for j in 0..<values.length() {
    let discount = bond_values[j]
    let coupon = nominal * (1.0 - discount) + accrued_spread * discount
    values[j] = match self.swap_type {
      Payer => values[j] + coupon
      Receiver => values[j] - coupon
    }
  }
}
