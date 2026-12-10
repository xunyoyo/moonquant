// Ported from QuantLib v1.44 ql/termstructures/yield/spreaddiscountcurve.hpp.

///|
/// Protected state used by QuantLib's bootstrapped spread discount curves.
pub struct InterpolatedSpreadDiscountCurveBase {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv curve_ : @termstructures.InterpolatedCurveBase
  priv mut dates_ : Array[@time.Date]
  priv mut previous_day_counter_ : @time.DayCounter
}

///|
/// Applies interpolated discount-factor spreads multiplicatively to a base curve.
pub struct InterpolatedSpreadDiscountCurve {
  priv base_ : InterpolatedSpreadDiscountCurveBase
}

///|
pub type SpreadDiscountCurve = InterpolatedSpreadDiscountCurve

///|
fn spread_discount_factory() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((times, data, update) => {
    @interpolations.LogLinear::interpolate(times, data, update~)
  })
}

///|
/// Creates the state corresponding to the protected C++ constructor.
pub fn InterpolatedSpreadDiscountCurveBase::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedSpreadDiscountCurveBase raise @base.QlError {
  {
    derived_base_: DerivedYieldTermStructureBase::create(
      original_curve,
      YieldTermStructureBase::new(),
    ),
    curve_: @termstructures.InterpolatedCurveBase::empty(interpolator),
    dates_: [],
    previous_day_counter_: @time.DayCounter::new(),
  }
}

///|
pub fn InterpolatedSpreadDiscountCurveBase::derived_base(
  self : InterpolatedSpreadDiscountCurveBase,
) -> DerivedYieldTermStructureBase {
  self.derived_base_
}

///|
/// Returns the shared yield-structure state for bootstrapped spread curves.
pub fn InterpolatedSpreadDiscountCurveBase::yield_base(
  self : InterpolatedSpreadDiscountCurveBase,
) -> YieldTermStructureBase {
  // Notification-time extrapolation sampling follows the pull-based model (K0046).
  self.derived_base_.sync_extrapolation()
  self.derived_base_.yield_base_
}

///|
/// Returns the protected interpolation state for bootstrapping.
pub fn InterpolatedSpreadDiscountCurveBase::curve_base(
  self : InterpolatedSpreadDiscountCurveBase,
) -> @termstructures.InterpolatedCurveBase {
  self.curve_
}

///|
/// Replaces the protected date grid.
pub fn InterpolatedSpreadDiscountCurveBase::set_dates(
  self : InterpolatedSpreadDiscountCurveBase,
  dates : Array[@time.Date],
) -> Unit {
  self.dates_ = dates.copy()
  self.previous_day_counter_ = @time.DayCounter::new()
}

///|
/// Returns a copy of the protected date grid.
pub fn InterpolatedSpreadDiscountCurveBase::dates(
  self : InterpolatedSpreadDiscountCurveBase,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
pub fn InterpolatedSpreadDiscountCurve::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  dates : Array[@time.Date],
  discounts : Array[Double],
  interpolator? : @interpolations.InterpolationFactory,
) -> InterpolatedSpreadDiscountCurve raise @base.QlError {
  let base = InterpolatedSpreadDiscountCurveBase::new(
    original_curve,
    interpolator.unwrap_or(spread_discount_factory()),
  )
  let minimum = if interpolator is None {
    @interpolations.LOG_LINEAR_REQUIRED_POINTS
  } else {
    1
  }
  @base.ql_require(dates.length() >= minimum, "not enough input dates given")
  @base.ql_require(
    discounts.length() == dates.length(),
    "dates/data count mismatch",
  )
  @base.ql_require(
    discounts[0] == 1.0,
    "the first discount must be == 1.0 to flag the corresponding date as reference date",
  )
  for i in 1..<discounts.length() {
    @base.ql_require(discounts[i] > 0.0, "negative discount")
  }
  base.set_dates(dates)
  base.curve_.set_times(Array::make(dates.length(), 0.0))
  base.curve_.set_data(discounts)
  base.curve_.setup_interpolation()
  base.refresh()
  { base_: base, }
}

///|
fn InterpolatedSpreadDiscountCurveBase::refresh(
  self : InterpolatedSpreadDiscountCurveBase,
) -> Unit raise @base.QlError {
  let original_curve = self.derived_base_.original_curve()
  if original_curve.empty() || self.dates_.is_empty() {
    return
  }
  // Notifications refresh this state on demand (K0046).
  let original = original_curve.get()
  let reference_date = @curvebase.TermStructure::reference_date(original)
  @base.ql_require(
    self.dates_[0] == reference_date,
    "the first date should be the same as in the original curve",
  )
  let day_counter = @curvebase.TermStructure::day_counter(original)
  if self.previous_day_counter_.not_equal(day_counter) {
    self.previous_day_counter_ = @time.DayCounter::new()
    self.curve_.setup_times(self.dates_, self.dates_[0], day_counter)
    self.curve_.interpolation().update()
    self.previous_day_counter_ = day_counter
  }
}

///|
pub fn InterpolatedSpreadDiscountCurveBase::max_date_checked(
  self : InterpolatedSpreadDiscountCurveBase,
) -> @time.Date raise @base.QlError {
  let override_date = self.curve_.max_date()
  let spread_max = if @base.is_null(override_date) {
    @base.ql_require(!self.dates_.is_empty(), "not enough input dates given")
    self.dates_[self.dates_.length() - 1]
  } else {
    override_date
  }
  let original_max = @curvebase.TermStructure::max_date(
    self.derived_base_.original_curve().get(),
  )
  if original_max < spread_max {
    original_max
  } else {
    spread_max
  }
}

///|
pub fn InterpolatedSpreadDiscountCurve::max_date_checked(
  self : InterpolatedSpreadDiscountCurve,
) -> @time.Date raise @base.QlError {
  self.base_.max_date_checked()
}

///|
pub fn InterpolatedSpreadDiscountCurve::day_counter_checked(
  self : InterpolatedSpreadDiscountCurve,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
pub fn InterpolatedSpreadDiscountCurve::calendar_checked(
  self : InterpolatedSpreadDiscountCurve,
) -> @time.Calendar raise @base.QlError {
  relative_calendar_checked(self)
}

///|
pub fn InterpolatedSpreadDiscountCurve::base_curve(
  self : InterpolatedSpreadDiscountCurve,
) -> @observe.Handle[&YieldTermStructure] {
  self.base_.derived_base_.original_curve()
}

///|
/// Returns a snapshot of the current grid (K0033).
pub fn InterpolatedSpreadDiscountCurve::times(
  self : InterpolatedSpreadDiscountCurve,
) -> Array[Double] raise @base.QlError {
  self.base_.refresh()
  self.base_.curve_.times().copy()
}

///|
/// Returns a snapshot of the dates (K0033).
pub fn InterpolatedSpreadDiscountCurve::dates(
  self : InterpolatedSpreadDiscountCurve,
) -> Array[@time.Date] {
  self.base_.dates()
}

///|
/// Returns a snapshot of the discount-factor spreads (K0033).
pub fn InterpolatedSpreadDiscountCurve::data(
  self : InterpolatedSpreadDiscountCurve,
) -> Array[Double] {
  self.base_.curve_.data().copy()
}

///|
pub fn InterpolatedSpreadDiscountCurve::nodes(
  self : InterpolatedSpreadDiscountCurve,
) -> Array[(@time.Date, Double)] {
  let data = self.base_.curve_.data()
  self.base_.dates_.mapi((i, date) => (date, data[i]))
}

///|
fn InterpolatedSpreadDiscountCurveBase::calc_spread(
  self : InterpolatedSpreadDiscountCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  let times = self.curve_.times()
  @base.ql_require(!times.is_empty(), "not enough input dates given")
  let last = times.length() - 1
  let last_time = times[last]
  let interpolation = self.curve_.interpolation()
  if time <= last_time {
    return interpolation.call(time, allow_extrapolation=true)
  }
  let last_discount = self.curve_.data()[last]
  let instantaneous_forward = -interpolation.derivative(last_time) /
    last_discount
  last_discount * @math.exp(-instantaneous_forward * (time - last_time))
}

///|
/// Calculates the discount from the underlying curve and the spread grid.
/// C++ exposes this implementation to subclasses.
pub fn InterpolatedSpreadDiscountCurveBase::discount_impl(
  self : InterpolatedSpreadDiscountCurveBase,
  time : Double,
) -> Double raise @base.QlError {
  let original = self.derived_base_.original_curve().get()
  YieldTermStructure::discount_time(original, time) * self.calc_spread(time)
}

///|
pub impl YieldTermStructure for InterpolatedSpreadDiscountCurve with fn discount_impl(
  self,
  time,
) raise {
  self.base_.refresh()
  self.base_.discount_impl(time)
}

///|
pub impl @observe.Observable for InterpolatedSpreadDiscountCurve with fn node(
  self,
) {
  self.base_.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn base(
  self,
) {
  self.base_.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ =>
      earlier_curve_date(
        self.base_.derived_base_.max_date_fallback_,
        self.base_.dates_[self.base_.dates_.length() - 1],
      )
  }
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn calendar(
  self,
) {
  relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn reference_date(
  self,
) raise {
  relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn settlement_days(
  self,
) raise {
  relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedSpreadDiscountCurve with fn yield_base(
  self,
) {
  self.base_.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for InterpolatedSpreadDiscountCurve with fn update(
  self,
) {
  self.base_.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for InterpolatedSpreadDiscountCurve with fn derived_base(
  self,
) {
  self.base_.derived_base_
}

///|
pub impl RelativeDerivedYieldTermStructure for InterpolatedSpreadDiscountCurve

///|
pub impl DerivedYieldTermStructure for InterpolatedSpreadDiscountCurve with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedSpreadDiscountCurve with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
