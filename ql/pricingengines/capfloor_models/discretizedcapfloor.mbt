// Ported from QuantLib v1.44 ql/pricingengines/capfloor/discretizedcapfloor.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/capfloor/discretizedcapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
/// Cap/floor values and payment times on a lattice.
pub struct DiscretizedCapFloor {
  priv base : @lattice.DiscretizedAssetBase
  priv arguments : @capfloor.CapFloorArguments
  priv start_times : Array[Double]
  priv end_times : Array[Double]
}

///|
pub fn DiscretizedCapFloor::new(
  arguments : @capfloor.CapFloorArguments,
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
) -> DiscretizedCapFloor raise @base.QlError {
  let copied_arguments = copy_cap_floor_arguments(arguments)
  let start_times = Array::make(arguments.start_dates.length(), 0.0)
  for i in 0..<start_times.length() {
    start_times[i] = day_counter.year_fraction(
      reference_date,
      arguments.start_dates[i],
    )
  }
  let end_times = Array::make(arguments.end_dates.length(), 0.0)
  for i in 0..<end_times.length() {
    end_times[i] = day_counter.year_fraction(
      reference_date,
      arguments.end_dates[i],
    )
  }
  {
    base: @lattice.DiscretizedAssetBase::new(),
    arguments: copied_arguments,
    start_times,
    end_times,
  }
}

///|
fn copy_cap_floor_arguments(
  arguments : @capfloor.CapFloorArguments,
) -> @capfloor.CapFloorArguments {
  @capfloor.CapFloorArguments::{
    type_: arguments.type_,
    start_dates: arguments.start_dates.copy(),
    fixing_dates: arguments.fixing_dates.copy(),
    end_dates: arguments.end_dates.copy(),
    accrual_times: arguments.accrual_times.copy(),
    cap_rates: arguments.cap_rates.copy(),
    floor_rates: arguments.floor_rates.copy(),
    forwards: arguments.forwards.copy(),
    gearings: arguments.gearings.copy(),
    spreads: arguments.spreads.copy(),
    nominals: arguments.nominals.copy(),
    indexes: arguments.indexes.copy(),
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCapFloor with fn base(self) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCapFloor with fn reset(
  self,
  size,
) raise {
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=0.0),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
pub fn DiscretizedCapFloor::mandatoryTimes(
  self : DiscretizedCapFloor,
) -> Array[Double] {
  let times = self.start_times.copy()
  for time in self.end_times {
    times.push(time)
  }
  times
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCapFloor with fn mandatory_times(
  self,
) {
  self.mandatoryTimes()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCapFloor with fn pre_adjust_values_impl(
  self,
) raise {
  let type_ = match self.arguments.type_ {
    Some(type_) => type_
    None => @base.ql_fail("null cap/floor type")
  }
  let values = @lattice.DiscretizedAsset::values_mut(self)
  for i in 0..<self.start_times.length() {
    if self.base.is_on_time(self.start_times[i]) {
      let end = self.end_times[i]
      let tenor = self.arguments.accrual_times[i]
      let bond = @lattice.DiscretizedDiscountBond::new()
      let lattice = match @lattice.DiscretizedAsset::method_(self) {
        Some(lattice) => lattice
        None => @base.ql_fail("discretized asset has no lattice method")
      }
      @lattice.DiscretizedAsset::initialize(bond, lattice, end)
      @lattice.DiscretizedAsset::rollback(
        bond,
        @lattice.DiscretizedAsset::time(self),
      )
      let bond_values = @lattice.DiscretizedAsset::values(bond)
      let gearing = self.arguments.gearings[i]
      let nominal = self.arguments.nominals[i]
      if type_ == @capfloor.Cap || type_ == @capfloor.Collar {
        let accrual = 1.0 + self.arguments.cap_rates[i] * tenor
        let strike = 1.0 / accrual
        for j in 0..<values.length() {
          values[j] += nominal *
            accrual *
            gearing *
            (strike - bond_values[j]).max(0.0)
        }
      }
      if type_ == @capfloor.Floor || type_ == @capfloor.Collar {
        let accrual = 1.0 + self.arguments.floor_rates[i] * tenor
        let strike = 1.0 / accrual
        let mult = if type_ == @capfloor.Floor { 1.0 } else { -1.0 }
        for j in 0..<values.length() {
          values[j] += nominal *
            accrual *
            mult *
            gearing *
            (bond_values[j] - strike).max(0.0)
        }
      }
    }
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedCapFloor with fn post_adjust_values_impl(
  self,
) raise {
  let type_ = match self.arguments.type_ {
    Some(type_) => type_
    None => @base.ql_fail("null cap/floor type")
  }
  let values = @lattice.DiscretizedAsset::values_mut(self)
  for i in 0..<self.end_times.length() {
    if self.base.is_on_time(self.end_times[i]) && self.start_times[i] < 0.0 {
      let nominal = self.arguments.nominals[i]
      let accrual = self.arguments.accrual_times[i]
      let fixing = self.arguments.forwards[i]
      let gearing = self.arguments.gearings[i]
      if type_ == @capfloor.Cap || type_ == @capfloor.Collar {
        let caplet_rate = (fixing - self.arguments.cap_rates[i]).max(0.0)
        for j in 0..<values.length() {
          values[j] += caplet_rate * accrual * nominal * gearing
        }
      }
      if type_ == @capfloor.Floor || type_ == @capfloor.Collar {
        let floorlet_rate = (self.arguments.floor_rates[i] - fixing).max(0.0)
        let sign = if type_ == @capfloor.Floor { 1.0 } else { -1.0 }
        for j in 0..<values.length() {
          values[j] += sign * floorlet_rate * accrual * nominal * gearing
        }
      }
    }
  }
}
