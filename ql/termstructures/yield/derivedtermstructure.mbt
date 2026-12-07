// Ported from QuantLib v1.44 ql/termstructures/yield/derivedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Protected state shared by classes derived from C++ DerivedYieldTermStructure.
pub struct DerivedYieldTermStructureBase {
  priv original_curve_ : @observe.Handle[&YieldTermStructure]
  priv yield_base_ : YieldTermStructureBase
}

///|
pub fn DerivedYieldTermStructureBase::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  yield_base : YieldTermStructureBase,
) -> DerivedYieldTermStructureBase raise @base.QlError {
  yield_base.term_structure().node.register_with(
    @observe.Observable::node(original_curve),
  )
  { original_curve_: original_curve, yield_base_: yield_base, }
}

///|
pub fn DerivedYieldTermStructureBase::original_curve(
  self : DerivedYieldTermStructureBase,
) -> @observe.Handle[&YieldTermStructure] {
  self.original_curve_
}

///|
pub fn DerivedYieldTermStructureBase::term_structure(
  self : DerivedYieldTermStructureBase,
) -> @curvebase.TermStructureBase {
  // 通知时刻采样按拉取式处理，见 K0046。
  self.sync_extrapolation()
  self.yield_base_.term_structure()
}

///|
fn DerivedYieldTermStructureBase::sync_extrapolation(
  self : DerivedYieldTermStructureBase,
) -> Unit {
  if !self.original_curve_.empty() {
    let original = self.original_curve_.get() catch { _ => return }
    self.yield_base_
    .term_structure()
    .enable_extrapolation(
      enabled=@curvebase.TermStructure::allows_extrapolation(original),
    )
  }
}

///|
/// Adapter for C++ DerivedYieldTermStructure<Base>. Implementations forward
/// TermStructure day_counter and max_date explicitly so generic date-to-time
/// conversion uses the day counter of the original curve.
pub(open) trait DerivedYieldTermStructure: YieldTermStructure {
  fn derived_base(Self) -> DerivedYieldTermStructureBase
  fn day_counter(Self) -> @time.DayCounter raise @base.QlError = _
  fn max_date(Self) -> @time.Date = _
  fn update(Self) -> Unit = _
}

///|
impl DerivedYieldTermStructure with fn day_counter(self) raise @base.QlError {
  @curvebase.TermStructure::day_counter(
    self.derived_base().original_curve().get(),
  )
}

///|
/// For an empty handle the pure parent method returns the base day counter.
pub fn derived_term_structure_day_counter(
  curve : &DerivedYieldTermStructure,
) -> @time.DayCounter {
  DerivedYieldTermStructure::day_counter(curve) catch {
    _ => curve.derived_base().term_structure().day_counter()
  }
}

///|
pub fn max_date_checked(
  curve : &DerivedYieldTermStructure,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::max_date(
    curve.derived_base().original_curve().get(),
  )
}

///|
/// The pure trait method falls back to the global maximum date when empty.
/// Use max_date_checked for QuantLib's empty-handle error.
impl DerivedYieldTermStructure with fn max_date(self) {
  max_date_checked(self) catch {
    _ => @time.Date::max_date()
  }
}

///|
impl DerivedYieldTermStructure with fn update(self) {
  self.derived_base().sync_extrapolation()
  YieldTermStructure::update(self)
}

///|
/// Adapter for C++ RelativeDerivedYieldTermStructure. Concrete types must
/// explicitly implement TermStructure reference_date, calendar and
/// settlement_days using the relative_term_structure_* helpers. Generic
/// discounting dispatches through TermStructure and needs the original date.
pub(open) trait RelativeDerivedYieldTermStructure: DerivedYieldTermStructure {
  fn reference_date(Self) -> @time.Date raise @base.QlError = _
  fn calendar(Self) -> @time.Calendar = _
  fn settlement_days(Self) -> Int32 raise @base.QlError = _
  fn update(Self) -> Unit = _
}

///|
impl RelativeDerivedYieldTermStructure with fn reference_date(self) raise @base.QlError {
  @curvebase.TermStructure::reference_date(
    self.derived_base().original_curve().get(),
  )
}

///|
impl RelativeDerivedYieldTermStructure with fn calendar(self) {
  relative_calendar_checked(self) catch {
    _ => self.derived_base().term_structure().calendar()
  }
}

///|
pub fn relative_calendar_checked(
  curve : &RelativeDerivedYieldTermStructure,
) -> @time.Calendar raise @base.QlError {
  @curvebase.TermStructure::calendar(
    DerivedYieldTermStructure::derived_base(curve).original_curve().get(),
  )
}

///|
impl RelativeDerivedYieldTermStructure with fn settlement_days(self) raise @base.QlError {
  @curvebase.TermStructure::settlement_days(
    self.derived_base().original_curve().get(),
  )
}

///|
pub fn relative_term_structure_reference_date(
  curve : &RelativeDerivedYieldTermStructure,
) -> @time.Date raise @base.QlError {
  RelativeDerivedYieldTermStructure::reference_date(curve)
}

///|
/// The pure parent method falls back to the base calendar for an empty handle.
/// Use relative_calendar_checked for QuantLib's empty-handle error.
pub fn relative_term_structure_calendar(
  curve : &RelativeDerivedYieldTermStructure,
) -> @time.Calendar {
  RelativeDerivedYieldTermStructure::calendar(curve)
}

///|
pub fn relative_term_structure_settlement_days(
  curve : &RelativeDerivedYieldTermStructure,
) -> Int32 raise @base.QlError {
  RelativeDerivedYieldTermStructure::settlement_days(curve)
}

///|
impl RelativeDerivedYieldTermStructure with fn update(self) {
  DerivedYieldTermStructure::update(self)
}
