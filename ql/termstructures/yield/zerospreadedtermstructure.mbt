// Ported from QuantLib v1.44 ql/termstructures/yield/zerospreadedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007, 2008 StatPro Italia srl

///|
/// Adds a spread to the zero rate in the selected compounding convention.
pub struct ZeroSpreadedTermStructure {
  priv derived_base_ : DerivedYieldTermStructureBase
  priv zero_base_ : ZeroYieldStructureBase
  priv spread_ : @observe.Handle[&@quotes.Quote]
  priv compounding_ : @curvebase.Compounding
  priv frequency_ : @time.Frequency
}

///|
pub fn ZeroSpreadedTermStructure::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  spread : @observe.Handle[&@quotes.Quote],
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.NoFrequency,
) -> ZeroSpreadedTermStructure raise @base.QlError {
  let (derived_base, zero_base) = new_derived_zero_curve(original_curve)
  derived_base.observe_quote(spread)
  {
    derived_base_: derived_base,
    zero_base_: zero_base,
    spread_: spread,
    compounding_: compounding,
    frequency_: frequency,
  }
}

///|
/// Compatibility constructor for the deprecated QuantLib overload.
/// The curve takes its day counter from the original curve.
pub fn ZeroSpreadedTermStructure::with_day_counter(
  original_curve : @observe.Handle[&YieldTermStructure],
  spread : @observe.Handle[&@quotes.Quote],
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  _day_counter : @time.DayCounter,
) -> ZeroSpreadedTermStructure raise @base.QlError {
  ZeroSpreadedTermStructure::new(
    original_curve,
    spread,
    compounding~,
    frequency~,
  )
}

///|
pub fn ZeroSpreadedTermStructure::max_date_checked(
  self : ZeroSpreadedTermStructure,
) -> @time.Date raise @base.QlError {
  max_date_checked(self)
}

///|
pub fn ZeroSpreadedTermStructure::day_counter_checked(
  self : ZeroSpreadedTermStructure,
) -> @time.DayCounter raise @base.QlError {
  DerivedYieldTermStructure::day_counter(self)
}

///|
pub fn ZeroSpreadedTermStructure::calendar_checked(
  self : ZeroSpreadedTermStructure,
) -> @time.Calendar raise @base.QlError {
  relative_calendar_checked(self)
}

///|
fn spread_zero_rate(
  zero_rate : @curvebase.InterestRate,
  spread : Double,
  time : Double,
) -> Double raise @base.QlError {
  let spreaded_rate = @curvebase.InterestRate::from_rate(
    zero_rate.rate() + spread,
    zero_rate.day_counter(),
    zero_rate.compounding(),
    zero_rate.frequency(),
  )
  spreaded_rate
  .equivalent_rate(@curvebase.Continuous, @time.NoFrequency, time)
  .rate()
}

///|
pub impl YieldTermStructure for ZeroSpreadedTermStructure with fn zero_yield_impl(
  self,
  time,
) raise {
  let original = self.derived_base_.original_curve().get()
  let zero_rate = YieldTermStructure::zero_rate(
    original,
    time,
    self.compounding_,
    frequency=self.frequency_,
    extrapolate=true,
  )
  spread_zero_rate(zero_rate, @quotes.Quote::value(self.spread_.get()), time)
}

///|
pub impl @observe.Observable for ZeroSpreadedTermStructure with fn node(self) {
  self.derived_base_.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn base(
  self,
) {
  self.derived_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn max_date(
  self,
) {
  DerivedYieldTermStructure::max_date(self)
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn day_counter(
  self,
) {
  derived_term_structure_day_counter(self)
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn calendar(
  self,
) {
  relative_term_structure_calendar(self)
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn reference_date(
  self,
) raise {
  relative_term_structure_reference_date(self)
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn settlement_days(
  self,
) raise {
  relative_term_structure_settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for ZeroSpreadedTermStructure with fn update(
  self,
) {
  YieldTermStructure::update(self)
}

///|
pub impl YieldTermStructure for ZeroSpreadedTermStructure with fn yield_base(
  self,
) {
  self.derived_base_.yield_base_
}

///|
pub impl YieldTermStructure for ZeroSpreadedTermStructure with fn update(self) {
  self.derived_base_.update_yield(self)
}

///|
pub impl DerivedYieldTermStructure for ZeroSpreadedTermStructure with fn derived_base(
  self,
) {
  self.derived_base_
}

///|
pub impl RelativeDerivedYieldTermStructure for ZeroSpreadedTermStructure

///|
pub impl ZeroYieldStructure for ZeroSpreadedTermStructure with fn zero_base(
  self,
) {
  self.zero_base_
}
