// Ported from QuantLib v1.44 ql/termstructures/volatility/interpolatedsmilesection.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2015 Peter Caspers

///|
pub struct InterpolatedSmileSection {
  base_ : SmileSectionBase
  strikes_ : Array[Double]
  std_devs_ : Array[Double]
  std_dev_handles_ : Array[@observe.Handle[&@quotes.Quote]]
  atm_handle_ : @observe.Handle[&@quotes.Quote]?
  atm_level_ : Double
  interpolation_ : @interpolations.Interpolation
  vols_ : Array[Double]
  exercise_time_square_root_ : Double
  flat_strike_extrapolation_ : Bool
  quote_nodes_ : Array[@observe.Node]
  quote_revisions_ : Array[UInt64]
  mut calculated_ : Bool
  mut frozen_ : Bool
}

///|
pub fn InterpolatedSmileSection::new(
  exercise_time : Double,
  strikes : Array[Double],
  std_devs : Array[Double],
  atm_level : Double,
  interpolator? : @interpolations.InterpolationFactory,
  day_counter? : @time.DayCounter,
  volatility_type? : VolatilityType,
  shift? : Double,
  flat_strike_extrapolation~ : Bool = false,
) -> InterpolatedSmileSection raise @base.QlError {
  let base = SmileSectionBase::with_exercise_time(
    exercise_time,
    day_counter=day_counter.unwrap_or(default_day_counter()),
    volatility_type=volatility_type.unwrap_or(ShiftedLognormal),
    shift=shift.unwrap_or(0.0),
  )
  new_section(
    base,
    strikes,
    std_devs,
    [],
    None,
    atm_level,
    interpolator.unwrap_or(default_interpolator()),
    flat_strike_extrapolation,
  )
}

///|
pub fn InterpolatedSmileSection::with_expiry_date(
  exercise_date : @time.Date,
  strikes : Array[Double],
  std_devs : Array[Double],
  atm_level : Double,
  day_counter? : @time.DayCounter,
  reference_date~ : @time.Date = @base.null(),
  volatility_type? : VolatilityType,
  shift? : Double,
  interpolator? : @interpolations.InterpolationFactory,
  flat_strike_extrapolation~ : Bool = false,
) -> InterpolatedSmileSection raise @base.QlError {
  let base = SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter=day_counter.unwrap_or(
      @daycounters.Actual365Fixed::new().to_day_counter(),
    ),
    reference_date~,
    volatility_type=volatility_type.unwrap_or(ShiftedLognormal),
    shift=shift.unwrap_or(0.0),
  )
  new_section(
    base,
    strikes,
    std_devs,
    [],
    None,
    atm_level,
    interpolator.unwrap_or(default_interpolator()),
    flat_strike_extrapolation,
  )
}

///|
pub fn InterpolatedSmileSection::with_handles(
  exercise_time : Double,
  strikes : Array[Double],
  std_dev_handles : Array[@observe.Handle[&@quotes.Quote]],
  atm_handle : @observe.Handle[&@quotes.Quote],
  interpolator? : @interpolations.InterpolationFactory,
  day_counter? : @time.DayCounter,
  volatility_type? : VolatilityType,
  shift? : Double,
  flat_strike_extrapolation~ : Bool = false,
) -> InterpolatedSmileSection raise @base.QlError {
  let std_devs = Array::make(std_dev_handles.length(), 0.0)
  let base = SmileSectionBase::with_exercise_time(
    exercise_time,
    day_counter=day_counter.unwrap_or(default_day_counter()),
    volatility_type=volatility_type.unwrap_or(ShiftedLognormal),
    shift=shift.unwrap_or(0.0),
  )
  new_section(
    base,
    strikes,
    std_devs,
    std_dev_handles,
    Some(atm_handle),
    0.0,
    interpolator.unwrap_or(default_interpolator()),
    flat_strike_extrapolation,
  )
}

///|
pub fn InterpolatedSmileSection::with_expiry_date_and_handles(
  exercise_date : @time.Date,
  strikes : Array[Double],
  std_dev_handles : Array[@observe.Handle[&@quotes.Quote]],
  atm_handle : @observe.Handle[&@quotes.Quote],
  day_counter? : @time.DayCounter,
  reference_date~ : @time.Date = @base.null(),
  volatility_type? : VolatilityType,
  shift? : Double,
  interpolator? : @interpolations.InterpolationFactory,
  flat_strike_extrapolation~ : Bool = false,
) -> InterpolatedSmileSection raise @base.QlError {
  let std_devs = Array::make(std_dev_handles.length(), 0.0)
  let base = SmileSectionBase::with_exercise_date(
    exercise_date,
    day_counter=day_counter.unwrap_or(
      @daycounters.Actual365Fixed::new().to_day_counter(),
    ),
    reference_date~,
    volatility_type=volatility_type.unwrap_or(ShiftedLognormal),
    shift=shift.unwrap_or(0.0),
  )
  new_section(
    base,
    strikes,
    std_devs,
    std_dev_handles,
    Some(atm_handle),
    0.0,
    interpolator.unwrap_or(default_interpolator()),
    flat_strike_extrapolation,
  )
}

///|
fn default_day_counter() -> @time.DayCounter {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
fn default_interpolator() -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::with_update_flag((x, y, update) => {
    @interpolations.Linear::interpolate(x, y, update~)
  })
}

///|
fn new_section(
  base : SmileSectionBase,
  strikes : Array[Double],
  std_devs : Array[Double],
  handles : Array[@observe.Handle[&@quotes.Quote]],
  atm_handle : @observe.Handle[&@quotes.Quote]?,
  atm_level : Double,
  interpolator : @interpolations.InterpolationFactory,
  flat_strike_extrapolation : Bool,
) -> InterpolatedSmileSection raise @base.QlError {
  @base.ql_require(
    if handles.is_empty() {
      strikes.length() == std_devs.length()
    } else {
      handles.length() == strikes.length() && atm_handle is Some(_)
    },
    "strike and standard deviation sizes do not match",
  )
  @base.ql_require(strikes.length() >= 2, "not enough points to interpolate")
  for i in 1..<strikes.length() {
    @base.ql_require(
      strikes[i - 1] <= strikes[i],
      "Strikes have to be sorted in ascending order",
    )
  }
  let copied_strikes = strikes.copy()
  let copied_std_devs = std_devs.copy()
  let vols = Array::make(copied_strikes.length(), 0.0)
  let interpolation = @interpolations.interpolate_without_update(
    interpolator, copied_strikes, vols,
  )
  let nodes = handles.map(handle => @observe.Observable::node(handle))
  match atm_handle {
    Some(handle) => nodes.push(@observe.Observable::node(handle))
    None => ()
  }
  for node in nodes {
    base.node().register_with(node)
  }
  let revisions = nodes.map(node => node.verify())
  {
    base_: base,
    strikes_: copied_strikes,
    std_devs_: copied_std_devs,
    std_dev_handles_: handles,
    atm_handle_: atm_handle,
    atm_level_: atm_level,
    interpolation_: interpolation,
    vols_: vols,
    exercise_time_square_root_: base.exercise_time().sqrt(),
    flat_strike_extrapolation_: flat_strike_extrapolation,
    quote_nodes_: nodes,
    quote_revisions_: revisions,
    calculated_: false,
    frozen_: false,
  }
}

///|
pub fn InterpolatedSmileSection::perform_calculations(
  self : InterpolatedSmileSection,
) -> Unit raise @base.QlError {
  if self.std_dev_handles_.is_empty() {
    for i in 0..<self.strikes_.length() {
      self.vols_[i] = self.std_devs_[i] / self.exercise_time_square_root_
    }
  } else {
    for i in 0..<self.strikes_.length() {
      let stddev = @quotes.Quote::value(self.std_dev_handles_[i].get())
      self.vols_[i] = stddev / self.exercise_time_square_root_
    }
  }
  self.interpolation_.update()
  for i in 0..<self.quote_nodes_.length() {
    self.quote_revisions_[i] = self.quote_nodes_[i].verify()
  }
  self.calculated_ = true
}

///|
fn InterpolatedSmileSection::ensure_calculated(
  self : InterpolatedSmileSection,
) -> Unit raise @base.QlError {
  if self.frozen_ {
    return ()
  }
  let mut changed = false
  for i in 0..<self.quote_nodes_.length() {
    if self.quote_nodes_[i].verify() > self.quote_revisions_[i] {
      changed = true
    }
  }
  if !self.calculated_ || changed {
    self.perform_calculations()
  }
}

///|
pub fn InterpolatedSmileSection::variance_impl(
  self : InterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  let volatility = self.volatility_impl(strike)
  volatility * volatility * SmileSection::exercise_time(self)
}

///|
pub fn InterpolatedSmileSection::volatility_impl(
  self : InterpolatedSmileSection,
  strike : Double,
) -> Double raise @base.QlError {
  self.ensure_calculated()
  if self.flat_strike_extrapolation_ && strike < self.min_strike() {
    return self.interpolation_.call(self.min_strike(), allow_extrapolation=true)
  } else if self.flat_strike_extrapolation_ && strike > self.max_strike() {
    return self.interpolation_.call(self.max_strike(), allow_extrapolation=true)
  }
  self.interpolation_.call(strike, allow_extrapolation=true).max(0.0)
}

///|
pub fn InterpolatedSmileSection::min_strike(
  self : InterpolatedSmileSection,
) -> Double {
  self.strikes_[0]
}

///|
pub fn InterpolatedSmileSection::max_strike(
  self : InterpolatedSmileSection,
) -> Double {
  self.strikes_[self.strikes_.length() - 1]
}

///|
pub fn InterpolatedSmileSection::atm_level(
  self : InterpolatedSmileSection,
) -> Double raise @base.QlError {
  match self.atm_handle_ {
    Some(handle) => @quotes.Quote::value(handle.get())
    None => self.atm_level_
  }
}

///|
pub fn InterpolatedSmileSection::base(
  self : InterpolatedSmileSection,
) -> SmileSectionBase {
  self.base_
}

///|
pub fn InterpolatedSmileSection::update(
  self : InterpolatedSmileSection,
) -> Unit {
  if !self.frozen_ {
    self.calculated_ = false
  }
  self.base_.node().touch()
}

///|
pub fn InterpolatedSmileSection::freeze(
  self : InterpolatedSmileSection,
) -> Unit {
  self.frozen_ = true
}

///|
pub fn InterpolatedSmileSection::unfreeze(
  self : InterpolatedSmileSection,
) -> Unit {
  if self.frozen_ {
    self.frozen_ = false
    self.base_.node().touch()
  }
}

///|
impl @observe.Observable for InterpolatedSmileSection with fn node(self) {
  self.base_.node()
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn base(self) {
  self.base_
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn min_strike(self) {
  self.strikes_[0]
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn max_strike(self) {
  self.strikes_[self.strikes_.length() - 1]
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn atm_level(self) raise @base.QlError {
  self.atm_level()
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn volatility_impl(
  self,
  strike,
) raise @base.QlError {
  InterpolatedSmileSection::volatility_impl(self, strike)
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn variance_impl(
  self,
  strike,
) raise @base.QlError {
  InterpolatedSmileSection::variance_impl(self, strike)
}

///|
pub impl SmileSection for InterpolatedSmileSection with fn update(self) {
  self.calculated_ = false
  self.base_.node().touch()
}
