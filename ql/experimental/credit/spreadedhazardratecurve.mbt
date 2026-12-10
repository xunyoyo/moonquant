// Ported from QuantLib v1.44 ql/experimental/credit/spreadedhazardratecurve.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Roland Lichters

///|
priv struct HazardCurveMetadata {
  max_date : @time.Date
  day_counter : @time.DayCounter
  calendar : @time.Calendar
}

///|
// Pure trait accessors fall back to the construction snapshot on reset (K0054).
fn hazard_curve_metadata(
  original_curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
) -> HazardCurveMetadata {
  let curve = original_curve.get() catch {
    _ =>
      return {
        max_date: @time.Date::max_date(),
        day_counter: @time.DayCounter::new(),
        calendar: @time.Calendar::new(),
      }
  }
  {
    max_date: @curvebase.TermStructure::max_date(curve),
    day_counter: @curvebase.TermStructure::day_counter(curve),
    calendar: @curvebase.TermStructure::calendar(curve),
  }
}

///|
pub struct SpreadedHazardRateCurve {
  priv base_ : @credit_ts.HazardRateStructureBase
  priv original_curve_ : @observe.Handle[
    &@credit_ts.DefaultProbabilityTermStructure,
  ]
  priv spread_ : @observe.Handle[&@quotes.Quote]
  priv metadata_ : HazardCurveMetadata
}

///|
pub fn SpreadedHazardRateCurve::new(
  original_curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure],
  spread : @observe.Handle[&@quotes.Quote],
) -> SpreadedHazardRateCurve raise @base.QlError {
  let base_ = @credit_ts.HazardRateStructureBase::new()
  let curve : SpreadedHazardRateCurve = {
    base_,
    original_curve_: original_curve,
    spread_: spread,
    metadata_: hazard_curve_metadata(original_curve),
  }
  let node = curve.base_.default_base().term_structure().node
  node.register_with(@observe.Observable::node(curve.original_curve_))
  node.register_with(@observe.Observable::node(curve.spread_))
  curve
}

///|
pub fn SpreadedHazardRateCurve::day_counter_checked(
  self : SpreadedHazardRateCurve,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.original_curve_.get())
}

///|
pub fn SpreadedHazardRateCurve::calendar_checked(
  self : SpreadedHazardRateCurve,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.original_curve_.get())
}

///|
pub fn SpreadedHazardRateCurve::reference_date_checked(
  self : SpreadedHazardRateCurve,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.original_curve_.get())
}

///|
pub fn SpreadedHazardRateCurve::max_date_checked(
  self : SpreadedHazardRateCurve,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.original_curve_.get())
}

///|
pub fn SpreadedHazardRateCurve::max_time_checked(
  self : SpreadedHazardRateCurve,
) -> Double raise @base.QlError {
  @curvebase.TermStructure::max_time(self.original_curve_.get())
}

///|
pub impl @observe.Observable for SpreadedHazardRateCurve with fn node(self) {
  self.base_.default_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn base(self) {
  self.base_.default_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn publish_self(
  self,
) {
  @credit_ts.publish_default_probability_term_structure(self)
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ => self.metadata_.max_date
  }
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn day_counter(
  self,
) {
  self.day_counter_checked() catch {
    _ => self.metadata_.day_counter
  }
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn calendar(
  self,
) {
  self.calendar_checked() catch {
    _ => self.metadata_.calendar
  }
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn reference_date(
  self,
) raise @base.QlError {
  self.reference_date_checked()
}

///|
pub impl @curvebase.TermStructure for SpreadedHazardRateCurve with fn max_time(
  self,
) raise @base.QlError {
  self.max_time_checked()
}

///|
pub impl @credit_ts.HazardRateStructure for SpreadedHazardRateCurve with fn hazard_rate_base(
  self,
) {
  self.base_
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for SpreadedHazardRateCurve with fn default_base(
  self,
) {
  self.base_.default_base()
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for SpreadedHazardRateCurve with fn hazard_rate_impl(
  self,
  time,
) raise @base.QlError {
  let original = self.original_curve_.get()
  @credit_ts.DefaultProbabilityTermStructure::hazard_rate_time(
    original,
    time,
    extrapolate=true,
  ) +
  @quotes.Quote::value(self.spread_.get())
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for SpreadedHazardRateCurve with fn survival_probability_impl(
  self,
  time,
) raise @base.QlError {
  @credit_ts.HazardRateStructure::integrated_survival_probability(self, time)
}

///|
pub impl @credit_ts.DefaultProbabilityTermStructure for SpreadedHazardRateCurve with fn default_density_impl(
  self,
  time,
) raise @base.QlError {
  @credit_ts.HazardRateStructure::hazard_default_density(self, time)
}
