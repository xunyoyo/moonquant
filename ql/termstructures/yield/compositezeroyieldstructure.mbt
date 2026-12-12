// Ported from QuantLib v1.44 ql/termstructures/yield/compositezeroyieldstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2017 Francois Botha

///|
/// Combines two zero-yield curves using a binary rate function.
pub struct CompositeZeroYieldStructure {
  priv curve1_ : @observe.Handle[&YieldTermStructure]
  priv curve2_ : @observe.Handle[&YieldTermStructure]
  priv zero_base_ : ZeroYieldStructureBase
  priv combine_ : (Double, Double) -> Double raise
  priv compounding_ : @curvebase.Compounding
  priv frequency_ : @time.Frequency
}

///|
/// Constructs a composite structure. Its reference-date properties are read
/// from the first curve, as in QuantLib.
pub fn CompositeZeroYieldStructure::new(
  curve1 : @observe.Handle[&YieldTermStructure],
  curve2 : @observe.Handle[&YieldTermStructure],
  combine : (Double, Double) -> Double raise,
  compounding~ : @curvebase.Compounding = @curvebase.Continuous,
  frequency~ : @time.Frequency = @time.NoFrequency,
) -> CompositeZeroYieldStructure raise @base.QlError {
  let zero_base = ZeroYieldStructureBase::new()
  let result = {
    curve1_: curve1,
    curve2_: curve2,
    zero_base_: zero_base,
    combine_: combine,
    compounding_: compounding,
    frequency_: frequency,
  }
  @observe.Observable::node(result).register_with(
    @observe.Observable::node(curve1),
  )
  @observe.Observable::node(result).register_with(
    @observe.Observable::node(curve2),
  )
  result
}

///|
pub fn CompositeZeroYieldStructure::zero_yield_impl(
  self : CompositeZeroYieldStructure,
  time : Double,
) -> Double raise @base.QlError {
  let curve1 = self.curve1_.get()
  let rate1 = YieldTermStructure::zero_rate(
    curve1,
    time,
    self.compounding_,
    frequency=self.frequency_,
    extrapolate=true,
  )
  let curve2 = self.curve2_.get()
  let rate2 = YieldTermStructure::zero_rate(
    curve2,
    time,
    self.compounding_,
    frequency=self.frequency_,
    extrapolate=true,
  )
  // 错误在 trait 边界经 ql_wrap 收窄为 QlError，见 K0057。
  let combined_rate = @base.ql_wrap(fn() raise {
    (self.combine_)(rate1.rate(), rate2.rate())
  })
  let composite = @curvebase.InterestRate::from_rate(
    combined_rate,
    @curvebase.TermStructure::day_counter(self),
    self.compounding_,
    self.frequency_,
  )
  composite
  .equivalent_rate(@curvebase.Continuous, @time.NoFrequency, time)
  .rate()
}

///|
pub impl @observe.Observable for CompositeZeroYieldStructure with fn node(self) {
  self.zero_base_.yield_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn base(
  self,
) {
  // 通知时刻采样按拉取式处理，见 K0046。
  self.sync_extrapolation()
  let base = self.zero_base_.yield_base()
  base.term_structure()
}

///|
pub fn CompositeZeroYieldStructure::max_date_checked(
  self : CompositeZeroYieldStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(self.curve1_.get())
}

///|
/// The pure trait method uses a fallback when the first handle is empty.
/// The checked method preserves QuantLib's empty-handle error.
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ => @time.Date::max_date()
  }
}

///|
pub fn CompositeZeroYieldStructure::day_counter_checked(
  self : CompositeZeroYieldStructure,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.curve1_.get())
}

///|
/// The pure trait method uses a fallback when the first handle is empty.
/// The checked method preserves QuantLib's empty-handle error.
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn day_counter(
  self,
) {
  self.day_counter_checked() catch {
    _ => self.zero_base_.yield_base().term_structure().day_counter()
  }
}

///|
pub fn CompositeZeroYieldStructure::calendar_checked(
  self : CompositeZeroYieldStructure,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(self.curve1_.get())
}

///|
/// The pure trait method uses a fallback when the first handle is empty.
/// The checked method preserves QuantLib's empty-handle error.
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn calendar(
  self,
) {
  self.calendar_checked() catch {
    _ => self.zero_base_.yield_base().term_structure().calendar()
  }
}

///|
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn settlement_days(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.curve1_.get())
}

///|
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn reference_date(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.curve1_.get())
}

///|
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::max_time(self.curve1_.get())
}

///|
pub impl YieldTermStructure for CompositeZeroYieldStructure with fn yield_base(
  self,
) {
  self.zero_base_.yield_base()
}

///|
pub impl ZeroYieldStructure for CompositeZeroYieldStructure with fn zero_base(
  self,
) {
  self.zero_base_
}

///|
fn CompositeZeroYieldStructure::sync_extrapolation(
  self : CompositeZeroYieldStructure,
) -> Unit {
  if self.curve1_.empty() || self.curve2_.empty() {
    return
  }
  let first = self.curve1_.get() catch { _ => return }
  let second = self.curve2_.get() catch { _ => return }
  let first_allows = @curvebase.TermStructure::allows_extrapolation(first)
  let second_allows = @curvebase.TermStructure::allows_extrapolation(second)
  self.zero_base_
  .yield_base()
  .term_structure()
  .enable_extrapolation(enabled=first_allows && second_allows)
}

///|
pub fn CompositeZeroYieldStructure::update(
  self : CompositeZeroYieldStructure,
) -> Unit {
  let base = self.zero_base_.yield_base()
  base.term_structure().update()
  if !self.curve1_.empty() && !self.curve2_.empty() {
    base.update_jumps(@curvebase.TermStructure::reference_date(self)) catch {
      _ => ()
    }
  }
}

///|
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn update(
  self,
) {
  self.update()
}

///|
pub impl YieldTermStructure for CompositeZeroYieldStructure with fn update(self) {
  self.update()
}

///|
pub impl YieldTermStructure for CompositeZeroYieldStructure with fn zero_yield_impl(
  self,
  time,
) raise {
  self.zero_yield_impl(time)
}

///|
pub impl @curvebase.TermStructure for CompositeZeroYieldStructure with fn publish_self(
  self,
) {
  publish_yield_term_structure(self)
}
