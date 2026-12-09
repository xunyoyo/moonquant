// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/capfloortermvolsurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/capfloor/capfloortermvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Katiuscia Manzoni

///|
/// Cap/floor volatilities interpolated over both strike and option time.
pub struct CapFloorTermVolSurface {
  priv base_ : CapFloorTermVolatilityStructureBase
  priv option_tenors_ : Array[@time.Period]
  priv mut option_dates_ : Array[@time.Date]
  priv mut option_times_ : Array[Double]
  priv strikes_ : Array[Double]
  priv vol_handles_ : Array[Array[@observe.Handle[&@quotes.Quote]]]
  priv vols_ : @linear_algebra.Matrix
  priv mut interpolation_ : @interpolations.Interpolation2D
  priv mut quote_revision_ : UInt64
  priv mut option_reference_date_ : @time.Date?
}

///|
fn CapFloorTermVolSurface::validate_inputs(
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  volatility_rows : Int32,
  volatility_columns : Int32,
) -> Unit raise @base.QlError {
  @base.ql_require(!option_tenors.is_empty(), "empty option tenor vector")
  @base.ql_require(
    option_tenors.length() == volatility_rows,
    "mismatch between number of option tenors (" +
    option_tenors.length().to_string() +
    ") and number of volatility rows (" +
    volatility_rows.to_string() +
    ")",
  )
  let zero = @time.Period::new(0, @time.Days)
  @base.ql_require(
    option_tenors[0].greater_than(zero),
    "negative first option tenor: " + option_tenors[0].format_short(),
  )
  for i in 1..<option_tenors.length() {
    @base.ql_require(
      option_tenors[i].greater_than(option_tenors[i - 1]),
      "non increasing option tenor at index " + i.to_string(),
    )
  }
  @base.ql_require(
    strikes.length() == volatility_columns,
    "mismatch between strikes (" +
    strikes.length().to_string() +
    ") and vol columns (" +
    volatility_columns.to_string() +
    ")",
  )
  for j in 1..<strikes.length() {
    @base.ql_require(
      strikes[j - 1] < strikes[j],
      "non increasing strikes at index " + j.to_string(),
    )
  }
}

///|
fn CapFloorTermVolSurface::from_handles(
  base : CapFloorTermVolatilityStructureBase,
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  vol_handles : Array[Array[@observe.Handle[&@quotes.Quote]]],
) -> CapFloorTermVolSurface raise @base.QlError {
  let row_count = vol_handles.length()
  let column_count = if row_count == 0 { 0 } else { vol_handles[0].length() }
  CapFloorTermVolSurface::validate_inputs(
    option_tenors, strikes, row_count, column_count,
  )
  for i in 0..<row_count {
    @base.ql_require(
      vol_handles[i].length() == strikes.length(),
      "volatility row " +
      (i + 1).to_string() +
      " has size " +
      vol_handles[i].length().to_string() +
      " instead of " +
      strikes.length().to_string(),
    )
  }
  let vols = @linear_algebra.Matrix::new(row_count, column_count)
  let node = base.volatility_base().term_structure().node
  for i in 0..<row_count {
    for j in 0..<column_count {
      node.register_with(@observe.Observable::node(vol_handles[i][j]))
    }
  }
  let surface = {
    base_: base,
    option_tenors_: option_tenors.map(tenor => tenor.copy()),
    option_dates_: [],
    option_times_: [],
    strikes_: strikes.copy(),
    vol_handles_: vol_handles.map(row => row.copy()),
    vols_: vols,
    interpolation_: @interpolations.Interpolation2D::new(),
    quote_revision_: 0UL,
    option_reference_date_: None,
  }
  surface.refresh_option_dates_and_times()
  surface.perform_calculations()
  surface
}

///|
fn CapFloorTermVolSurface::from_volatilities(
  base : CapFloorTermVolatilityStructureBase,
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  volatilities : @linear_algebra.Matrix,
) -> CapFloorTermVolSurface raise @base.QlError {
  CapFloorTermVolSurface::validate_inputs(
    option_tenors,
    strikes,
    volatilities.rows(),
    volatilities.columns(),
  )
  let handles = Array::makei(option_tenors.length(), _ => {
    Array::makei(strikes.length(), _ => @quotes.make_quote_handle(0.0))
  })
  for i in 0..<option_tenors.length() {
    for j in 0..<strikes.length() {
      handles[i][j] = @quotes.make_quote_handle(volatilities.get_checked(i, j))
    }
  }
  CapFloorTermVolSurface::from_handles(base, option_tenors, strikes, handles)
}

///|
/// Creates a fixed-reference-date surface from quote handles.
pub fn CapFloorTermVolSurface::with_reference_date_handles(
  settlement_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  volatilities : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolSurface raise @base.QlError {
  CapFloorTermVolSurface::from_handles(
    CapFloorTermVolatilityStructureBase::with_reference_date(
      settlement_date,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    strikes,
    volatilities,
  )
}

///|
/// Creates a moving-reference-date surface from quote handles.
pub fn CapFloorTermVolSurface::with_settlement_days_handles(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  volatilities : Array[Array[@observe.Handle[&@quotes.Quote]]],
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolSurface raise @base.QlError {
  CapFloorTermVolSurface::from_handles(
    CapFloorTermVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    strikes,
    volatilities,
  )
}

///|
/// Creates a fixed-reference-date surface from fixed volatility values.
pub fn CapFloorTermVolSurface::with_reference_date_volatilities(
  settlement_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  volatilities : @linear_algebra.Matrix,
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolSurface raise @base.QlError {
  CapFloorTermVolSurface::from_volatilities(
    CapFloorTermVolatilityStructureBase::with_reference_date(
      settlement_date,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    strikes,
    volatilities,
  )
}

///|
/// Creates a moving-reference-date surface from fixed volatility values.
pub fn CapFloorTermVolSurface::with_settlement_days_volatilities(
  settlement_days : Int32,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  option_tenors : Array[@time.Period],
  strikes : Array[Double],
  volatilities : @linear_algebra.Matrix,
  day_counter? : @time.DayCounter,
) -> CapFloorTermVolSurface raise @base.QlError {
  CapFloorTermVolSurface::from_volatilities(
    CapFloorTermVolatilityStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      business_day_convention,
      day_counter=day_counter.unwrap_or(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
    option_tenors,
    strikes,
    volatilities,
  )
}

///|
fn CapFloorTermVolSurface::refresh_option_dates_and_times(
  self : CapFloorTermVolSurface,
) -> Unit raise @base.QlError {
  let reference_date = @curvebase.TermStructure::reference_date(self)
  if self.option_reference_date_ == Some(reference_date) {
    return
  }
  let dates = Array::make(self.option_tenors_.length(), @time.Date::min_date())
  let times = Array::make(self.option_tenors_.length(), 0.0)
  for i in 0..<self.option_tenors_.length() {
    dates[i] = @volatility.VolatilityTermStructure::option_date_from_tenor(
      self,
      self.option_tenors_[i],
    )
    times[i] = @curvebase.TermStructure::time_from_reference(self, dates[i])
  }
  self.option_dates_ = dates
  self.option_times_ = times
  self.option_reference_date_ = Some(reference_date)
}

///|
fn CapFloorTermVolSurface::rebuild_interpolation(
  self : CapFloorTermVolSurface,
) -> Unit raise @base.QlError {
  // BicubicSpline exposes the compiler's general error effect. Narrow it to
  // QlError here, as required for the volatility-structure interface (K0057).
  let spline = @base.ql_wrap(() => {
    @interpolations.BicubicSpline::new(
      self.strikes_,
      self.option_times_,
      self.vols_,
    )
  })
  self.interpolation_ = spline.as_interpolation()
}

///|
/// Returns the last option date, refreshing a moving reference date if needed.
pub fn CapFloorTermVolSurface::max_date_checked(
  self : CapFloorTermVolSurface,
) -> @time.Date raise @base.QlError {
  self.ensure_calculated()
  self.option_dates_[self.option_dates_.length() - 1]
}

///|
pub impl @curvebase.TermStructure for CapFloorTermVolSurface with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ => self.option_dates_[self.option_dates_.length() - 1]
  }
}

///|
pub impl @curvebase.TermStructure for CapFloorTermVolSurface with fn base(self) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @observe.Observable for CapFloorTermVolSurface with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @volatility.VolatilityTermStructure for CapFloorTermVolSurface with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for CapFloorTermVolSurface with fn min_strike(
  self,
) {
  self.strikes_[0]
}

///|
pub impl @volatility.VolatilityTermStructure for CapFloorTermVolSurface with fn max_strike(
  self,
) {
  self.strikes_[self.strikes_.length() - 1]
}

///|
pub impl CapFloorTermVolatilityStructure for CapFloorTermVolSurface with fn cap_floor_base(
  self,
) {
  self.base_
}

///|
pub impl CapFloorTermVolatilityStructure for CapFloorTermVolSurface with fn volatility_impl(
  self,
  length,
  strike,
) raise @base.QlError {
  self.ensure_calculated()
  @base.ql_wrap(() => {
    self.interpolation_.call(strike, length, allow_extrapolation=true)
  })
}

///|
fn CapFloorTermVolSurface::ensure_calculated(
  self : CapFloorTermVolSurface,
) -> Unit raise @base.QlError {
  self.refresh_option_dates_and_times()
  let revision = self.base_.volatility_base().term_structure().node.verify()
  if revision != self.quote_revision_ {
    self.perform_calculations()
  }
}

///|
/// Refreshes quote values and rebuilds the bicubic interpolation.
pub fn CapFloorTermVolSurface::perform_calculations(
  self : CapFloorTermVolSurface,
) -> Unit raise @base.QlError {
  self.refresh_option_dates_and_times()
  for i in 0..<self.vol_handles_.length() {
    for j in 0..<self.vol_handles_[i].length() {
      self.vols_.set(
        (i, j),
        @quotes.Quote::value(self.vol_handles_[i][j].get()),
      )
    }
  }
  self.rebuild_interpolation()
  self.quote_revision_ = self.base_.volatility_base().term_structure().node.verify()
}

///|
/// Invalidates cached calculations and updates the term-structure node.
pub fn CapFloorTermVolSurface::update(self : CapFloorTermVolSurface) -> Unit {
  @curvebase.TermStructure::update(self)
  self.quote_revision_ = 0UL
}

///|
/// Returns a copy of the option tenors.
pub fn CapFloorTermVolSurface::option_tenors(
  self : CapFloorTermVolSurface,
) -> Array[@time.Period] {
  self.option_tenors_.map(tenor => tenor.copy())
}

///|
/// Returns a copy of the option dates.
pub fn CapFloorTermVolSurface::option_dates(
  self : CapFloorTermVolSurface,
) -> Array[@time.Date] raise @base.QlError {
  self.ensure_calculated()
  self.option_dates_.copy()
}

///|
/// Returns a copy of the option times.
pub fn CapFloorTermVolSurface::option_times(
  self : CapFloorTermVolSurface,
) -> Array[Double] raise @base.QlError {
  self.ensure_calculated()
  self.option_times_.copy()
}

///|
/// Returns a copy of the strike grid.
pub fn CapFloorTermVolSurface::strikes(
  self : CapFloorTermVolSurface,
) -> Array[Double] {
  self.strikes_.copy()
}
