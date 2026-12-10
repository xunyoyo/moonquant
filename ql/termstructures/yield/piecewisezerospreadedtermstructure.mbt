// Ported from QuantLib v1.44 ql/termstructures/yield/piecewisezerospreadedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Roland Lichters
// Copyright (C) 2006, 2008, 2014 StatPro Italia srl
// Copyright (C) 2010 Robert Philipp

///|
/// Applies an interpolated spread to the zero rates.
pub struct InterpolatedPiecewiseZeroSpreadedTermStructure {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv zero_base_ : ZeroYieldStructureBase
  priv spreads_ : PiecewiseSpreadInterpolation
  priv compounding_ : @curvebase.Compounding
  priv frequency_ : @time.Frequency
}

///|
pub type PiecewiseZeroSpreadedTermStructure = InterpolatedPiecewiseZeroSpreadedTermStructure

///|
pub fn InterpolatedPiecewiseZeroSpreadedTermStructure::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  spreads : Array[@observe.Handle[&@quotes.Quote]],
  dates : Array[@time.Date],
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.NoFrequency,
  interpolator~ : @interpolations.InterpolationFactory = @interpolations.InterpolationFactory::with_update_flag((
      times,
      values,
      update,
    ) => @interpolations.Linear::interpolate(times, values, update~),
  ),
) -> InterpolatedPiecewiseZeroSpreadedTermStructure raise @base.QlError {
  let (derived_base, zero_base) = new_derived_zero_curve(original_curve)
  let spreads_ = PiecewiseSpreadInterpolation::new(
    derived_base, spreads, dates, interpolator,
  )
  let curve = {
    derived_base_: derived_base,
    zero_base_: zero_base,
    spreads_,
    compounding_: compounding,
    frequency_: frequency,
  }
  if !original_curve.empty() {
    spreads_.refresh(curve)
  }
  curve
}

///|
/// Compatibility constructor for the deprecated QuantLib overload.
/// The curve takes its day counter from the original curve.
pub fn InterpolatedPiecewiseZeroSpreadedTermStructure::with_day_counter(
  original_curve : @observe.Handle[&YieldTermStructure],
  spreads : Array[@observe.Handle[&@quotes.Quote]],
  dates : Array[@time.Date],
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  _day_counter : @time.DayCounter,
  interpolator~ : @interpolations.InterpolationFactory = @interpolations.InterpolationFactory::with_update_flag((
      times,
      values,
      update,
    ) => @interpolations.Linear::interpolate(times, values, update~),
  ),
) -> InterpolatedPiecewiseZeroSpreadedTermStructure raise @base.QlError {
  InterpolatedPiecewiseZeroSpreadedTermStructure::new(
    original_curve,
    spreads,
    dates,
    compounding~,
    frequency~,
    interpolator~,
  )
}

///|
pub fn InterpolatedPiecewiseZeroSpreadedTermStructure::max_date_checked(
  self : InterpolatedPiecewiseZeroSpreadedTermStructure,
) -> @time.Date raise @base.QlError {
  bounded_derived_max_date(
    self,
    self.spreads_.dates[self.spreads_.dates.length() - 1],
  )
}

///|
pub fn InterpolatedPiecewiseZeroSpreadedTermStructure::day_counter_checked(
  self : InterpolatedPiecewiseZeroSpreadedTermStructure,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
pub fn InterpolatedPiecewiseZeroSpreadedTermStructure::calendar_checked(
  self : InterpolatedPiecewiseZeroSpreadedTermStructure,
) -> @time.Calendar raise @base.QlError {
  relative_calendar_checked(self)
}

///|
pub impl YieldTermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn zero_yield_impl(
  self,
  time,
) raise {
  self.spreads_.refresh(self)
  let spread = self.spreads_.spread(time)
  let original = self.derived_base_.original_curve().get()
  let zero_rate = YieldTermStructure::zero_rate(
    original,
    time,
    self.compounding_,
    frequency=self.frequency_,
    extrapolate=true,
  )
  spread_zero_rate(zero_rate, spread, time)
}

///|
pub impl @observe.Observable for InterpolatedPiecewiseZeroSpreadedTermStructure with fn node(
  self,
) {
  self.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn base(
  self,
) {
  self.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn max_date(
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
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn calendar(
  self,
) {
  relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn reference_date(
  self,
) raise {
  relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn settlement_days(
  self,
) raise {
  relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn yield_base(
  self,
) {
  self.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn update(
  self,
) {
  self.spreads_.revision = None
  self.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn derived_base(
  self,
) {
  self.derived_base_
}

///|
pub impl DerivedYieldTermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self)
}

///|
pub impl RelativeDerivedYieldTermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure

///|
pub impl ZeroYieldStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn zero_base(
  self,
) {
  self.zero_base_
}

///|
pub impl @curvebase.TermStructure for InterpolatedPiecewiseZeroSpreadedTermStructure with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
