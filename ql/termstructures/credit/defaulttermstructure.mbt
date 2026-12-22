// Ported from QuantLib v1.44 ql/termstructures/defaulttermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/defaulttermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Chris Kenyon
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2009 Ferdinando Ametrano

///|
// D0239, K0056. Bootstrap helpers hold a type-erased TermStructure.
let default_probability_slot : Ref[&DefaultProbabilityTermStructure?] = Ref(
  None,
)

///|
pub fn publish_default_probability_term_structure(
  structure : &DefaultProbabilityTermStructure,
) -> Unit {
  default_probability_slot.val = Some(structure)
}

///|
pub fn as_default_probability_term_structure(
  structure : &@curvebase.TermStructure,
) -> &DefaultProbabilityTermStructure? {
  default_probability_slot.val = None
  @curvebase.TermStructure::publish_self(structure)
  let result = default_probability_slot.val
  default_probability_slot.val = None
  result
}

///|
/// Shared state for default-probability term structures.
pub struct DefaultProbabilityTermStructureBase {
  priv term_structure : @curvebase.TermStructureBase
  priv jumps_ : Array[@observe.Handle[&@quotes.Quote]]
  priv mut jump_dates_ : Array[@time.Date]
  priv mut jump_times_ : Array[Double]
  priv mut latest_reference_ : @time.Date
}

///|
pub(all) enum DefaultCurveDescription {
  SurvivalProbabilityCurve(@interpolations.InterpolationKind, Array[@time.Date])
  HazardRateCurve(@interpolations.InterpolationKind, Array[@time.Date])
  FlatHazardRate
}

///|
pub(open) trait DefaultProbabilityTermStructure: @curvebase.TermStructure {
  fn default_base(Self) -> DefaultProbabilityTermStructureBase
  fn curve_description(Self) -> DefaultCurveDescription? = _
  fn survival_probability_impl(Self, Double) -> Double raise @base.QlError
  fn default_density_impl(Self, Double) -> Double raise @base.QlError
  fn hazard_rate_impl(Self, Double) -> Double raise @base.QlError = _
  fn survival_probability(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn survival_probability_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn default_probability(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn default_probability_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn default_probability_between_dates(
    Self,
    @time.Date,
    @time.Date,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn default_probability_between_times(
    Self,
    Double,
    Double,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn default_density(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn default_density_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn hazard_rate(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn hazard_rate_time(Self, Double, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn jump_dates(Self) -> Array[@time.Date] = _
  fn jump_times(Self) -> Array[Double] raise @base.QlError = _
  fn update(Self) -> Unit raise @base.QlError = _
}

///|
impl DefaultProbabilityTermStructure with fn curve_description(_) {
  None
}

///|
pub fn DefaultProbabilityTermStructureBase::new(
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> DefaultProbabilityTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::new(day_counter?)
  let jumps = jumps.unwrap_or([]).copy()
  let base = {
    term_structure,
    jumps_: jumps,
    jump_dates_: jump_dates.unwrap_or([]).copy(),
    jump_times_: [],
    latest_reference_: @time.Date::min_date(),
  }
  if jumps.length() == 0 {
    @base.ql_require(
      base.jump_dates_.length() == 0,
      "mismatch between number of jumps (0) and jump dates (" +
      base.jump_dates_.length().to_string() +
      ")",
    )
  } else {
    let view = DefaultProbabilityConstructionView(base)
    let reference_date = @curvebase.TermStructure::reference_date(view)
    base.set_jumps(reference_date, date => {
      term_structure.day_counter().year_fraction(reference_date, date)
    })
  }
  for jump in jumps {
    term_structure.node.register_with(@observe.Observable::node(jump))
  }
  base
}

///|
pub fn DefaultProbabilityTermStructureBase::with_reference_date(
  reference_date : @time.Date,
  calendar? : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> DefaultProbabilityTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::with_reference_date(
    reference_date,
    calendar?,
    day_counter?,
  )
  let jumps = jumps.unwrap_or([]).copy()
  let base = {
    term_structure,
    jumps_: jumps,
    jump_dates_: jump_dates.unwrap_or([]).copy(),
    jump_times_: [],
    latest_reference_: @time.Date::min_date(),
  }
  base.set_jumps(reference_date, date => {
    term_structure.day_counter().year_fraction(reference_date, date)
  })
  for jump in jumps {
    term_structure.node.register_with(@observe.Observable::node(jump))
  }
  base
}

///|
pub fn DefaultProbabilityTermStructureBase::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  day_counter? : @time.DayCounter,
  jumps? : Array[@observe.Handle[&@quotes.Quote]],
  jump_dates? : Array[@time.Date],
) -> DefaultProbabilityTermStructureBase raise @base.QlError {
  let term_structure = @curvebase.TermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    day_counter?,
  )
  let jumps = jumps.unwrap_or([]).copy()
  let base = {
    term_structure,
    jumps_: jumps,
    jump_dates_: jump_dates.unwrap_or([]).copy(),
    jump_times_: [],
    latest_reference_: @time.Date::min_date(),
  }
  let view = DefaultProbabilityConstructionView(base)
  let reference_date = @curvebase.TermStructure::reference_date(view)
  base.set_jumps(reference_date, date => {
    term_structure.day_counter().year_fraction(reference_date, date)
  })
  for jump in jumps {
    term_structure.node.register_with(@observe.Observable::node(jump))
  }
  base
}

///|
/// Provides reference-date dispatch while the abstract C++ base is being
/// constructed.
priv struct DefaultProbabilityConstructionView(
  DefaultProbabilityTermStructureBase,
)

///|
impl @observe.Observable for DefaultProbabilityConstructionView with fn node(
  self,
) {
  self.0.term_structure.node
}

///|
impl @curvebase.TermStructure for DefaultProbabilityConstructionView with fn base(
  self,
) {
  self.0.term_structure
}

///|
impl @curvebase.TermStructure for DefaultProbabilityConstructionView with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub fn DefaultProbabilityTermStructureBase::term_structure(
  self : DefaultProbabilityTermStructureBase,
) -> @curvebase.TermStructureBase {
  self.term_structure
}

///|
/// Returns the jump dates, exposed for derived curves as protected C++ state.
pub fn DefaultProbabilityTermStructureBase::jump_dates(
  self : DefaultProbabilityTermStructureBase,
) -> Array[@time.Date] {
  self.jump_dates_.copy()
}

///|
/// Returns the jump times, exposed for derived curves as protected C++ state.
pub fn DefaultProbabilityTermStructureBase::jump_times(
  self : DefaultProbabilityTermStructureBase,
) -> Array[Double] {
  self.jump_times_.copy()
}

///|
/// Rebuilds jump times after a moving reference date changes.
pub fn DefaultProbabilityTermStructureBase::update_jumps(
  self : DefaultProbabilityTermStructureBase,
  curve : &DefaultProbabilityTermStructure,
) -> Unit raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  if reference_date != self.latest_reference_ {
    self.set_jumps(reference_date, date => {
      @curvebase.TermStructure::time_from_reference(curve, date)
    })
  }
}

///|
/// Calculates the survival adjustment from jumps. This corresponds to the
/// protected jump handling used by the C++ implementation.
pub fn DefaultProbabilityTermStructureBase::jump_effect(
  self : DefaultProbabilityTermStructureBase,
  time : Double,
) -> Double raise @base.QlError {
  let mut effect = 1.0
  for index in 0..<self.jumps_.length() {
    let jump_time = self.jump_times_[index]
    if jump_time > 0.0 && jump_time < time {
      let quote = self.jumps_[index].get()
      @base.ql_require(
        quote.is_valid(),
        "invalid " + Show::to_string(@base.ordinal(index + 1)) + " jump quote",
      )
      let value = @quotes.Quote::value(quote)
      @base.ql_require(
        value > 0.0 && value <= 1.0,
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
/// Sets jump dates and times, protected in the C++ base class.
fn DefaultProbabilityTermStructureBase::set_jumps(
  self : DefaultProbabilityTermStructureBase,
  reference_date : @time.Date,
  time_from_reference : (@time.Date) -> Double raise @base.QlError,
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
    times[index] = time_from_reference(self.jump_dates_[index])
  }
  self.jump_times_ = times
  self.latest_reference_ = reference_date
}

///|
impl DefaultProbabilityTermStructure with fn survival_probability(
  self,
  date,
  extrapolate?,
) raise @base.QlError {
  self.survival_probability_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate=extrapolate.unwrap_or(false),
  )
}

///|
impl DefaultProbabilityTermStructure with fn survival_probability_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  self.default_base().update_jumps(self)
  self
  .default_base()
  .term_structure()
  .check_range_time(self, time, extrapolate.unwrap_or(false))
  self.default_base().jump_effect(time) * self.survival_probability_impl(time)
}

///|
impl DefaultProbabilityTermStructure with fn default_probability(
  self,
  date,
  extrapolate?,
) raise @base.QlError {
  1.0 -
  self.survival_probability(date, extrapolate=extrapolate.unwrap_or(false))
}

///|
impl DefaultProbabilityTermStructure with fn default_probability_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  1.0 -
  self.survival_probability_time(time, extrapolate=extrapolate.unwrap_or(false))
}

///|
impl DefaultProbabilityTermStructure with fn default_probability_between_dates(
  self,
  initial_date,
  final_date,
  extrapolate?,
) raise @base.QlError {
  @base.ql_require(
    initial_date <= final_date,
    "initial date (" +
    Show::to_string(initial_date) +
    ") later than final date (" +
    Show::to_string(final_date) +
    ")",
  )
  let initial_probability = if initial_date <
    @curvebase.TermStructure::reference_date(self) {
    0.0
  } else {
    self.default_probability(
      initial_date,
      extrapolate=extrapolate.unwrap_or(false),
    )
  }
  self.default_probability(final_date, extrapolate=extrapolate.unwrap_or(false)) -
  initial_probability
}

///|
impl DefaultProbabilityTermStructure with fn default_probability_between_times(
  self,
  initial_time,
  final_time,
  extrapolate?,
) raise @base.QlError {
  @base.ql_require(
    initial_time <= final_time,
    "initial time (" +
    initial_time.to_string() +
    ") later than final time (" +
    final_time.to_string() +
    ")",
  )
  let initial_probability = if initial_time < 0.0 {
    0.0
  } else {
    self.default_probability_time(
      initial_time,
      extrapolate=extrapolate.unwrap_or(false),
    )
  }
  self.default_probability_time(
    final_time,
    extrapolate=extrapolate.unwrap_or(false),
  ) -
  initial_probability
}

///|
impl DefaultProbabilityTermStructure with fn default_density(
  self,
  date,
  extrapolate?,
) raise @base.QlError {
  self.default_density_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate=extrapolate.unwrap_or(false),
  )
}

///|
impl DefaultProbabilityTermStructure with fn default_density_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  self.default_base().update_jumps(self)
  self
  .default_base()
  .term_structure()
  .check_range_time(self, time, extrapolate.unwrap_or(false))
  self.default_density_impl(time)
}

///|
impl DefaultProbabilityTermStructure with fn hazard_rate(
  self,
  date,
  extrapolate?,
) raise @base.QlError {
  self.hazard_rate_time(
    @curvebase.TermStructure::time_from_reference(self, date),
    extrapolate=extrapolate.unwrap_or(false),
  )
}

///|
impl DefaultProbabilityTermStructure with fn hazard_rate_time(
  self,
  time,
  extrapolate?,
) raise @base.QlError {
  self.default_base().update_jumps(self)
  self
  .default_base()
  .term_structure()
  .check_range_time(self, time, extrapolate.unwrap_or(false))
  self.hazard_rate_impl(time)
}

///|
impl DefaultProbabilityTermStructure with fn hazard_rate_impl(self, time) raise @base.QlError {
  let survival = self.survival_probability_time(time, extrapolate=true)
  if survival == 0.0 {
    0.0
  } else {
    self.default_density_time(time, extrapolate=true) / survival
  }
}

///|
impl DefaultProbabilityTermStructure with fn jump_dates(self) {
  self.default_base().jump_dates()
}

///|
impl DefaultProbabilityTermStructure with fn jump_times(self) raise @base.QlError {
  self.default_base().update_jumps(self)
  self.default_base().jump_times()
}

///|
impl DefaultProbabilityTermStructure with fn update(self) raise @base.QlError {
  @curvebase.TermStructure::update(self)
  self.default_base().update_jumps(self)
}
