// Ported from QuantLib v1.44 ql/experimental/volatility/sabrvolsurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/sabrvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano

///|
/// SABR volatility surface built from an ATM curve and volatility spreads.
pub struct SabrVolSurface {
  priv surface_base_ : InterestRateVolSurfaceBase
  priv atm_curve_ : @observe.Handle[&BlackAtmVolCurve]
  priv option_tenors_ : Array[@time.Period]
  priv option_times_ : Array[Double]
  priv option_dates_ : Array[@time.Date]
  priv atm_rate_spreads_ : Array[Double]
  priv vol_spreads_ : Array[Array[@observe.Handle[&@quotes.Quote]]]
  priv sabr_guesses_ : Array[Array[Double]]
}

///|
pub fn SabrVolSurface::new(
  index : &@indexes.InterestRateIndex,
  atm_curve : @observe.Handle[&BlackAtmVolCurve],
  option_tenors : Array[@time.Period],
  atm_rate_spreads : Array[Double],
  vol_spreads : Array[Array[@observe.Handle[&@quotes.Quote]]],
) -> SabrVolSurface raise @base.QlError {
  @base.ql_require(atm_rate_spreads.length() > 1, "too few strikes")
  for i in 1..<atm_rate_spreads.length() {
    @base.ql_require(
      atm_rate_spreads[i - 1] < atm_rate_spreads[i],
      "non increasing strike spreads",
    )
  }
  @base.ql_require(
    option_tenors.length() == vol_spreads.length(),
    "mismatch between option tenors and volatility spread rows",
  )
  for row in vol_spreads {
    @base.ql_require(
      row.length() == atm_rate_spreads.length(),
      "mismatch between number of strikes and volatility spread columns",
    )
  }
  let curve = atm_curve.get()
  let surface_base = InterestRateVolSurfaceBase::with_reference_date(
    index,
    @curvebase.TermStructure::reference_date(curve),
    calendar=@curvebase.TermStructure::calendar(curve),
    day_counter=@curvebase.TermStructure::day_counter(curve),
  )
  let dates = []
  let times = []
  let reference_date = @curvebase.TermStructure::reference_date(curve)
  let fixing_calendar = @indexes.InterestRateIndex::fixing_calendar(index)
  for tenor in option_tenors {
    let adjusted = fixing_calendar.adjust(
      reference_date,
      convention=@time.Following,
    )
    let settlement = @indexes.InterestRateIndex::value_date(index, adjusted)
    let start_date = settlement.add_period(tenor)
    let date = @indexes.InterestRateIndex::fixing_date(index, start_date)
    dates.push(date)
    times.push(@curvebase.TermStructure::time_from_reference(curve, date))
  }
  let guesses = option_tenors.map(fn(_) { [0.025, 0.5, 0.3, 0.0] })
  let surface = {
    surface_base_: surface_base,
    atm_curve_: atm_curve,
    option_tenors_: option_tenors.map(fn(p) { p.copy() }),
    option_times_: times,
    option_dates_: dates,
    atm_rate_spreads_: atm_rate_spreads.copy(),
    vol_spreads_: vol_spreads.map(fn(row) { row.copy() }),
    sabr_guesses_: guesses,
  }
  let node = @observe.Observable::node(surface)
  for row in vol_spreads {
    for quote in row {
      node.register_with(@observe.Observable::node(quote))
    }
  }
  surface
}

///|
pub fn SabrVolSurface::atm_curve(
  self : SabrVolSurface,
) -> @observe.Handle[&BlackAtmVolCurve] {
  self.atm_curve_
}

///|
pub fn SabrVolSurface::day_counter(
  self : SabrVolSurface,
) -> @time.DayCounter raise @base.QlError {
  @curvebase.TermStructure::day_counter(self.atm_curve_.get())
}

///|
pub fn SabrVolSurface::max_date(self : SabrVolSurface) -> @time.Date {
  let curve = self.atm_curve_.get() catch { error => abort(error.message()) }
  @curvebase.TermStructure::max_date(curve)
}

///|
pub fn SabrVolSurface::max_time(
  self : SabrVolSurface,
) -> Double raise @base.QlError {
  @curvebase.TermStructure::max_time(self.atm_curve_.get())
}

///|
pub fn SabrVolSurface::reference_date(
  self : SabrVolSurface,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(self.atm_curve_.get())
}

///|
pub fn SabrVolSurface::calendar(self : SabrVolSurface) -> @time.Calendar {
  let curve = self.atm_curve_.get() catch { error => abort(error.message()) }
  @curvebase.TermStructure::calendar(curve)
}

///|
pub fn SabrVolSurface::settlement_days(
  self : SabrVolSurface,
) -> Int32 raise @base.QlError {
  @curvebase.TermStructure::settlement_days(self.atm_curve_.get())
}

///|
pub fn SabrVolSurface::min_strike(_ : SabrVolSurface) -> Double {
  @base.QL_MIN_REAL
}

///|
pub fn SabrVolSurface::max_strike(_ : SabrVolSurface) -> Double {
  @base.QL_MAX_REAL
}

///|
fn SabrVolSurface::sabr_guesses(
  self : SabrVolSurface,
  date : @time.Date,
) -> Array[Double] {
  let mut i = 0
  while i + 1 < self.option_dates_.length() && date > self.option_dates_[i] {
    i += 1
  }
  self.sabr_guesses_[i].copy()
}

///|
pub fn SabrVolSurface::volatility_spreads(
  self : SabrVolSurface,
  date : @time.Date,
) -> Array[Double] raise @base.QlError {
  let result = []
  for strike_index in 0..<self.atm_rate_spreads_.length() {
    let values = []
    for row in self.vol_spreads_ {
      values.push(@quotes.Quote::value(row[strike_index].get()))
    }
    let interpolation = @interpolations.LinearInterpolation::new(
      self.option_times_,
      values,
    )
    result.push(
      interpolation.call(
        @curvebase.TermStructure::time_from_reference(self, date),
        allow_extrapolation=true,
      ),
    )
  }
  result
}

///|
pub fn SabrVolSurface::volatility_spreads_tenor(
  self : SabrVolSurface,
  tenor : @time.Period,
) -> Array[Double] raise @base.QlError {
  self.volatility_spreads(
    InterestRateVolSurface::option_date_from_tenor(self, tenor),
  )
}

///|
pub fn SabrVolSurface::smile_section_impl(
  self : SabrVolSurface,
  time : Double,
) -> &@vol_base.SmileSection raise @base.QlError {
  let date = self.reference_date().add_days((time * 365.0).to_int())
  let spreads = self.volatility_spreads(date)
  let guesses = self.sabr_guesses(date)
  @parametric.SabrInterpolatedSmileSection::new(
    date,
    @indexes.InterestRateIndex::fixing(
      InterestRateVolSurface::index(self),
      date,
      forecast_todays_fixing=true,
    ),
    self.atm_rate_spreads_,
    true,
    BlackAtmVolCurve::atm_vol(self.atm_curve_.get(), date, extrapolate=true),
    spreads,
    guesses[0],
    guesses[1],
    guesses[2],
    guesses[3],
    vega_weighted=true,
  )
}

///|
pub fn SabrVolSurface::accept(
  self : SabrVolSurface,
  visitor : @observe.Visitor[SabrVolSurface],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub fn SabrVolSurface::update(
  self : SabrVolSurface,
) -> Unit raise @base.QlError {
  let curve = self.atm_curve_.get()
  for i, tenor in self.option_tenors_ {
    let date = InterestRateVolSurface::option_date_from_tenor(self, tenor)
    self.option_dates_[i] = date
    self.option_times_[i] = @curvebase.TermStructure::time_from_reference(
      curve, date,
    )
  }
  @curvebase.TermStructure::update(self)
}

///|
pub impl @observe.Observable for SabrVolSurface with fn node(self) {
  self.surface_base_.black_vol_base().volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn base(self) {
  self.surface_base_.black_vol_base().volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn max_date(self) {
  SabrVolSurface::max_date(self)
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn day_counter(self) {
  SabrVolSurface::day_counter(self) catch {
    error => abort(error.message())
  }
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn calendar(self) {
  SabrVolSurface::calendar(self)
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn settlement_days(
  self,
) raise @base.QlError {
  SabrVolSurface::settlement_days(self)
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn reference_date(
  self,
) raise @base.QlError {
  SabrVolSurface::reference_date(self)
}

///|
pub impl @curvebase.TermStructure for SabrVolSurface with fn max_time(self) raise @base.QlError {
  SabrVolSurface::max_time(self)
}

///|
pub impl InterestRateVolSurface for SabrVolSurface with fn interest_rate_vol_surface_base(
  self,
) {
  self.surface_base_
}

///|
pub impl @vol_base.VolatilityTermStructure for SabrVolSurface with fn volatility_base(
  self,
) {
  self.surface_base_.black_vol_base().volatility_base()
}

///|
pub impl @vol_base.VolatilityTermStructure for SabrVolSurface with fn min_strike(
  self,
) {
  SabrVolSurface::min_strike(self)
}

///|
pub impl @vol_base.VolatilityTermStructure for SabrVolSurface with fn max_strike(
  self,
) {
  SabrVolSurface::max_strike(self)
}

///|
pub impl BlackAtmVolCurve for SabrVolSurface with fn atm_vol_impl(self, time) raise @base.QlError {
  BlackVolSurface::atm_vol_from_smile(self, time)
}

///|
pub impl BlackAtmVolCurve for SabrVolSurface with fn atm_variance_impl(
  self,
  time,
) raise @base.QlError {
  BlackVolSurface::atm_variance_from_smile(self, time)
}

///|
pub impl BlackVolSurface for SabrVolSurface with fn smile_section_impl(
  self,
  time,
) raise @base.QlError {
  SabrVolSurface::smile_section_impl(self, time)
}
