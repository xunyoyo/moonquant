// Ported from QuantLib v1.44 ql/discretizedasset.hpp.
// Ported from QuantLib v1.44 ql/discretizedasset.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005, 2006 StatPro Italia srl

///|
/// Coupon payment ordering. Protected in C++, public for derived assets (K0016).
#derive(Eq)
pub(all) enum CouponAdjustment {
  Pre
  Post
}

///|
/// State shared by discretized assets. Time, values and adjustment times
/// correspond to protected C++ members (K0016).
pub struct DiscretizedAssetBase {
  priv mut time : @base.Time
  priv values : @linear_algebra.QlArray
  priv mut latest_pre_adjustment : @base.Time
  priv mut latest_post_adjustment : @base.Time
  priv mut lattice : &Lattice?
}

///|
pub fn DiscretizedAssetBase::new() -> DiscretizedAssetBase {
  {
    time: 0.0,
    values: @linear_algebra.QlArray::from_buffer([]),
    latest_pre_adjustment: @base.QL_MAX_REAL,
    latest_post_adjustment: @base.QL_MAX_REAL,
    lattice: None,
  }
}

///|
pub fn DiscretizedAssetBase::latest_pre_adjustment(
  self : DiscretizedAssetBase,
) -> @base.Time {
  self.latest_pre_adjustment
}

///|
pub fn DiscretizedAssetBase::set_latest_pre_adjustment(
  self : DiscretizedAssetBase,
  time : @base.Time,
) -> Unit {
  self.latest_pre_adjustment = time
}

///|
pub fn DiscretizedAssetBase::latest_post_adjustment(
  self : DiscretizedAssetBase,
) -> @base.Time {
  self.latest_post_adjustment
}

///|
pub fn DiscretizedAssetBase::set_latest_post_adjustment(
  self : DiscretizedAssetBase,
  time : @base.Time,
) -> Unit {
  self.latest_post_adjustment = time
}

///|
fn DiscretizedAssetBase::initialized_method(
  self : DiscretizedAssetBase,
) -> &Lattice raise @base.QlError {
  match self.lattice {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
}

///|
/// Checks whether `time` is on the lattice at the asset's current time.
/// Corresponds to protected `isOnTime` in C++.
pub fn DiscretizedAssetBase::is_on_time(
  self : DiscretizedAssetBase,
  time : @base.Time,
) -> Bool raise @base.QlError {
  let grid = self.initialized_method().time_grid()
  if grid.empty() {
    return @base.ql_fail("using inadequate time grid: no nodes")
  }
  @math.close_enough(grid[grid.index(time)], self.time)
}

///|
/// Asset protocol. Implementations provide reset, mandatory times and any
/// pre- or post-adjustment hooks. The adjustment entry points guard the hooks
/// so each runs once per adjustment time.
pub(open) trait DiscretizedAsset {
  fn base(Self) -> DiscretizedAssetBase
  fn publish_self(Self) -> Unit = _
  fn time(Self) -> @base.Time = _
  fn set_time(Self, @base.Time) -> Unit = _
  fn values(Self) -> @linear_algebra.QlArray = _
  fn values_mut(Self) -> @linear_algebra.QlArray = _
  fn set_values(Self, @linear_algebra.QlArray) -> Unit raise @base.QlError = _
  // C++ `method()`. MoonBit reserves `method`.
  fn method_(Self) -> &Lattice? = _
  fn initialize(Self, &Lattice, @base.Time) -> Unit raise = _
  fn rollback(Self, @base.Time) -> Unit raise = _
  fn partial_rollback(Self, @base.Time) -> Unit raise = _
  fn present_value(Self) -> @base.Real raise = _
  fn reset(Self, @base.Size) -> Unit raise
  fn pre_adjust_values(Self) -> Unit raise = _
  fn post_adjust_values(Self) -> Unit raise = _
  fn adjust_values(Self) -> Unit raise = _
  // Times are not required to be sorted.
  fn mandatory_times(Self) -> Array[@base.Time] raise @base.QlError
  // These two hooks are protected in C++ (K0016).
  fn pre_adjust_values_impl(Self) -> Unit raise = _
  fn post_adjust_values_impl(Self) -> Unit raise = _
}

///|
/// Default cross-package dispatch hook for discretized asset subtypes (D0357, K0056).
impl DiscretizedAsset with fn publish_self(_self) {
  ()
}

///|
impl DiscretizedAsset with fn time(self) {
  self.base().time
}

///|
impl DiscretizedAsset with fn set_time(self, time) {
  self.base().time = time
}

///|
/// Maps the C++ const overload to a snapshot (K0033).
impl DiscretizedAsset with fn values(self) {
  self.base().values.copy()
}

///|
/// Maps the C++ mutable overload to live storage, including across resets.
impl DiscretizedAsset with fn values_mut(self) {
  self.base().values
}

///|
impl DiscretizedAsset with fn set_values(self, values) {
  let target = self.base().values
  target.resize(values.length())
  for i in 0..<values.length() {
    target[i] = values[i]
  }
}

///|
impl DiscretizedAsset with fn method_(self) {
  self.base().lattice
}

///|
impl DiscretizedAsset with fn initialize(self, lattice, time) {
  self.base().lattice = Some(lattice)
  lattice.initialize(self, time)
}

///|
impl DiscretizedAsset with fn rollback(self, to) {
  self.base().initialized_method().rollback(self, to)
}

///|
impl DiscretizedAsset with fn partial_rollback(self, to) {
  self.base().initialized_method().partial_rollback(self, to)
}

///|
impl DiscretizedAsset with fn present_value(self) {
  self.base().initialized_method().present_value(self)
}

///|
impl DiscretizedAsset with fn pre_adjust_values(self) {
  let base = self.base()
  if !@math.close_enough(base.time, base.latest_pre_adjustment) {
    self.pre_adjust_values_impl()
    base.latest_pre_adjustment = base.time
  }
}

///|
impl DiscretizedAsset with fn post_adjust_values(self) {
  let base = self.base()
  if !@math.close_enough(base.time, base.latest_post_adjustment) {
    self.post_adjust_values_impl()
    base.latest_post_adjustment = base.time
  }
}

///|
impl DiscretizedAsset with fn adjust_values(self) {
  self.pre_adjust_values()
  self.post_adjust_values()
}

///|
impl DiscretizedAsset with fn pre_adjust_values_impl(_self) {
  ()
}

///|
impl DiscretizedAsset with fn post_adjust_values_impl(_self) {
  ()
}

///|
fn DiscretizedAssetBase::reset_values(
  self : DiscretizedAssetBase,
  size : @base.Size,
  fill : @base.Real,
) -> Unit raise @base.QlError {
  self.values.resize(size)
  for i in 0..<size {
    self.values[i] = fill
  }
}

///|
pub struct DiscretizedDiscountBond {
  priv base : DiscretizedAssetBase
}

///|
pub fn DiscretizedDiscountBond::new() -> DiscretizedDiscountBond {
  { base: DiscretizedAssetBase::new(), }
}

///|
pub impl DiscretizedAsset for DiscretizedDiscountBond with fn base(self) {
  self.base
}

///|
pub impl DiscretizedAsset for DiscretizedDiscountBond with fn reset(self, size) {
  self.base.reset_values(size, 1.0)
}

///|
pub impl DiscretizedAsset for DiscretizedDiscountBond with fn mandatory_times(
  _self,
) {
  []
}

///|
/// Option state can be embedded by derived assets that implement DiscretizedAsset.
pub struct DiscretizedOption {
  priv base : DiscretizedAssetBase
  priv mut underlying : &DiscretizedAsset
  priv mut exercise_type : @valuation.ExerciseType
  priv mut exercise_times : Array[@base.Time]
}

///|
pub fn DiscretizedOption::new(
  underlying : &DiscretizedAsset,
  exercise_type : @valuation.ExerciseType,
  exercise_times : ArrayView[@base.Time],
) -> DiscretizedOption {
  {
    base: DiscretizedAssetBase::new(),
    underlying,
    exercise_type,
    exercise_times: exercise_times.to_owned(),
  }
}

///|
/// Accesses the underlying asset. Corresponds to protected `underlying_` in C++.
pub fn DiscretizedOption::underlying(
  self : DiscretizedOption,
) -> &DiscretizedAsset {
  self.underlying
}

///|
pub fn DiscretizedOption::set_underlying(
  self : DiscretizedOption,
  underlying : &DiscretizedAsset,
) -> Unit {
  self.underlying = underlying
}

///|
/// Reads protected `exerciseType_` from C++.
pub fn DiscretizedOption::exercise_type(
  self : DiscretizedOption,
) -> @valuation.ExerciseType {
  self.exercise_type
}

///|
pub fn DiscretizedOption::set_exercise_type(
  self : DiscretizedOption,
  exercise_type : @valuation.ExerciseType,
) -> Unit {
  self.exercise_type = exercise_type
}

///|
/// Returns a snapshot of protected `exerciseTimes_` from C++ (K0033).
pub fn DiscretizedOption::exercise_times(
  self : DiscretizedOption,
) -> Array[@base.Time] {
  self.exercise_times.copy()
}

///|
pub fn DiscretizedOption::set_exercise_times(
  self : DiscretizedOption,
  exercise_times : ArrayView[@base.Time],
) -> Unit {
  self.exercise_times = exercise_times.to_owned()
}

///|
pub impl DiscretizedAsset for DiscretizedOption with fn base(self) {
  self.base
}

///|
pub impl DiscretizedAsset for DiscretizedOption with fn reset(self, size) {
  self.reset_values(size)
  DiscretizedAsset::adjust_values(self)
}

///|
/// Inherited reset logic for derived options. After resetting the values,
/// the derived asset can call `adjust_values` with its own adjustment hooks.
pub fn DiscretizedOption::reset_values(
  self : DiscretizedOption,
  size : @base.Size,
) -> Unit raise @base.QlError {
  let same_method = match (self.base.lattice, self.underlying.method_()) {
    (Some(option_method), Some(underlying_method)) =>
      physical_equal(option_method.identity(), underlying_method.identity())
    (None, None) => true
    _ => false
  }
  @base.ql_require(
    same_method, "option and underlying were initialized on different methods",
  )
  self.base.reset_values(size, 0.0)
}

///|
pub impl DiscretizedAsset for DiscretizedOption with fn mandatory_times(self) raise {
  let times = self.underlying.mandatory_times().copy()
  // As in QuantLib, append the entire suffix starting at the first nonnegative time.
  let start = for i in 0..<self.exercise_times.length() {
    if self.exercise_times[i] >= 0.0 {
      break i
    }
  } nobreak {
    self.exercise_times.length()
  }
  for i in start..<self.exercise_times.length() {
    times.push(self.exercise_times[i])
  }
  times
}

///|
/// Applies the exercise payoff at each node. Protected in C++ (K0016).
pub fn DiscretizedOption::apply_exercise_condition(
  self : DiscretizedOption,
) -> Unit raise @base.QlError {
  let values = self.base.values
  let underlying_values = self.underlying.base().values
  @base.ql_require(
    underlying_values.length() >= values.length(),
    "underlying has fewer values than the option",
  )
  for i in 0..<values.length() {
    let exercise_value = underlying_values[i]
    let continuation_value = values[i]
    values[i] = if exercise_value < continuation_value {
      continuation_value
    } else {
      exercise_value
    }
  }
}

///|
pub impl DiscretizedAsset for DiscretizedOption with fn post_adjust_values_impl(
  self,
) {
  // In backward time, exercise uses the underlying before its post-adjustment.
  self.underlying.partial_rollback(self.base.time)
  self.underlying.pre_adjust_values()
  match self.exercise_type {
    American => {
      let time = self.base.time
      @base.ql_require(
        !self.exercise_times.is_empty(),
        "American exercise requires a start time",
      )
      if time >= self.exercise_times[0] {
        @base.ql_require(
          self.exercise_times.length() >= 2,
          "American exercise requires an end time",
        )
        if time <= self.exercise_times[1] {
          self.apply_exercise_condition()
        }
      }
    }
    Bermudan | European =>
      for exercise_time in self.exercise_times {
        if exercise_time >= 0.0 && self.base.is_on_time(exercise_time) {
          self.apply_exercise_condition()
        }
      }
  }
  self.underlying.post_adjust_values()
}
