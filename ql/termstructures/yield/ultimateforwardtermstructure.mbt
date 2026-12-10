// Ported from QuantLib v1.44 ql/termstructures/yield/ultimateforwardtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020, 2025 Marcin Rybacki

///|
/// Extends the original curve beyond the first smoothing point toward the UFR.
pub struct UltimateForwardTermStructure {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv zero_base_ : ZeroYieldStructureBase
  priv last_liquid_forward_rate_ : @observe.Handle[&@quotes.Quote]
  priv ultimate_forward_rate_ : @observe.Handle[&@quotes.Quote]
  priv first_smoothing_point_ : @time.Period
  priv alpha_ : Double
  priv rounding_digits_ : Int32?
  priv compounding_ : @curvebase.Compounding
  priv frequency_ : @time.Frequency
}

///|
pub fn UltimateForwardTermStructure::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  last_liquid_forward_rate : @observe.Handle[&@quotes.Quote],
  ultimate_forward_rate : @observe.Handle[&@quotes.Quote],
  first_smoothing_point : @time.Period,
  alpha : Double,
  rounding_digits? : Int32,
  compounding~ : @curvebase.Compounding = @curvebase.Compounded,
  frequency~ : @time.Frequency = @time.Annual,
) -> UltimateForwardTermStructure raise @base.QlError {
  let (derived_base, zero_base) = new_derived_zero_curve(original_curve)
  @base.ql_require(
    first_smoothing_point.length() > 0,
    "first smoothing point must be a period with positive length",
  )
  derived_base.observe_quote(last_liquid_forward_rate)
  derived_base.observe_quote(ultimate_forward_rate)
  {
    derived_base_: derived_base,
    zero_base_: zero_base,
    last_liquid_forward_rate_: last_liquid_forward_rate,
    ultimate_forward_rate_: ultimate_forward_rate,
    first_smoothing_point_: first_smoothing_point,
    alpha_: alpha,
    rounding_digits_: rounding_digits,
    compounding_: compounding,
    frequency_: frequency,
  }
}

///|
pub fn UltimateForwardTermStructure::day_counter_checked(
  self : UltimateForwardTermStructure,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
pub fn UltimateForwardTermStructure::calendar_checked(
  self : UltimateForwardTermStructure,
) -> @time.Calendar raise @base.QlError {
  relative_calendar_checked(self)
}

///|
fn UltimateForwardTermStructure::apply_rounding(
  self : UltimateForwardTermStructure,
  rate : Double,
  time : Double,
) -> Double raise @base.QlError {
  guard self.rounding_digits_ is Some(digits) else { return rate }
  let rounding = @qlmath.closest_rounding(digits)
  if self.compounding_ == @curvebase.Continuous {
    return rounding.round(rate)
  }
  let day_counter = self.day_counter_checked()
  let equivalent_rate = @curvebase.InterestRate::from_rate(
      rate,
      day_counter,
      @curvebase.Continuous,
      @time.NoFrequency,
    )
    .equivalent_rate(self.compounding_, self.frequency_, time)
    .rate()
  let rounded = @curvebase.InterestRate::from_rate(
    rounding.round(equivalent_rate),
    self.day_counter_checked(),
    self.compounding_,
    self.frequency_,
  )
  rounded.equivalent_rate(@curvebase.Continuous, @time.NoFrequency, time).rate()
}

///|
pub impl YieldTermStructure for UltimateForwardTermStructure with fn zero_yield_impl(
  self,
  time,
) raise {
  let original = self.derived_base_.original_curve().get()
  let reference_date = @curvebase.TermStructure::reference_date(self)
  let cutoff_date = reference_date.add_period(self.first_smoothing_point_)
  let cutoff_time = @curvebase.TermStructure::time_from_reference(
    original, cutoff_date,
  )
  let delta_time = time - cutoff_time
  if delta_time > 0.0 {
    let base_rate = YieldTermStructure::zero_rate(
      original,
      cutoff_time,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ).rate()
    let beta = (1.0 - @math.exp(-self.alpha_ * delta_time)) /
      (self.alpha_ * delta_time)
    let ultimate_rate = @quotes.Quote::value(self.ultimate_forward_rate_.get())
    let last_liquid_rate = @quotes.Quote::value(
      self.last_liquid_forward_rate_.get(),
    )
    let forward_difference = last_liquid_rate -
      @quotes.Quote::value(self.ultimate_forward_rate_.get())
    let extrapolated_forward = ultimate_rate + forward_difference * beta
    return self.apply_rounding(
      (cutoff_time * base_rate + delta_time * extrapolated_forward) / time,
      time,
    )
  }
  let base_rate = YieldTermStructure::zero_rate(
    original,
    time,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  self.apply_rounding(base_rate, time)
}

///|
pub impl @observe.Observable for UltimateForwardTermStructure with fn node(self) {
  self.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn base(
  self,
) {
  self.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn calendar(
  self,
) {
  relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn reference_date(
  self,
) raise {
  relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn settlement_days(
  self,
) raise {
  relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for UltimateForwardTermStructure with fn yield_base(
  self,
) {
  self.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for UltimateForwardTermStructure with fn update(
  self,
) {
  self.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for UltimateForwardTermStructure with fn derived_base(
  self,
) {
  self.derived_base_
}

///|
pub impl RelativeDerivedYieldTermStructure for UltimateForwardTermStructure

///|
pub impl ZeroYieldStructure for UltimateForwardTermStructure with fn zero_base(
  self,
) {
  self.zero_base_
}

///|
pub impl DerivedYieldTermStructure for UltimateForwardTermStructure with fn max_date(
  self,
) {
  @curvebase.TermStructure::max_date(self)
}

///|
pub impl @curvebase.TermStructure for UltimateForwardTermStructure with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
