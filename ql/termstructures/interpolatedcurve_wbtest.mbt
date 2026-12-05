///|
fn linear_curve_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::without_update_flag(fn(
    x,
    y,
  ) raise @base.QlError {
    @interpolations.LinearInterpolation::new(x, y)
  })
}

///|
test "curve setup initializes interpolation slopes and copy does too" {
  let curve = InterpolatedCurveBase::new(
    [0.0, 1.0],
    [0.02, 0.04],
    linear_curve_factory(),
  )
  curve.setup_interpolation()
  assert_eq(curve.interpolation().call(0.5), 0.03)

  let copy = curve.copy()
  assert_eq(copy.interpolation().call(0.5), 0.03)
}

///|
test "curve setup preserves the factory interpolation calibration count" {
  let updates = [0]
  let factory = @interpolations.InterpolationFactory::without_update_flag(fn(
    x,
    y,
  ) raise @base.QlError {
    let inner = @interpolations.LinearInterpolation::new(x, y, update=false)
    let implementation : &@interpolations.InterpolationImpl = CountingInterpolationImpl::{
      inner,
      x: x.copy(),
      y: y.copy(),
      updates,
    }
    let interpolation = @interpolations.Interpolation::new(
      implementation=Some(implementation),
    )
    interpolation.update()
    interpolation
  })
  let curve = InterpolatedCurveBase::new([0.0, 1.0], [0.02, 0.04], factory)
  curve.setup_interpolation()
  assert_eq(updates[0], 1)
  assert_eq(curve.interpolation().call(0.5), 0.03)

  let copy = curve.copy()
  assert_eq(updates[0], 2)
  let target = InterpolatedCurveBase::empty(factory)
  target.assign_from(curve)
  assert_eq(updates[0], 3)
  assert_eq(copy.interpolation().call(0.5), 0.03)
  assert_eq(target.interpolation().call(0.5), 0.03)
}

///|
test "curve constructors copy input arrays" {
  let times = [0.0, 1.0]
  let values = [0.02, 0.04]
  let first = InterpolatedCurveBase::new(times, values, linear_curve_factory())
  let second = InterpolatedCurveBase::new(times, values, linear_curve_factory())
  first.times()[1] = 2.0
  first.data()[1] = 0.06
  assert_eq(second.times()[1], 1.0)
  assert_eq(second.data()[1], 0.04)
}

///|
test "same-sized setup times preserves interpolation sample storage" {
  let curve = InterpolatedCurveBase::new(
    [0.0, 1.0],
    [0.02, 0.04],
    linear_curve_factory(),
  )
  curve.setup_interpolation()
  let day_counter_impl : &@time.DayCounterImpl = Actual365(())
  let day_counter = @time.DayCounter::new(implementation=Some(day_counter_impl))
  curve.setup_times(
    [@time.Date::new(2025, 1, 1), @time.Date::new(2026, 1, 1)],
    @time.Date::new(2025, 1, 1),
    day_counter,
  )
  curve.interpolation().update()
  curve.setup_times(
    [@time.Date::new(2025, 1, 1), @time.Date::new(2026, 1, 1)],
    @time.Date::new(2024, 1, 1),
    day_counter,
  )
  curve.interpolation().update()
  assert_eq(curve.interpolation().x_values()[0], 366.0 / 365.0)
}

///|
struct Actual365(Unit)

///|
struct CountingInterpolationImpl {
  inner : @interpolations.Interpolation
  x : Array[Double]
  y : Array[Double]
  updates : Array[Int32]
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn update(
  self,
) raise @base.QlError {
  self.updates[0] += 1
  self.inner.update()
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn x_min(
  self,
) {
  self.x[0]
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn x_max(
  self,
) {
  self.x[self.x.length() - 1]
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn x_values(
  self,
) {
  self.x.copy()
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn y_values(
  self,
) {
  self.y.copy()
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn is_in_range(
  self,
  x,
) {
  (x >= self.x[0] && x <= self.x[self.x.length() - 1]) ||
  @math.close(x, self.x[0]) ||
  @math.close(x, self.x[self.x.length() - 1])
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn value(
  self,
  x,
) raise @base.QlError {
  self.inner.call(x, allow_extrapolation=true)
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn primitive(
  self,
  x,
) raise @base.QlError {
  self.inner.primitive(x, allow_extrapolation=true)
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn derivative(
  self,
  x,
) raise @base.QlError {
  self.inner.derivative(x, allow_extrapolation=true)
}

///|
pub impl @interpolations.InterpolationImpl for CountingInterpolationImpl with fn second_derivative(
  self,
  x,
) raise @base.QlError {
  self.inner.second_derivative(x, allow_extrapolation=true)
}

///|
pub impl @time.DayCounterImpl for Actual365 with fn name(_self) {
  "Actual/365 Fixed"
}

///|
pub impl @time.DayCounterImpl for Actual365 with fn day_count(_self, start, end) {
  end.days_since(start)
}

///|
pub impl @time.DayCounterImpl for Actual365 with fn year_fraction(
  self,
  start,
  end,
  _reference_period_start,
  _reference_period_end,
) {
  @time.DayCounterImpl::day_count(self, start, end).to_double() / 365.0
}

///|
test "curve assignment copies nodes and factory while retaining target max date" {
  let target = InterpolatedCurveBase::new(
    [0.0, 1.0],
    [0.0, 1.0],
    linear_curve_factory(),
  )
  let source_factory = @interpolations.InterpolationFactory::without_update_flag(fn(
      x,
      y,
    ) raise @base.QlError {
      @interpolations.BackwardFlatInterpolation::new(x, y)
    },
  )
  let source = InterpolatedCurveBase::new(
    [0.0, 1.0],
    [0.02, 0.04],
    source_factory,
  )
  let target_max_date = @time.Date::new(2030, 1, 1)
  target.set_max_date(target_max_date)
  target.assign_from(source)
  assert_eq(target.interpolation().call(0.5), 0.04)
  assert_eq(target.max_date(), target_max_date)
}

///|
test "curve protected setters replace interpolation and factory" {
  let curve = InterpolatedCurveBase::new(
    [0.0, 1.0],
    [0.02, 0.04],
    linear_curve_factory(),
  )
  let fallback = @interpolations.BackwardFlatInterpolation::new([0.0], [0.02])
  curve.set_interpolation(fallback)
  assert_eq(curve.interpolation().call(0.0), 0.02)
  curve.set_interpolator(linear_curve_factory())
  curve.setup_interpolation()
  assert_eq(curve.interpolation().call(0.5), 0.03)
}

///|

///|
test "curve set interpolation copies its extrapolation flag" {
  let shared = @interpolations.LinearInterpolation::new([0.0, 1.0], [0.02, 0.04])
  let first = InterpolatedCurveBase::empty(linear_curve_factory())
  let second = InterpolatedCurveBase::empty(linear_curve_factory())
  first.set_interpolation(shared)
  second.set_interpolation(shared)

  first.interpolation().enable_extrapolation()
  assert_eq(first.interpolation().call(1.5), 0.05)
  let second_result = Some(second.interpolation().call(1.5)) catch { _ => None }
  assert_true(second_result is None)
}
