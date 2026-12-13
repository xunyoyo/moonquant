// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletadapter.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/optionlet/strippedoptionletadapter.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Katiuscia Manzoni
// Copyright (C) 2015 Peter Caspers

///|
/// Converts stripped optionlet rows into an optionlet volatility structure.
pub struct StrippedOptionletAdapter {
  priv optionlet_base_ : @optionlet.OptionletVolatilityStructureBase
  priv lazy_base_ : @observe.LazyObjectBase
  priv source_ : &StrippedOptionletBase
  priv n_interpolations_ : Int32
  priv mut strike_interpolations_ : Array[StrikeInterpolation]
}

///|
/// LinearInterpolation caches interval slopes but retains iterators to x and y.
priv struct StrikeInterpolation {
  strikes : ArrayView[Double]
  vols : ArrayView[Double]
  slopes : Array[Double]
}

///|
fn StrikeInterpolation::new(
  strikes : ArrayView[Double],
  vols : ArrayView[Double],
) -> StrikeInterpolation raise @base.QlError {
  let count = strikes.length()
  @base.ql_require(vols.length() >= count, "not enough y values")
  @base.ql_require(
    count >= 2,
    "not enough points to interpolate: at least 2 required, \{count} provided",
  )
  let slopes = Array::makei(count - 1, i => {
    (vols[i + 1] - vols[i]) / (strikes[i + 1] - strikes[i])
  })
  { strikes, vols, slopes, }
}

///|
fn StrikeInterpolation::value(
  self : StrikeInterpolation,
  strike : Double,
) -> Double {
  // Locate the interval on the live grid, extrapolating on its end segments.
  let i = for lo = 0, hi = self.strikes.length() - 1; hi - lo > 1; {
    let mid = lo + (hi - lo) / 2
    if strike < self.strikes[mid] {
      continue lo, mid
    }
    continue mid, hi
  } nobreak {
    lo
  }
  self.vols[i] + (strike - self.strikes[i]) * self.slopes[i]
}

///|
pub fn StrippedOptionletAdapter::new(
  source : &StrippedOptionletBase,
) -> StrippedOptionletAdapter raise @base.QlError {
  let optionlet_base = @optionlet.OptionletVolatilityStructureBase::with_settlement_days(
    source.checked_settlement_days().reinterpret_as_int(),
    source.calendar(),
    source.business_day_convention(),
    day_counter=source.day_counter(),
  )
  let lazy_base = @observe.LazyObjectBase::new()
  lazy_base
  .node()
  .register_with(optionlet_base.volatility_base().term_structure().node)
  lazy_base.node().register_with(@observe.Observable::node(source))
  {
    optionlet_base_: optionlet_base,
    lazy_base_: lazy_base,
    source_: source,
    n_interpolations_: source.optionlet_maturities(),
    strike_interpolations_: [],
  }
}

///|
pub fn StrippedOptionletAdapter::optionlet_stripper(
  self : StrippedOptionletAdapter,
) -> &OptionletStripper? {
  self.source_.as_optionlet_stripper()
}

///|
pub fn StrippedOptionletAdapter::perform_calculations(
  self : StrippedOptionletAdapter,
) -> Unit raise @base.QlError {
  let interpolations = Array(capacity=self.n_interpolations_)
  for i in 0..<self.n_interpolations_ {
    let strikes = self.source_.checked_optionlet_strikes(i)
    let vols = self.source_.optionlet_volatilities(i)
    interpolations.push(StrikeInterpolation::new(strikes, vols))
  }
  self.strike_interpolations_ = interpolations
}

///|
fn StrippedOptionletAdapter::volatility_impl_time(
  self : StrippedOptionletAdapter,
  length : Double,
  strike : Double,
) -> Double raise @base.QlError {
  // Narrow the lazy calculation's error at the trait boundary (K0057).
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
  let vols = self.strike_interpolations_.map(interpolation => {
    interpolation.value(strike)
  })
  let times = self.source_.optionlet_fixing_times().to_owned()
  // The interpolation checks that there are enough volatility samples for
  // the time grid before indexing them (D0317).
  @interpolations.LinearInterpolation::new(times, vols).call(
    length,
    allow_extrapolation=true,
  )
}

///|
/// Uses the first row's strike grid, as in QuantLib v1.44.
fn StrippedOptionletAdapter::smile_section_impl_time(
  self : StrippedOptionletAdapter,
  time : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  let strikes = self.first_strike_row().to_owned()
  let stddevs = strikes.map(strike => {
    self.volatility_impl_time(time, strike) * time.sqrt()
  })
  let boundary = if strikes.length() >= 4 {
    @interpolations.Lagrange
  } else {
    @interpolations.SecondDerivative
  }
  let cubic = @interpolations.Cubic::new(
    approximation=@interpolations.Spline,
    monotonic=false,
    left_condition=boundary,
    left_condition_value=0.0,
    right_condition=boundary,
    right_condition_value=0.0,
  )
  // The C++ value constructor stores SimpleQuotes, including the null ATM
  // quote. Using handles preserves its error when that ATM level is read.
  @volatility.InterpolatedSmileSection::with_handles(
    time,
    strikes,
    stddevs.map(@quotes.make_quote_handle),
    @quotes.make_quote_handle(@base.null()),
    interpolator=@interpolations.InterpolationFactory::with_update_flag((
      x,
      y,
      update,
    ) => cubic.interpolate(x, y, update~)),
    volatility_type=self.volatility_type(),
    shift=self.displacement(),
  )
}

///|
pub fn StrippedOptionletAdapter::max_date_checked(
  self : StrippedOptionletAdapter,
) -> @time.Date raise @base.QlError {
  let dates = self.source_.optionlet_fixing_dates()
  // D0317: C++ back() on an empty fixing-date vector is undefined.
  @base.ql_require(
    !dates.is_empty(),
    "StrippedOptionletAdapter::maxDate: empty fixing dates",
  )
  dates[dates.length() - 1]
}

///|
pub fn StrippedOptionletAdapter::max_date(
  self : StrippedOptionletAdapter,
) -> @time.Date {
  // K0059: the inherited TermStructure slot cannot raise.
  self.max_date_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn StrippedOptionletAdapter::min_strike(
  self : StrippedOptionletAdapter,
) -> Double {
  // K0059: the inherited VolatilityTermStructure slot cannot raise.
  self.min_strike_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn StrippedOptionletAdapter::min_strike_checked(
  self : StrippedOptionletAdapter,
) -> Double raise @base.QlError {
  self.first_strike_row()[0]
}

///|
pub fn StrippedOptionletAdapter::max_strike(
  self : StrippedOptionletAdapter,
) -> Double {
  // K0059: the inherited VolatilityTermStructure slot cannot raise.
  self.max_strike_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn StrippedOptionletAdapter::max_strike_checked(
  self : StrippedOptionletAdapter,
) -> Double raise @base.QlError {
  let strikes = self.first_strike_row()
  strikes[strikes.length() - 1]
}

///|
fn StrippedOptionletAdapter::first_strike_row(
  self : StrippedOptionletAdapter,
) -> ArrayView[Double] raise @base.QlError {
  // D0317: optionletStrikes(0) and front()/back() require a nonempty first row.
  @base.ql_require(
    self.n_interpolations_ > 0,
    "StrippedOptionletAdapter: no optionlet strike rows",
  )
  let strikes = self.source_.checked_optionlet_strikes(0)
  @base.ql_require(
    !strikes.is_empty(),
    "StrippedOptionletAdapter: empty first strike row",
  )
  strikes
}

///|
pub fn StrippedOptionletAdapter::volatility_type(
  self : StrippedOptionletAdapter,
) -> @volatility.VolatilityType {
  self.source_.volatility_type()
}

///|
pub fn StrippedOptionletAdapter::displacement(
  self : StrippedOptionletAdapter,
) -> Double {
  self.source_.displacement()
}

///|
pub fn StrippedOptionletAdapter::update(
  self : StrippedOptionletAdapter,
) -> Unit {
  self.optionlet_base_.volatility_base().term_structure().update()
  self.lazy_base_.update()
}

///|
pub fn StrippedOptionletAdapter::deep_update(
  self : StrippedOptionletAdapter,
) -> Unit {
  @observe.LazyObjectBehavior::update(self.source_)
  self.update()
}

///|
fn StrippedOptionletAdapter::check_date(
  self : StrippedOptionletAdapter,
  date : @time.Date,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(self)
  @base.ql_require(
    date >= reference_date,
    "date (\{date}) before reference date (\{reference_date})",
  )
  if extrapolate || @curvebase.TermStructure::allows_extrapolation(self) {
    return
  }
  // Use the checked bound so source calculation errors reach date-based callers.
  let max_date = self.max_date_checked()
  @base.ql_require(
    date <= max_date,
    "date (\{date}) is past max curve date (\{max_date})",
  )
}

///|
fn StrippedOptionletAdapter::check_strike(
  self : StrippedOptionletAdapter,
  strike : Double,
  extrapolate : Bool,
) -> Unit raise @base.QlError {
  if extrapolate || @curvebase.TermStructure::allows_extrapolation(self) {
    return
  }
  let strikes = self.first_strike_row()
  let min_strike = strikes[0]
  let max_strike = strikes[strikes.length() - 1]
  @base.ql_require(
    strike >= min_strike && strike <= max_strike,
    "strike (\{strike}) is outside the curve domain [\{min_strike},\{max_strike}]",
  )
}

///|
pub impl @observe.Observable for StrippedOptionletAdapter with fn node(self) {
  self.lazy_base_.node()
}

///|
pub impl @observe.LazyObjectBehavior for StrippedOptionletAdapter with fn base(
  self,
) {
  self.lazy_base_
}

///|
pub impl @observe.LazyObjectBehavior for StrippedOptionletAdapter with fn perform_calculations(
  self,
) {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for StrippedOptionletAdapter with fn update(
  self,
) {
  self.update()
}

///|
pub impl @observe.LazyObjectBehavior for StrippedOptionletAdapter with fn deep_update(
  self,
) {
  self.deep_update()
}

///|
pub impl @curvebase.TermStructure for StrippedOptionletAdapter with fn base(
  self,
) {
  self.optionlet_base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for StrippedOptionletAdapter with fn max_date(
  self,
) {
  self.max_date()
}

///|
pub impl @curvebase.TermStructure for StrippedOptionletAdapter with fn max_time(
  self,
) {
  @curvebase.TermStructure::time_from_reference(self, self.max_date_checked())
}

///|
pub impl @curvebase.TermStructure for StrippedOptionletAdapter with fn update(
  self,
) {
  self.update()
}

///|
pub impl @volatility.VolatilityTermStructure for StrippedOptionletAdapter with fn volatility_base(
  self,
) {
  self.optionlet_base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for StrippedOptionletAdapter with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for StrippedOptionletAdapter with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn optionlet_base(
  self,
) {
  self.optionlet_base_
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn volatility_impl_time(
  self,
  time,
  strike,
) {
  self.volatility_impl_time(time, strike)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn smile_section_impl_time(
  self,
  time,
) {
  self.smile_section_impl_time(time)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn volatility_date(
  self,
  date,
  strike,
  extrapolate?,
) {
  let extrapolate = extrapolate.unwrap_or(false)
  self.check_date(date, extrapolate)
  self.check_strike(strike, extrapolate)
  @optionlet.OptionletVolatilityStructure::volatility_impl_date(
    self, date, strike,
  )
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn volatility_time(
  self,
  time,
  strike,
  extrapolate?,
) {
  let extrapolate = extrapolate.unwrap_or(false)
  self.optionlet_base_
  .volatility_base()
  .term_structure()
  .check_range_time(self, time, extrapolate)
  self.check_strike(strike, extrapolate)
  self.volatility_impl_time(time, strike)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn smile_section_date(
  self,
  date,
  extrapolate?,
) {
  self.check_date(date, extrapolate.unwrap_or(false))
  @optionlet.OptionletVolatilityStructure::smile_section_impl_date(self, date)
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn volatility_type(
  self,
) {
  self.volatility_type()
}

///|
pub impl @optionlet.OptionletVolatilityStructure for StrippedOptionletAdapter with fn displacement(
  self,
) {
  self.displacement()
}
