// Ported from QuantLib v1.44 ql/experimental/volatility/abcdatmvolcurve.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/abcdatmvolcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2007 Ferdinando Ametrano

///|
pub struct AbcdAtmVolCurve {
  priv base_ : @equityfx.BlackVolTermStructureBase
  priv lazy_base_ : @observe.LazyObjectBase
  priv option_tenors_ : Array[@time.Period]
  priv mut actual_option_tenors_ : Array[@time.Period]
  priv mut option_dates_ : Array[@time.Date]
  priv mut option_times_ : Array[Double]
  priv mut actual_option_times_ : Array[Double]
  priv vol_handles_ : Array[@observe.Handle[&@quotes.Quote]]
  priv inclusion_ : Array[Bool]
  priv mut vols_ : Array[Double]
  priv mut actual_vols_ : Array[Double]
  priv mut interpolation_ : @parametric.AbcdInterpolation?
  priv mut revision_ : UInt64
  priv mut cached_evaluation_date_ : @time.Date?
  priv mut cached_interpolation_date_ : @time.Date?
}

///|
pub fn AbcdAtmVolCurve::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  option_tenors : Array[@time.Period],
  vol_handles : Array[@observe.Handle[&@quotes.Quote]],
  inclusion_in_interpolation~ : Array[Bool] = [true],
  business_day_convention~ : @time.BusinessDayConvention = @time.Following,
  day_counter? : @time.DayCounter,
) -> AbcdAtmVolCurve raise @base.QlError {
  @base.ql_require(!option_tenors.is_empty(), "empty option tenor vector")
  @base.ql_require(
    option_tenors.length() == vol_handles.length(),
    "mismatch between number of option tenors and number of volatilities",
  )
  @base.ql_require(option_tenors[0].length() > 0, "negative first option tenor")
  for i in 1..<option_tenors.length() {
    @base.ql_require(
      option_tenors[i - 1].less_than(option_tenors[i]),
      "non increasing option tenor at index {i}",
    )
  }
  let inclusion = if inclusion_in_interpolation.length() == 1 {
    Array::make(option_tenors.length(), inclusion_in_interpolation[0])
  } else {
    @base.ql_require(
      inclusion_in_interpolation.length() == option_tenors.length(),
      "mismatch between number of option tenors and number of inclusion flags",
    )
    inclusion_in_interpolation.copy()
  }
  let dc = day_counter.unwrap_or(
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let base = @equityfx.BlackVolTermStructureBase::with_settlement_days(
    settlement_days,
    calendar,
    business_day_convention~,
    day_counter=dc,
  )
  let curve = {
    base_: base,
    lazy_base_: @observe.LazyObjectBase::new(),
    option_tenors_: option_tenors.map(tenor => tenor.copy()),
    actual_option_tenors_: [],
    option_dates_: [],
    option_times_: [],
    actual_option_times_: [],
    vol_handles_: vol_handles.copy(),
    inclusion_: inclusion,
    vols_: Array::make(vol_handles.length(), 0.0),
    actual_vols_: [],
    interpolation_: None,
    revision_: 0UL,
    cached_evaluation_date_: @observe.Settings::current().evaluation_date(),
    cached_interpolation_date_: @observe.Settings::current().evaluation_date(),
  }
  let node = @observe.Observable::node(curve)
  @observe.LazyObjectBehavior::base(curve)
  .node()
  .register_with(@observe.Settings::node())
  for handle in vol_handles {
    node.register_with(@observe.Observable::node(handle))
  }
  curve.rebuild_dates(false)
  curve.refresh()
  curve.revision_ = node.verify()
  curve
}

///|
fn AbcdAtmVolCurve::rebuild_dates(
  self : AbcdAtmVolCurve,
  clear_actual_tenors : Bool,
) -> Unit raise @base.QlError {
  let dates = []
  let times = []
  if clear_actual_tenors {
    self.actual_option_tenors_ = []
  }
  let actual_times = []
  for i, tenor in self.option_tenors_ {
    let date = @vol_base.VolatilityTermStructure::option_date_from_tenor(
      self, tenor,
    )
    let time = @curvebase.TermStructure::time_from_reference(self, date)
    dates.push(date)
    times.push(time)
    if self.inclusion_[i] {
      self.actual_option_tenors_.push(tenor.copy())
      actual_times.push(time)
    }
  }
  self.option_dates_ = dates
  self.option_times_ = times
  self.actual_option_times_ = actual_times
}

///|
fn AbcdAtmVolCurve::sync_dates(
  self : AbcdAtmVolCurve,
) -> Unit raise @base.QlError {
  let evaluation_date = @observe.Settings::current().evaluation_date()
  if evaluation_date != self.cached_evaluation_date_ {
    self.rebuild_dates(false)
    self.cached_evaluation_date_ = evaluation_date
  }
}

///|
fn AbcdAtmVolCurve::ensure_interpolation_current(
  self : AbcdAtmVolCurve,
) -> Unit raise @base.QlError {
  self.sync_dates()
  if @observe.Settings::current().evaluation_date() !=
    self.cached_interpolation_date_ {
    self.ensure_calculated()
  }
}

///|
fn AbcdAtmVolCurve::refresh(self : AbcdAtmVolCurve) -> Unit raise @base.QlError {
  let vols = []
  let actual_vols = []
  for i, handle in self.vol_handles_ {
    let vol = @quotes.Quote::value(handle.get())
    vols.push(vol)
    if self.inclusion_[i] {
      actual_vols.push(vol)
    }
  }
  self.vols_ = vols
  self.actual_vols_ = actual_vols
  @base.ql_require(
    actual_vols.length() >= 2,
    "not enough points to interpolate",
  )
  self.interpolation_ = Some(
    @parametric.AbcdInterpolation::new(self.actual_option_times_, actual_vols),
  )
  self.revision_ = @observe.Observable::node(self).verify()
}

///|
fn AbcdAtmVolCurve::ensure_calculated(
  self : AbcdAtmVolCurve,
) -> Unit raise @base.QlError {
  @base.ql_wrap(() => @observe.LazyObjectBehavior::calculate(self))
}

///|
pub fn AbcdAtmVolCurve::perform_calculations(
  self : AbcdAtmVolCurve,
) -> Unit raise @base.QlError {
  self.sync_dates()
  let vols = []
  let actual_vols = []
  for i, handle in self.vol_handles_ {
    let vol = @quotes.Quote::value(handle.get())
    vols.push(vol)
    if self.inclusion_[i] {
      actual_vols.push(vol)
    }
  }
  self.vols_ = vols
  self.actual_vols_ = actual_vols
  self.interpolation_ = Some(
    @parametric.AbcdInterpolation::new(
      self.actual_option_times_,
      actual_vols,
      update=false,
    ),
  )
  self.interpolation_.unwrap().update()
  self.cached_interpolation_date_ = @observe.Settings::current().evaluation_date()
}

///|
/// K0001 maps the acyclic visitor to a typed callback.
pub fn AbcdAtmVolCurve::accept(
  self : AbcdAtmVolCurve,
  visitor : @observe.Visitor[AbcdAtmVolCurve],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn AbcdAtmVolCurve::update(
  self : AbcdAtmVolCurve,
) -> Unit raise @base.QlError {
  self.sync_dates()
  self.base_.volatility_base().term_structure().update()
  self.lazy_base_.update()
}

///|
pub fn AbcdAtmVolCurve::k(
  self : AbcdAtmVolCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().k_values()
}

///|
pub fn AbcdAtmVolCurve::k_at(
  self : AbcdAtmVolCurve,
  time : Double,
) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().k_at(time, self.actual_option_times_)
}

///|
pub fn AbcdAtmVolCurve::a(self : AbcdAtmVolCurve) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().a()
}

///|
pub fn AbcdAtmVolCurve::b(self : AbcdAtmVolCurve) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().b()
}

///|
pub fn AbcdAtmVolCurve::c(self : AbcdAtmVolCurve) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().c()
}

///|
pub fn AbcdAtmVolCurve::d(self : AbcdAtmVolCurve) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().d()
}

///|
pub fn AbcdAtmVolCurve::rms_error(
  self : AbcdAtmVolCurve,
) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().rms_error()
}

///|
pub fn AbcdAtmVolCurve::max_error(
  self : AbcdAtmVolCurve,
) -> Double raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().max_error()
}

///|
pub fn AbcdAtmVolCurve::end_criteria(
  self : AbcdAtmVolCurve,
) -> @optimization.Type raise @base.QlError {
  self.ensure_interpolation_current()
  self.interpolation_.unwrap().end_criteria()
}

///|
pub fn AbcdAtmVolCurve::max_date(self : AbcdAtmVolCurve) -> @time.Date {
  self.max_date_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn AbcdAtmVolCurve::max_date_checked(
  self : AbcdAtmVolCurve,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  self.sync_dates()
  self.option_dates_[self.option_dates_.length() - 1]
}

///|
pub fn AbcdAtmVolCurve::min_strike(_self : AbcdAtmVolCurve) -> Double {
  @base.QL_MIN_REAL
}

///|
pub fn AbcdAtmVolCurve::max_strike(_self : AbcdAtmVolCurve) -> Double {
  @base.QL_MAX_REAL
}

///|
/// C++ const-vector accessors return copies, following K0033.
pub fn AbcdAtmVolCurve::option_tenors(
  self : AbcdAtmVolCurve,
) -> Array[@time.Period] {
  self.option_tenors_.map(tenor => tenor.copy())
}

///|
pub fn AbcdAtmVolCurve::option_tenors_in_interpolation(
  self : AbcdAtmVolCurve,
) -> Array[@time.Period] {
  self.option_tenors_in_interpolation_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn AbcdAtmVolCurve::option_tenors_in_interpolation_checked(
  self : AbcdAtmVolCurve,
) -> Array[@time.Period] raise @base.QlError {
  self.sync_dates()
  self.actual_option_tenors_.map(tenor => tenor.copy())
}

///|
pub fn AbcdAtmVolCurve::option_dates(
  self : AbcdAtmVolCurve,
) -> Array[@time.Date] {
  self.option_dates_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn AbcdAtmVolCurve::option_dates_checked(
  self : AbcdAtmVolCurve,
) -> Array[@time.Date] raise @base.QlError {
  self.sync_dates()
  self.option_dates_.copy()
}

///|
pub fn AbcdAtmVolCurve::option_times(self : AbcdAtmVolCurve) -> Array[Double] {
  self.option_times_checked() catch {
    error => abort(error.message())
  }
}

///|
pub fn AbcdAtmVolCurve::option_times_checked(
  self : AbcdAtmVolCurve,
) -> Array[Double] raise @base.QlError {
  self.ensure_interpolation_current()
  self.option_times_.copy()
}

///|
pub impl @observe.Observable for AbcdAtmVolCurve with fn node(self) {
  self.lazy_base_.node()
}

///|
pub impl @observe.LazyObjectBehavior for AbcdAtmVolCurve with fn base(self) {
  self.lazy_base_
}

///|
pub impl @observe.LazyObjectBehavior for AbcdAtmVolCurve with fn perform_calculations(
  self,
) raise {
  self.perform_calculations()
}

///|
pub impl @observe.LazyObjectBehavior for AbcdAtmVolCurve with fn update(self) {
  AbcdAtmVolCurve::update(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for AbcdAtmVolCurve with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for AbcdAtmVolCurve with fn max_date(self) {
  AbcdAtmVolCurve::max_date(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for AbcdAtmVolCurve with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @vol_base.VolatilityTermStructure for AbcdAtmVolCurve with fn min_strike(
  self,
) {
  AbcdAtmVolCurve::min_strike(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for AbcdAtmVolCurve with fn max_strike(
  self,
) {
  AbcdAtmVolCurve::max_strike(self)
}

///|
pub impl BlackAtmVolCurve for AbcdAtmVolCurve with fn atm_variance_impl(
  self,
  time,
) raise @base.QlError {
  let vol = BlackAtmVolCurve::atm_vol_impl(self, time)
  vol * vol * time
}

///|
pub impl BlackAtmVolCurve for AbcdAtmVolCurve with fn atm_vol_impl(self, time) raise @base.QlError {
  self.ensure_interpolation_current()
  self.k_at(time) *
  self.interpolation_.unwrap().call(time, allow_extrapolation=true)
}

///|
pub impl BlackAtmVolCurve for AbcdAtmVolCurve with fn accept(self, visitor) raise {
  (visitor.visit)(self)
}
