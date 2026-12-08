// Ported from QuantLib v1.44 ql/termstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007 StatPro Italia srl

///|
/// Mutable state shared by concrete term structures.
pub struct TermStructureBase {
  node : @observe.Node
  mut moving : Bool
  mut updated : Bool
  mut calendar_ : @time.Calendar
  mut reference_date_ : @time.Date?
  mut reference_date_revision : UInt64
  settlement_days_ : Int32?
  day_counter_ : @time.DayCounter
  mut extrapolate : Bool
}

///|
/// Constructs a term structure whose reference date is supplied by an override.
pub fn TermStructureBase::new(
  day_counter? : @time.DayCounter,
  calendar? : @time.Calendar,
) -> TermStructureBase {
  {
    node: @observe.Node::new(),
    moving: false,
    updated: true,
    calendar_: calendar.unwrap_or(@time.Calendar::new()),
    reference_date_: None,
    reference_date_revision: 0UL,
    settlement_days_: None,
    day_counter_: day_counter.unwrap_or(@time.DayCounter::new()),
    extrapolate: false,
  }
}

///|
/// Constructs a term structure with a fixed reference date.
pub fn TermStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
) -> TermStructureBase {
  {
    node: @observe.Node::new(),
    moving: false,
    updated: true,
    calendar_: calendar.unwrap_or(@time.Calendar::new()),
    reference_date_: Some(reference_date),
    reference_date_revision: 0UL,
    settlement_days_: None,
    day_counter_: day_counter.unwrap_or(@time.DayCounter::new()),
    extrapolate: false,
  }
}

///|
/// Constructs a term structure whose reference date moves with the evaluation date.
pub fn TermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
) -> TermStructureBase raise @base.QlError {
  let base = {
    node: @observe.Node::new(),
    moving: true,
    updated: false,
    calendar_: calendar,
    reference_date_: None,
    reference_date_revision: 0UL,
    settlement_days_: Some(settlement_days),
    day_counter_: day_counter.unwrap_or(@time.DayCounter::new()),
    extrapolate: false,
  }
  base.node.register_with(@observe.Settings::node())
  base
}

///|
/// Calendar state, protected in the C++ base class.
pub fn TermStructureBase::calendar(self : TermStructureBase) -> @time.Calendar {
  self.calendar_
}

///|
/// Day counter used to convert dates into times.
pub fn TermStructureBase::day_counter(
  self : TermStructureBase,
) -> @time.DayCounter {
  self.day_counter_
}

///|
/// Returns the settlement days or raises when they were not supplied.
pub fn TermStructureBase::settlement_days(
  self : TermStructureBase,
) -> Int32 raise @base.QlError {
  match self.settlement_days_ {
    Some(days) => days
    None => @base.ql_fail("settlement days not provided for this instance")
  }
}

///|
/// Returns the base reference date, computing a moving date when needed.
pub fn TermStructureBase::reference_date(
  self : TermStructureBase,
  structure : &TermStructure,
) -> @time.Date raise @base.QlError {
  if self.moving {
    let revision = self.node.verify()
    if revision != self.reference_date_revision {
      self.updated = false
      self.reference_date_revision = revision
    }
  }
  if !self.updated {
    let today = match @observe.Settings::current().evaluation_date() {
      Some(date) => date
      None => @base.ql_fail("evaluation date not set")
    }
    self.reference_date_ = Some(
      structure
      .calendar()
      .advance(today, structure.settlement_days(), @time.Days),
    )
    self.updated = true
  }
  match self.reference_date_ {
    Some(date) => date
    None => @base.ql_fail("reference date not provided for this instance")
  }
}

///|
/// Returns whether extrapolation is enabled.
pub fn TermStructureBase::allows_extrapolation(
  self : TermStructureBase,
) -> Bool {
  self.extrapolate
}

///|
/// Enables or disables extrapolation.
pub fn TermStructureBase::enable_extrapolation(
  self : TermStructureBase,
  enabled~ : Bool = true,
) -> Unit {
  self.extrapolate = enabled
}

///|
/// Enables or disables extrapolation.
pub fn TermStructureBase::disable_extrapolation(
  self : TermStructureBase,
  disabled~ : Bool = true,
) -> Unit {
  self.extrapolate = !disabled
}

///|
/// Invalidates a moving reference date and publishes a change to observers.
pub fn TermStructureBase::update(self : TermStructureBase) -> Unit {
  self.invalidate_reference_date()
  self.node.touch()
}

///|
/// Invalidates the protected moving reference date without notifying observers.
pub fn TermStructureBase::invalidate_reference_date(
  self : TermStructureBase,
) -> Unit {
  if self.moving {
    self.updated = false
  }
}

///|
/// Range checks available to derived term structures, protected in C++.
pub fn TermStructureBase::check_range_date(
  self : TermStructureBase,
  structure : &TermStructure,
  date : @time.Date,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  let reference_date = structure.reference_date()
  @base.ql_require(
    date >= reference_date,
    "date (" +
    Show::to_string(date) +
    ") before reference date (" +
    Show::to_string(reference_date) +
    ")",
  )
  if extrapolate || self.allows_extrapolation() {
    return
  }
  let max_date = structure.max_date()
  @base.ql_require(
    date <= max_date,
    "date (" +
    Show::to_string(date) +
    ") is past max curve date (" +
    Show::to_string(max_date) +
    ")",
  )
}

///|
/// Time-range check available to derived term structures, protected in C++.
pub fn TermStructureBase::check_range_time(
  self : TermStructureBase,
  structure : &TermStructure,
  time : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  @base.ql_require(
    time >= 0.0,
    "negative time (" + time.to_string() + ") given",
  )
  if extrapolate || self.allows_extrapolation() {
    return
  }
  let max_time = structure.max_time()
  @base.ql_require(
    time <= max_time || @math.close_enough(time, max_time),
    "time (" +
    time.to_string() +
    ") is past max curve time (" +
    max_time.to_string() +
    ")",
  )
}

///|
/// Abstract term structure interface and shared observer behavior.
pub(open) trait TermStructure: @observe.Observable {
  fn base(Self) -> TermStructureBase
  fn max_date(Self) -> @time.Date
  /// D0239, K0056. Derived packages can publish a typed view of this instance.
  fn publish_self(Self) -> Unit = _
  fn day_counter(Self) -> @time.DayCounter = _
  fn calendar(Self) -> @time.Calendar = _
  fn settlement_days(Self) -> Int32 raise @base.QlError = _
  fn reference_date(Self) -> @time.Date raise @base.QlError = _
  fn time_from_reference(Self, @time.Date) -> Double raise @base.QlError = _
  fn max_time(Self) -> Double raise @base.QlError = _
  fn update(Self) -> Unit = _
  fn allows_extrapolation(Self) -> Bool = _
  fn enable_extrapolation(Self, enabled? : Bool) -> Unit = _
  fn disable_extrapolation(Self, disabled? : Bool) -> Unit = _
}

///|
impl TermStructure with fn day_counter(self) {
  self.base().day_counter()
}

///|
impl TermStructure with fn calendar(self) {
  self.base().calendar()
}

///|
impl TermStructure with fn settlement_days(self) raise @base.QlError {
  self.base().settlement_days()
}

///|
impl TermStructure with fn reference_date(self) raise @base.QlError {
  self.base().reference_date(self)
}

///|
impl TermStructure with fn time_from_reference(self, date) raise @base.QlError {
  self.day_counter().year_fraction(self.reference_date(), date)
}

///|
impl TermStructure with fn max_time(self) raise @base.QlError {
  self.time_from_reference(self.max_date())
}

///|
impl TermStructure with fn publish_self(_) {
  ()
}

///|
impl TermStructure with fn update(self) {
  self.base().update()
}

///|
impl TermStructure with fn allows_extrapolation(self) {
  self.base().allows_extrapolation()
}

///|
impl TermStructure with fn enable_extrapolation(self, enabled?) {
  self.base().enable_extrapolation(enabled=enabled.unwrap_or(true))
}

///|
impl TermStructure with fn disable_extrapolation(self, disabled?) {
  self.base().disable_extrapolation(disabled=disabled.unwrap_or(true))
}
