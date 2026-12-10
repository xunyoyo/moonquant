// Ported from QuantLib v1.44 ql/termstructures/yield/piecewiseforwardspreadedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Roland Lichters
// Copyright (C) 2006, 2008, 2014 StatPro Italia srl
// Copyright (C) 2010 Robert Philipp

///|
/// Applies an interpolated spread to the instantaneous forward rates.
pub struct InterpolatedPiecewiseForwardSpreadedTermStructure {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv zero_base_ : ZeroYieldStructureBase
  priv spreads_ : PiecewiseSpreadInterpolation
}

///|
priv struct PiecewiseSpreadInterpolation {
  dates : Array[@time.Date]
  spreads : Array[@observe.Handle[&@quotes.Quote]]
  times : Array[Double]
  values : Array[Double]
  interpolation : @interpolations.Interpolation
  mut revision : UInt64?
}

///|
fn PiecewiseSpreadInterpolation::new(
  derived_base : DerivedYieldTermStructureBase,
  spreads : Array[@observe.Handle[&@quotes.Quote]],
  dates : Array[@time.Date],
  interpolator : @interpolations.InterpolationFactory,
) -> PiecewiseSpreadInterpolation raise @base.QlError {
  @base.ql_require(!spreads.is_empty(), "no spreads given")
  @base.ql_require(
    spreads.length() == dates.length(),
    "spread and date vector have different sizes",
  )
  for spread in spreads {
    derived_base.observe_quote(spread)
  }
  let times = Array::make(dates.length(), 0.0)
  let values = Array::make(dates.length(), 0.0)
  let interpolation = @interpolations.interpolate_without_update(
    interpolator, times, values,
  )
  {
    dates: dates.copy(),
    spreads: spreads.copy(),
    times,
    values,
    interpolation,
    revision: None,
  }
}

///|
fn PiecewiseSpreadInterpolation::refresh(
  self : PiecewiseSpreadInterpolation,
  curve : &RelativeDerivedYieldTermStructure,
) -> Unit raise @base.QlError {
  // Pull changes to the original curve and quote handles together (K0046).
  let revision = @observe.Observable::node(curve).verify()
  if self.revision == Some(revision) {
    return
  }
  let base = DerivedYieldTermStructure::derived_base(curve)
  ignore(base.original_curve().get())
  for index, date in self.dates {
    self.times[index] = @curvebase.TermStructure::time_from_reference(
      curve, date,
    )
    self.values[index] = @quotes.Quote::value(self.spreads[index].get())
  }
  self.interpolation.update()
  self.revision = Some(revision)
}

///|
fn PiecewiseSpreadInterpolation::spread(
  self : PiecewiseSpreadInterpolation,
  time : Double,
) -> Double raise @base.QlError {
  let last = self.times.length() - 1
  if time <= self.times[0] {
    self.values[0]
  } else if time >= self.times[last] {
    self.values[last]
  } else {
    self.interpolation.call(time, allow_extrapolation=true)
  }
}

///|
fn bounded_derived_max_date(
  curve : &DerivedYieldTermStructure,
  last_date : @time.Date,
) -> @time.Date raise @base.QlError {
  earlier_curve_date(max_date_checked(curve), last_date)
}

///|
fn earlier_curve_date(first : @time.Date, second : @time.Date) -> @time.Date {
  if first < second {
    first
  } else {
    second
  }
}

///|
pub fn InterpolatedPiecewiseForwardSpreadedTermStructure::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  spreads : Array[@observe.Handle[&@quotes.Quote]],
  dates : Array[@time.Date],
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedPiecewiseForwardSpreadedTermStructure raise @base.QlError {
  let (derived_base, zero_base) = new_derived_zero_curve(original_curve)
  let spreads_ = PiecewiseSpreadInterpolation::new(
    derived_base, spreads, dates, interpolator,
  )
  let curve = { derived_base_: derived_base, zero_base_: zero_base, spreads_, }
  if !original_curve.empty() {
    spreads_.refresh(curve)
  }
  curve
}

///|
/// Compatibility constructor for the deprecated QuantLib overload.
/// The curve takes its day counter from the original curve.
pub fn InterpolatedPiecewiseForwardSpreadedTermStructure::with_day_counter(
  original_curve : @observe.Handle[&YieldTermStructure],
  spreads : Array[@observe.Handle[&@quotes.Quote]],
  dates : Array[@time.Date],
  _day_counter : @time.DayCounter,
  interpolator : @interpolations.InterpolationFactory,
) -> InterpolatedPiecewiseForwardSpreadedTermStructure raise @base.QlError {
  InterpolatedPiecewiseForwardSpreadedTermStructure::new(
    original_curve, spreads, dates, interpolator,
  )
}

///|
pub fn InterpolatedPiecewiseForwardSpreadedTermStructure::max_date_checked(
  self : InterpolatedPiecewiseForwardSpreadedTermStructure,
) -> @time.Date raise @base.QlError {
  bounded_derived_max_date(
    self,
    self.spreads_.dates[self.spreads_.dates.length() - 1],
  )
}

///|
pub fn InterpolatedPiecewiseForwardSpreadedTermStructure::day_counter_checked(
  self : InterpolatedPiecewiseForwardSpreadedTermStructure,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
pub fn InterpolatedPiecewiseForwardSpreadedTermStructure::calendar_checked(
  self : InterpolatedPiecewiseForwardSpreadedTermStructure,
) -> @time.Calendar raise @base.QlError {
  relative_calendar_checked(self)
}

///|
fn PiecewiseSpreadInterpolation::average_spread(
  self : PiecewiseSpreadInterpolation,
  time : Double,
) -> Double raise @base.QlError {
  if time == 0.0 {
    return self.spread(0.0)
  }
  let last = self.times.length() - 1
  let last_time = self.times[last]
  let integral = if time <= last_time {
    self.interpolation.primitive(time, allow_extrapolation=true)
  } else {
    self.interpolation.primitive(last_time, allow_extrapolation=true) +
    self.values[last] * (time - last_time)
  }
  integral / time
}

///|
pub impl YieldTermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn zero_yield_impl(
  self,
  time,
) raise {
  self.spreads_.refresh(self)
  let spread = self.spreads_.average_spread(time)
  let original = self.derived_base_.original_curve().get()
  let zero_rate = YieldTermStructure::zero_rate(
    original,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  )
  zero_rate.rate() + spread
}

///|
pub impl @observe.Observable for InterpolatedPiecewiseForwardSpreadedTermStructure with fn node(
  self,
) {
  self.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn base(
  self,
) {
  self.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ =>
      earlier_curve_date(
        self.derived_base_.max_date_fallback_,
        self.spreads_.dates[self.spreads_.dates.length() - 1],
      )
  }
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn calendar(
  self,
) {
  relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn reference_date(
  self,
) raise {
  relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn settlement_days(
  self,
) raise {
  relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn yield_base(
  self,
) {
  self.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn update(
  self,
) {
  self.spreads_.revision = None
  self.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn derived_base(
  self,
) {
  self.derived_base_
}

///|
pub impl DerivedYieldTermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self)
}

///|
pub impl RelativeDerivedYieldTermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure

///|
pub impl ZeroYieldStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn zero_base(
  self,
) {
  self.zero_base_
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseForwardSpreadedTermStructure with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
