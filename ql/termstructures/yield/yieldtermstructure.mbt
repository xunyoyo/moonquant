// Ported from QuantLib v1.44 ql/termstructures/yieldtermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yieldtermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2009 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
/// Shared state for an interest-rate term structure.
pub struct YieldTermStructureBase {
  priv term_structure : @curvebase.TermStructureBase
  priv jumps_ : Array[@observe.Handle[&@quotes.Quote]]
  priv mut jump_dates_ : Array[@time.Date]
  priv mut jump_times_ : Array[Double]
  priv mut latest_reference_ : @time.Date
}

///|
/// Creates a yield term structure whose reference date is supplied by an
/// override.
pub fn YieldTermStructureBase::new(
  day_counter? : @time.DayCounter,
) -> YieldTermStructureBase {
  let term_structure = @curvebase.TermStructureBase::new(day_counter?)
  {
    term_structure,
    jumps_: [],
    jump_dates_: [],
    jump_times_: [],
    latest_reference_: @time.Date::min_date(),
  }
}

///|
/// Creates a yield term structure with a fixed reference date.
pub fn YieldTermStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> YieldTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::with_reference_date(
    reference_date,
    calendar?,
    day_counter?,
  )
  let jumps = jumps.unwrap_or([]).copy()
  let jump_dates = jump_dates.unwrap_or([]).copy()
  let base = {
    term_structure,
    jumps_: jumps,
    jump_dates_: jump_dates,
    jump_times_: [],
    latest_reference_: reference_date,
  }
  base.set_jumps(reference_date)
  base.register_jumps()
  base
}

///|
/// Creates a yield term structure with a moving reference date.
pub fn YieldTermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> YieldTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter?,
  )
  let jumps = jumps.unwrap_or([]).copy()
  let jump_dates = jump_dates.unwrap_or([]).copy()
  let base = {
    term_structure,
    jumps_: jumps,
    jump_dates_: jump_dates,
    jump_times_: [],
    latest_reference_: @time.Date::min_date(),
  }
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @base.ql_fail("evaluation date not set")
  }
  let reference_date = calendar.advance(
    evaluation_date,
    settlement_days,
    @time.Days,
  )
  base.set_jumps(reference_date)
  base.register_jumps()
  base
}

///|
fn YieldTermStructureBase::register_jumps(
  self : YieldTermStructureBase,
) -> Unit raise @base.QlError {
  // 通知时刻采样按拉取式处理，见 K0046。
  for jump in self.jumps_ {
    self.term_structure.node.register_with(@observe.Observable::node(jump))
  }
}

///|
/// Returns the underlying term-structure state.
pub fn YieldTermStructureBase::term_structure(
  self : YieldTermStructureBase,
) -> @curvebase.TermStructureBase {
  self.term_structure
}

///|
/// Jump dates, protected in the C++ base class.
fn YieldTermStructureBase::jump_dates(
  self : YieldTermStructureBase,
) -> Array[@time.Date] {
  self.jump_dates_.copy()
}

///|
/// Jump times, protected in the C++ base class.
fn YieldTermStructureBase::jump_times(
  self : YieldTermStructureBase,
) -> Array[Double] {
  self.jump_times_.copy()
}

///|
/// Calculates the jump contribution, protected in the C++ base class.
pub fn YieldTermStructureBase::jump_effect(
  self : YieldTermStructureBase,
  time : Double,
) -> Double raise @base.QlError {
  let mut effect = 1.0
  for index in 0..<self.jumps_.length() {
    let jump_time = self.jump_times_[index]
    if jump_time > 0.0 && jump_time < time {
      let jump = self.jumps_[index].get()
      @base.ql_require(
        jump.is_valid(),
        "invalid " + Show::to_string(@base.ordinal(index + 1)) + " jump quote",
      )
      let value = @quotes.Quote::value(jump)
      @base.ql_require(
        value > 0.0,
        "invalid " +
        Show::to_string(@base.ordinal(index + 1)) +
        " jump value: " +
        value.to_string(),
      )
      effect *= value
    }
  }
  effect
}

///|
/// Updates the jump dates after a moving reference date changes.
pub fn YieldTermStructureBase::update_jumps(
  self : YieldTermStructureBase,
  reference_date : @time.Date,
) -> Unit raise @base.QlError {
  if reference_date != self.latest_reference_ {
    self.set_jumps(reference_date)
  }
}

///|
/// Sets jump dates and times, protected in the C++ base class.
fn YieldTermStructureBase::set_jumps(
  self : YieldTermStructureBase,
  reference_date : @time.Date,
) -> Unit raise @base.QlError {
  let jump_count = self.jumps_.length()
  if self.jump_dates_.length() == 0 && jump_count > 0 {
    let dates = Array::make(jump_count, @time.Date::min_date())
    for index in 0..<jump_count {
      dates[index] = @time.Date::new(reference_date.year() + index, 12, 31)
    }
    self.jump_dates_ = dates
  } else {
    @base.ql_require(
      self.jump_dates_.length() == jump_count,
      "mismatch between number of jumps (" +
      jump_count.to_string() +
      ") and jump dates (" +
      self.jump_dates_.length().to_string() +
      ")",
    )
  }
  let times = Array::make(self.jump_dates_.length(), 0.0)
  for index in 0..<self.jump_dates_.length() {
    times[index] = self.term_structure
      .day_counter()
      .year_fraction(reference_date, self.jump_dates_[index])
  }
  self.jump_times_ = times
  self.latest_reference_ = reference_date
}

///|
pub(all) enum YieldCurveDescription {
  DiscountCurve(@interpolations.InterpolationKind, Array[@time.Date])
  ForwardCurve(@interpolations.InterpolationKind, Array[@time.Date])
  FlatForward
}

///|
/// Interest-rate term structure interface.
pub(open) trait YieldTermStructure: @curvebase.TermStructure {
  fn yield_base(Self) -> YieldTermStructureBase
  fn curve_description(Self) -> YieldCurveDescription? = _
  fn zero_yield_impl(Self, Double) -> Double raise @base.QlError = _
  fn discount_impl(Self, Double) -> Double raise @base.QlError = _
  fn discount(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn discount_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn zero_rate_date(
    Self,
    @time.Date,
    @time.DayCounter,
    @curvebase.Compounding,
    frequency? : @time.Frequency,
    extrapolate? : Bool,
  ) -> @curvebase.InterestRate raise @base.QlError = _
  fn zero_rate(
    Self,
    Double,
    @curvebase.Compounding,
    frequency? : @time.Frequency,
    extrapolate? : Bool,
  ) -> @curvebase.InterestRate raise @base.QlError = _
  fn forward_rate_dates(
    Self,
    @time.Date,
    @time.Date,
    @time.DayCounter,
    @curvebase.Compounding,
    frequency? : @time.Frequency,
    extrapolate? : Bool,
  ) -> @curvebase.InterestRate raise @base.QlError = _
  fn forward_rate_period(
    Self,
    @time.Date,
    @time.Period,
    @time.DayCounter,
    @curvebase.Compounding,
    frequency? : @time.Frequency,
    extrapolate? : Bool,
  ) -> @curvebase.InterestRate raise @base.QlError = _
  fn forward_rate_times(
    Self,
    Double,
    Double,
    @curvebase.Compounding,
    frequency? : @time.Frequency,
    extrapolate? : Bool,
  ) -> @curvebase.InterestRate raise @base.QlError = _
  fn jump_dates(Self) -> Array[@time.Date] = _
  fn jump_times(Self) -> Array[Double] raise @base.QlError = _
  fn update(Self) -> Unit = _
}

///|
impl YieldTermStructure with fn curve_description(_) {
  None
}

///|
/// D0250, K0056. Temporary typed slot used by concrete yield curves to publish
/// themselves through the common term-structure interface.
let yield_term_structure_slot : Ref[&YieldTermStructure?] = Ref(None)

///|
/// Publishes a yield curve while its `TermStructure::publish_self` hook runs.
pub fn publish_yield_term_structure(structure : &YieldTermStructure) -> Unit {
  yield_term_structure_slot.val = Some(structure)
}

///|
/// Recovers the yield-structure view of a concrete term structure.
pub fn as_yield_term_structure(
  structure : &@curvebase.TermStructure,
) -> &YieldTermStructure? {
  yield_term_structure_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = yield_term_structure_slot.val
  yield_term_structure_slot.val = None
  result
}

///|
/// Zero-yield callback used by the default discount implementation. Curves
/// with another representation override `discount_impl` instead.
impl YieldTermStructure with fn zero_yield_impl(_, _) raise @base.QlError {
  @base.ql_fail("zero-yield implementation not provided")
}

///|
/// Default discount implementation for curves derived from continuous zero
/// yields. Concrete yield curves with another representation override it.
impl YieldTermStructure with fn discount_impl(self, time) raise @base.QlError {
  if time == 0.0 {
    1.0
  } else {
    @math.exp(-self.zero_yield_impl(time) * time)
  }
}

///|
impl YieldTermStructure with fn jump_dates(self) {
  self.yield_base().jump_dates()
}

///|
impl YieldTermStructure with fn jump_times(self) raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(self)
  self.yield_base().update_jumps(reference_date)
  self.yield_base().jump_times()
}

///|
impl YieldTermStructure with fn discount(self, date, extrapolate?) raise @base.QlError {
  self.discount_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate=extrapolate.unwrap_or(false),
  )
}

///|
impl YieldTermStructure with fn discount_time(self, time, extrapolate?) raise @base.QlError {
  let extrapolate = extrapolate.unwrap_or(false)
  let reference_date = @curvebase.TermStructure::reference_date(self)
  self.yield_base().update_jumps(reference_date)
  @curvebase.TermStructure::base(self).check_range_time(self, time, extrapolate)
  self.yield_base().jump_effect(time) * self.discount_impl(time)
}

///|
impl YieldTermStructure with fn zero_rate_date(
  self,
  date,
  result_day_counter,
  compounding,
  frequency?,
  extrapolate?,
) raise @base.QlError {
  let frequency = frequency.unwrap_or(@time.Annual)
  let extrapolate = extrapolate.unwrap_or(false)
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  if time == 0.0 {
    let compound = 1.0 / self.discount_time(0.0001, extrapolate~)
    return @curvebase.InterestRate::implied_rate(
      compound, result_day_counter, compounding, frequency, 0.0001,
    )
  }
  let compound = 1.0 / self.discount_time(time, extrapolate~)
  @curvebase.InterestRate::implied_rate_between(
    compound,
    result_day_counter,
    compounding,
    frequency,
    @curvebase.TermStructure::reference_date(self),
    date,
  )
}

///|
impl YieldTermStructure with fn zero_rate(
  self,
  time,
  compounding,
  frequency?,
  extrapolate?,
) raise @base.QlError {
  let frequency = frequency.unwrap_or(@time.Annual)
  let extrapolate = extrapolate.unwrap_or(false)
  let time = if time == 0.0 { 0.0001 } else { time }
  let compound = 1.0 / self.discount_time(time, extrapolate~)
  @curvebase.InterestRate::implied_rate(
    compound,
    @curvebase.TermStructure::day_counter(self),
    compounding,
    frequency,
    time,
  )
}

///|
impl YieldTermStructure with fn forward_rate_dates(
  self,
  first,
  second,
  result_day_counter,
  compounding,
  frequency?,
  extrapolate?,
) raise @base.QlError {
  let frequency = frequency.unwrap_or(@time.Annual)
  let extrapolate = extrapolate.unwrap_or(false)
  if first == second {
    @curvebase.TermStructure::base(self).check_range_date(
      self, first, extrapolate,
    )
    let first_time = @curvebase.TermStructure::time_from_reference(self, first)
    let t1 = if first_time > 0.0001 / 2.0 {
      first_time - 0.0001 / 2.0
    } else {
      0.0
    }
    let t2 = t1 + 0.0001
    let compound = self.discount_time(t1, extrapolate=true) /
      self.discount_time(t2, extrapolate=true)
    return @curvebase.InterestRate::implied_rate(
      compound, result_day_counter, compounding, frequency, 0.0001,
    )
  }
  @base.ql_require(first < second, "first date later than second date")
  let compound = self.discount(first, extrapolate~) /
    self.discount(second, extrapolate~)
  @curvebase.InterestRate::implied_rate_between(
    compound, result_day_counter, compounding, frequency, first, second,
  )
}

///|
impl YieldTermStructure with fn forward_rate_period(
  self,
  date,
  period,
  result_day_counter,
  compounding,
  frequency?,
  extrapolate?,
) raise @base.QlError {
  let frequency = frequency.unwrap_or(@time.Annual)
  let extrapolate = extrapolate.unwrap_or(false)
  self.forward_rate_dates(
    date,
    date.add_period(period),
    result_day_counter,
    compounding,
    frequency~,
    extrapolate~,
  )
}

///|
impl YieldTermStructure with fn forward_rate_times(
  self,
  first_time,
  second_time,
  compounding,
  frequency?,
  extrapolate?,
) raise @base.QlError {
  let frequency = frequency.unwrap_or(@time.Annual)
  let extrapolate = extrapolate.unwrap_or(false)
  let mut t1 = first_time
  let mut t2 = second_time
  let compound = if t2 == t1 {
    @curvebase.TermStructure::base(self).check_range_time(self, t1, extrapolate)
    t1 = if t1 > 0.0001 / 2.0 { t1 - 0.0001 / 2.0 } else { 0.0 }
    t2 = t1 + 0.0001
    self.discount_time(t1, extrapolate=true) /
    self.discount_time(t2, extrapolate=true)
  } else {
    @base.ql_require(
      t2 > t1,
      "t1 (" + t1.to_string() + ") >= t2 (" + t2.to_string() + ")",
    )
    self.discount_time(t1, extrapolate~) / self.discount_time(t2, extrapolate~)
  }
  @curvebase.InterestRate::implied_rate(
    compound,
    @curvebase.TermStructure::day_counter(self),
    compounding,
    frequency,
    t2 - t1,
  )
}

///|
impl YieldTermStructure with fn update(self) {
  self.yield_base().term_structure().update()
  let reference_date = @curvebase.TermStructure::reference_date(self) catch {
    _ => return
  }
  self.yield_base().update_jumps(reference_date) catch {
    _ => ()
  }
}

///|
