// Ported from QuantLib v1.44 ql/termstructures/yield/derivedtermstructure.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Protected state shared by classes derived from C++ DerivedYieldTermStructure.
pub struct DerivedYieldTermStructureBase {
  priv original_curve_ : @observe.Handle[&YieldTermStructure]
  priv yield_base_ : YieldTermStructureBase
  priv day_counter_fallback_ : @time.DayCounter
  priv calendar_fallback_ : @time.Calendar
  priv max_date_fallback_ : @time.Date
  priv mut extrapolation_sample_ : (UInt64, Bool)?
}

///|
pub fn DerivedYieldTermStructureBase::new(
  original_curve : @observe.Handle[&YieldTermStructure],
  yield_base : YieldTermStructureBase,
) -> DerivedYieldTermStructureBase raise @base.QlError {
  DerivedYieldTermStructureBase::create(
    original_curve,
    yield_base,
    snapshot_metadata=false,
  )
}

///|
fn DerivedYieldTermStructureBase::create(
  original_curve : @observe.Handle[&YieldTermStructure],
  yield_base : YieldTermStructureBase,
  snapshot_metadata~ : Bool = true,
) -> DerivedYieldTermStructureBase raise @base.QlError {
  let term_structure = yield_base.term_structure()
  term_structure.node.register_with(@observe.Observable::node(original_curve))
  // Snapshot the metadata for pure trait accessors after a handle reset (K0054).
  let original = Some(original_curve.get()) catch { _ => None }
  let (day_counter, calendar, max_date) = match original {
    Some(curve) if snapshot_metadata =>
      (
        @curvebase.TermStructure::day_counter(curve),
        @curvebase.TermStructure::calendar(curve),
        @curvebase.TermStructure::max_date(curve),
      )
    _ =>
      (
        term_structure.day_counter(),
        term_structure.calendar(),
        @time.Date::max_date(),
      )
  }
  let result = {
    original_curve_: original_curve,
    yield_base_: yield_base,
    day_counter_fallback_: day_counter,
    calendar_fallback_: calendar,
    max_date_fallback_: max_date,
    extrapolation_sample_: None,
  }
  result.sync_extrapolation()
  result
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
  force~ : Bool = false,
) -> Unit {
  let original = self.original_curve_.get() catch { _ => return }
  let base = self.yield_base_.term_structure()
  let enabled = @curvebase.TermStructure::allows_extrapolation(original)
  let sample = (base.node.verify(), enabled)
  if force || self.extrapolation_sample_ != Some(sample) {
    base.enable_extrapolation(enabled~)
    self.extrapolation_sample_ = Some(sample)
  }
}

///|
fn DerivedYieldTermStructureBase::update_yield(
  self : DerivedYieldTermStructureBase,
  structure : &@curvebase.TermStructure,
) -> Unit {
  self.sync_extrapolation(force=true)
  self.yield_base_.term_structure().update()
  let reference_date = structure.reference_date() catch { _ => return }
  self.yield_base_.update_jumps(reference_date) catch {
    _ => ()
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
/// For an empty handle the pure parent method returns the construction snapshot.
pub fn derived_term_structure_day_counter(
  curve : &DerivedYieldTermStructure,
) -> @time.DayCounter {
  DerivedYieldTermStructure::day_counter(curve) catch {
    _ => curve.derived_base().day_counter_fallback_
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
/// The pure trait method returns the construction snapshot when empty.
/// Use max_date_checked for QuantLib's empty-handle error.
impl DerivedYieldTermStructure with fn max_date(self) {
  max_date_checked(self) catch {
    _ => self.derived_base().max_date_fallback_
  }
}

///|
impl DerivedYieldTermStructure with fn update(self) {
  self.derived_base().sync_extrapolation(force=true)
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
    _ => self.derived_base().calendar_fallback_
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
/// The pure parent method returns the construction snapshot for an empty handle.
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
