// Ported from QuantLib v1.44 ql/experimental/callablebonds/discretizedcallablefixedratebond.hpp.
// Ported from QuantLib v1.44 ql/experimental/callablebonds/discretizedcallablefixedratebond.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Allen Kuo
// Copyright (C) 2021, 2022 Ralf Konrad Eckel

///|
/// Lattice values for the redemption, coupons, and exercise of a callable bond.
pub struct DiscretizedCallableFixedRateBond {
  priv base : @lattice.DiscretizedAssetBase
  priv redemption : Double
  priv redemption_time : Double
  priv coupon_times : Array[Double]
  priv coupon_amounts : Array[Double]
  priv coupon_adjustments : Array[@lattice.CouponAdjustment]
  priv callability_times : Array[Double]
  priv adjusted_callability_prices : Array[Double]
  priv put_call_schedule : @rates_options.CallabilitySchedule
}

///|
/// Converts cash flow and exercise dates using the curve's reference date and day counter.
pub fn DiscretizedCallableFixedRateBond::new(
  arguments : CallableBondArguments,
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> Self raise @base.QlError {
  // QuantLib stores a value copy of the arguments. Keep the fields used here.
  let redemption = arguments.redemption
  let coupon_amounts = arguments.coupon_amounts.copy()
  let put_call_schedule = arguments.put_call_schedule.copy()
  let spread = arguments.spread
  let face_amount = arguments.face_amount
  let adjusted_callability_prices = arguments.callability_prices.copy()
  let day_counter = @curvebase.TermStructure::day_counter(term_structure.get())
  let reference_date = @curvebase.TermStructure::reference_date(
    term_structure.get(),
  )
  let redemption_time = day_counter.year_fraction(
    reference_date,
    arguments.redemption_date,
  )
  let coupon_adjustments = Array::make(
    arguments.coupon_dates.length(),
    @lattice.CouponAdjustment::Post,
  )
  let coupon_times = []
  for date in arguments.coupon_dates {
    coupon_times.push(day_counter.year_fraction(reference_date, date))
  }
  // A missing price would cause an out-of-bounds read in QuantLib (K0078).
  @base.ql_require(
    adjusted_callability_prices.length() >= arguments.callability_dates.length(),
    "callable bond has fewer callability prices than dates",
  )
  let callability_times = []
  for i, callability_date in arguments.callability_dates {
    let mut callability_time = day_counter.year_fraction(
      reference_date, callability_date,
    )
    for j, coupon_time in coupon_times {
      let coupon_date = arguments.coupon_dates[j]
      if callability_time <= coupon_time &&
        coupon_time <= callability_time + 1.0 / 52.0 &&
        callability_date < coupon_date {
        callability_time = coupon_time
        // In rollback order the later coupon is added before exercise.
        coupon_adjustments[j] = @lattice.CouponAdjustment::Pre
        let discount_to_call = callable_bond_discount_with_spread(
          term_structure, callability_date, spread,
        )
        let discount_to_coupon = callable_bond_discount_with_spread(
          term_structure, coupon_date, spread,
        )
        adjusted_callability_prices[i] *= discount_to_call / discount_to_coupon
        break
      }
    }
    adjusted_callability_prices[i] *= face_amount / 100.0
    callability_times.push(callability_time)
  }
  // Another exercise may have moved a coupon ahead of an exercise on its original date.
  for i, callability_date in arguments.callability_dates {
    for j, coupon_date in arguments.coupon_dates {
      if coupon_adjustments[j] == @lattice.CouponAdjustment::Pre &&
        callability_date == coupon_date {
        adjusted_callability_prices[i] += callable_bond_coupon_amount(
          arguments.coupon_amounts,
          j,
        )
      }
    }
  }
  {
    base: @lattice.DiscretizedAssetBase::new(),
    redemption,
    redemption_time,
    coupon_times,
    coupon_amounts,
    coupon_adjustments,
    callability_times,
    adjusted_callability_prices,
    put_call_schedule,
  }
}

///|
fn callable_bond_discount_with_spread(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
  date : @time.Date,
  spread : Double,
) -> Double raise @base.QlError {
  let time = @curvebase.TermStructure::time_from_reference(
    term_structure.get(),
    date,
  )
  let curve = term_structure.get()
  let zero_rate = curve
    .zero_rate_date(
      date,
      @curvebase.TermStructure::day_counter(curve),
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    )
    .rate()
  @math.exp(-(zero_rate + spread) * time)
}

///|
fn callable_bond_coupon_amount(
  amounts : Array[Double],
  i : Int32,
) -> Double raise @base.QlError {
  // Map an out-of-bounds coupon amount lookup to QlError (K0078).
  guard amounts.get(i) is Some(amount) else {
    @base.ql_fail("callable bond has no coupon amount at index \{i}")
  }
  amount
}

///|
/// Fills the nodes with the redemption amount and applies the current adjustments.
pub fn DiscretizedCallableFixedRateBond::reset(
  self : Self,
  size : Int32,
) -> Unit raise {
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=self.redemption),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
/// Returns nonnegative redemption, coupon, and exercise times in that order.
#alias(mandatoryTimes)
pub fn DiscretizedCallableFixedRateBond::mandatory_times(
  self : Self,
) -> Array[Double] {
  let times = []
  if self.redemption_time >= 0.0 {
    times.push(self.redemption_time)
  }
  for time in self.coupon_times {
    if time >= 0.0 {
      times.push(time)
    }
  }
  for time in self.callability_times {
    if time >= 0.0 {
      times.push(time)
    }
  }
  times
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCallableFixedRateBond with fn base(
  self,
) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCallableFixedRateBond with fn reset(
  self,
  size,
) {
  self.reset(size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCallableFixedRateBond with fn mandatory_times(
  self,
) {
  self.mandatory_times()
}

///|
// The adjustment hooks are protected in C++ (K0016).
pub impl @lattice.DiscretizedAsset for DiscretizedCallableFixedRateBond with fn pre_adjust_values_impl(
  self,
) {
  self.add_coupons(@lattice.CouponAdjustment::Pre)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCallableFixedRateBond with fn post_adjust_values_impl(
  self,
) {
  for i, time in self.callability_times {
    if time >= 0.0 && self.base.is_on_time(time) {
      self.apply_callability(i)
    }
  }
  self.add_coupons(@lattice.CouponAdjustment::Post)
}

///|
fn DiscretizedCallableFixedRateBond::add_coupons(
  self : Self,
  adjustment : @lattice.CouponAdjustment,
) -> Unit raise @base.QlError {
  let values = @lattice.DiscretizedAsset::values_mut(self)
  for i, time in self.coupon_times {
    if self.coupon_adjustments[i] == adjustment &&
      time >= 0.0 &&
      self.base.is_on_time(time) {
      values.add_scalar_assign(
        callable_bond_coupon_amount(self.coupon_amounts, i),
      )
    }
  }
}

///|
fn DiscretizedCallableFixedRateBond::apply_callability(
  self : Self,
  i : Int32,
) -> Unit raise @base.QlError {
  // QuantLib v1.44 applyCallability indexes the original schedule by position (K0078).
  // A missing entry would cause an out-of-bounds read in C++.
  guard self.put_call_schedule.get(i) is Some(event) else {
    @base.ql_fail("callable bond has no callability event at index \{i}")
  }
  let callability_type = event.type_()
  let price = self.adjusted_callability_prices[i]
  let values = @lattice.DiscretizedAsset::values_mut(self)
  match callability_type {
    Call =>
      for j in 0..<values.length() {
        let value = values[j]
        // Use the same comparison and tie order as std::min(price, value).
        values[j] = if value < price { value } else { price }
      }
    Put =>
      for j in 0..<values.length() {
        let value = values[j]
        values[j] = if value < price { price } else { value }
      }
  }
}
