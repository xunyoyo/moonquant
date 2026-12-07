// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvolsurfacedelta.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/blackvolsurfacedelta.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 Quaternion Risk Management Ltd
// Copyright (C) 2022 Skandinaviska Enskilda Banken AB (publ)
// Copyright (C) 2025 Paolo D'Elia
// Copyright (C) 2026 Yassine Idyiahia

///|
#derive(Eq)
pub(all) enum SmileInterpolationMethod {
  Linear
  NaturalCubic
  FinancialCubic
  CubicSpline
}

///|
/// Black volatility surface whose quotes are parameterized by market deltas.
pub struct BlackVolatilitySurfaceDelta {
  priv base_ : BlackVolTermStructureBase
  priv reference_date_ : @time.Date
  priv day_counter_ : @time.DayCounter
  priv dates_ : Array[@time.Date]
  priv times_ : Array[Double]
  priv put_deltas_ : Array[Double]
  priv call_deltas_ : Array[Double]
  priv has_atm_ : Bool
  priv interpolators_ : Array[BlackVarianceCurve]
  priv spot_ : @observe.Handle[&@quotes.Quote]
  priv domestic_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv foreign_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  priv delta_type_ : @quotes.DeltaType
  priv atm_type_ : @quotes.AtmType
  priv atm_delta_type_ : @quotes.DeltaType
  priv interpolation_method_ : SmileInterpolationMethod
  priv flat_strike_extrapolation_ : Bool
  priv time_extrapolation_type_ : Type
  priv switch_time_ : Double
  priv long_term_delta_type_ : @quotes.DeltaType
  priv long_term_atm_type_ : @quotes.AtmType
  priv long_term_atm_delta_type_ : @quotes.DeltaType
}

///|
pub fn BlackVolatilitySurfaceDelta::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  put_deltas : Array[Double],
  call_deltas : Array[Double],
  has_atm : Bool,
  black_vol_matrix : @linear_algebra.Matrix,
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  spot : @observe.Handle[&@quotes.Quote],
  domestic_ts : @observe.Handle[&@yield.YieldTermStructure],
  foreign_ts : @observe.Handle[&@yield.YieldTermStructure],
  delta_type~ : @quotes.DeltaType = @quotes.Spot,
  atm_type~ : @quotes.AtmType = @quotes.AtmDeltaNeutral,
  atm_delta_type? : @quotes.DeltaType,
  interpolation_method~ : SmileInterpolationMethod = Linear,
  flat_strike_extrapolation~ : Bool = false,
  time_extrapolation_type~ : Type = FlatVolatility,
  switch_tenor? : @time.Period,
  long_term_delta_type~ : @quotes.DeltaType = @quotes.Fwd,
  long_term_atm_type~ : @quotes.AtmType = @quotes.AtmDeltaNeutral,
  long_term_atm_delta_type? : @quotes.DeltaType,
) -> BlackVolatilitySurfaceDelta raise @base.QlError {
  @base.ql_require(dates.length() > 1, "at least 1 date required")
  let dates = dates.copy()
  let put_deltas = put_deltas.copy()
  let call_deltas = call_deltas.copy()
  let times = Array::make(dates.length(), 0.0)
  let mut previous_time = 0.0
  for i in 0..<dates.length() {
    @base.ql_require(
      dates[i] > reference_date,
      "Dates must be greater than reference date",
    )
    let time = day_counter.year_fraction(reference_date, dates[i])
    @base.ql_require(
      i == 0 || time > previous_time,
      "dates must be sorted unique!",
    )
    times[i] = time
    previous_time = time
  }
  let column_count = put_deltas.length() +
    (if has_atm { 1 } else { 0 }) +
    call_deltas.length()
  @base.ql_require(column_count > 0, "Need at least one delta")
  @base.ql_require(
    black_vol_matrix.columns() == column_count,
    "Invalid number of columns in blackVolMatrix",
  )
  @base.ql_require(
    black_vol_matrix.rows() == dates.length(),
    "Invalid number of rows in blackVolMatrix",
  )
  let curves : Array[BlackVarianceCurve] = []
  for column in 0..<column_count {
    let vols = Array::make(dates.length(), 0.0)
    for row in 0..<dates.length() {
      vols[row] = black_vol_matrix.at((row, column))
    }
    curves.push(
      BlackVarianceCurve::new(
        reference_date,
        dates,
        vols,
        day_counter,
        force_monotone_variance=false,
        time_extrapolation_type~,
      ),
    )
  }
  let switch_time = match switch_tenor {
    None => @base.QL_MAX_REAL
    Some(tenor) =>
      if tenor.length() == 0 {
        @base.QL_MAX_REAL
      } else {
        let expiry = calendar.advance_period(reference_date, tenor)
        day_counter.year_fraction(reference_date, expiry)
      }
  }
  let surface = {
    base_: BlackVolTermStructureBase::with_reference_date(
      reference_date,
      calendar~,
      day_counter~,
    ),
    reference_date_: reference_date,
    day_counter_: day_counter,
    dates_: dates,
    times_: times,
    put_deltas_: put_deltas,
    call_deltas_: call_deltas,
    has_atm_: has_atm,
    interpolators_: curves,
    spot_: spot,
    domestic_ts_: domestic_ts,
    foreign_ts_: foreign_ts,
    delta_type_: delta_type,
    atm_type_: atm_type,
    atm_delta_type_: atm_delta_type.unwrap_or(delta_type),
    interpolation_method_: interpolation_method,
    flat_strike_extrapolation_: flat_strike_extrapolation,
    time_extrapolation_type_: time_extrapolation_type,
    switch_time_: switch_time,
    long_term_delta_type_: long_term_delta_type,
    long_term_atm_type_: long_term_atm_type,
    long_term_atm_delta_type_: long_term_atm_delta_type.unwrap_or(
      long_term_delta_type,
    ),
  }
  let surface_node = @observe.Observable::node(surface)
  surface_node.register_with(@observe.Observable::node(spot))
  surface_node.register_with(@observe.Observable::node(domestic_ts))
  surface_node.register_with(@observe.Observable::node(foreign_ts))
  surface
}

///|
pub fn BlackVolatilitySurfaceDelta::dates(
  self : BlackVolatilitySurfaceDelta,
) -> Array[@time.Date] {
  self.dates_.copy()
}

///|
pub fn BlackVolatilitySurfaceDelta::max_date(
  _ : BlackVolatilitySurfaceDelta,
) -> @time.Date {
  @time.Date::max_date()
}

///|
pub fn BlackVolatilitySurfaceDelta::min_strike(
  _ : BlackVolatilitySurfaceDelta,
) -> Double {
  0.0
}

///|
pub fn BlackVolatilitySurfaceDelta::max_strike(
  _ : BlackVolatilitySurfaceDelta,
) -> Double {
  @base.QL_MAX_REAL
}

///|
pub fn BlackVolatilitySurfaceDelta::atm_level(
  self : BlackVolatilitySurfaceDelta,
  time : Double,
) -> Double raise @base.QlError {
  @quotes.Quote::value(self.spot_.get()) *
  @yield.YieldTermStructure::discount_time(self.foreign_ts_.get(), time) /
  @yield.YieldTermStructure::discount_time(self.domestic_ts_.get(), time)
}

///|
pub fn BlackVolatilitySurfaceDelta::blackVolSmile(
  self : BlackVolatilitySurfaceDelta,
  time : Double,
) -> &@volatility.SmileSection raise @base.QlError {
  let spot = @quotes.Quote::value(self.spot_.get())
  let domestic_discount = @yield.YieldTermStructure::discount_time(
    self.domestic_ts_.get(),
    time,
  )
  let foreign_discount = @yield.YieldTermStructure::discount_time(
    self.foreign_ts_.get(),
    time,
  )
  let sqrt_time = time.sqrt()
  let (atm_type, delta_type, atm_delta_type) = if time < self.switch_time_ &&
    !@math.close_enough(time, self.switch_time_) {
    (self.atm_type_, self.delta_type_, self.atm_delta_type_)
  } else {
    (
      self.long_term_atm_type_,
      self.long_term_delta_type_,
      self.long_term_atm_delta_type_,
    )
  }
  let strikes : Array[Double] = []
  let volatilities : Array[Double] = []
  for i in 0..<self.put_deltas_.length() {
    let vol = BlackVolTermStructure::black_vol_time(
      self.interpolators_[i],
      time,
      1.0,
      extrapolate=true,
    )
    let calc = @formulas.BlackDeltaCalculator::new(
      @valuation.Put,
      delta_type,
      spot,
      domestic_discount,
      foreign_discount,
      vol * sqrt_time,
    )
    let strike = calc.strike_from_delta(self.put_deltas_[i]) catch {
      _ =>
        @base.ql_fail(
          "BlackVolatilitySurfaceDelta: Error calculating put strike",
        )
    }
    if !strikes.any(fn(existing) { @math.close(existing, strike) }) {
      strikes.push(strike)
      volatilities.push(vol)
    }
  }
  let mut column = self.put_deltas_.length()
  if self.has_atm_ {
    let vol = BlackVolTermStructure::black_vol_time(
      self.interpolators_[column],
      time,
      1.0,
      extrapolate=true,
    )
    let calc = @formulas.BlackDeltaCalculator::new(
      @valuation.Put,
      atm_delta_type,
      spot,
      domestic_discount,
      foreign_discount,
      vol * sqrt_time,
    )
    let strike = calc.atm_strike(atm_type)
    if !strikes.any(fn(existing) { @math.close(existing, strike) }) {
      strikes.push(strike)
      volatilities.push(vol)
    }
    column += 1
  }
  for i in 0..<self.call_deltas_.length() {
    let vol = BlackVolTermStructure::black_vol_time(
      self.interpolators_[column + i],
      time,
      1.0,
      extrapolate=true,
    )
    let calc = @formulas.BlackDeltaCalculator::new(
      @valuation.Call,
      delta_type,
      spot,
      domestic_discount,
      foreign_discount,
      vol * sqrt_time,
    )
    let strike = calc.strike_from_delta(self.call_deltas_[i]) catch {
      _ =>
        @base.ql_fail(
          "BlackVolatilitySurfaceDelta: Error calculating call strike",
        )
    }
    if !strikes.any(fn(existing) { @math.close(existing, strike) }) {
      strikes.push(strike)
      volatilities.push(vol)
    }
  }
  @base.ql_require(
    !strikes.is_empty(),
    "blackVolSmile: no strikes given, this is unexpected",
  )
  // C++ stores points in an ordered map by strike. Sort paired observations.
  for i in 1..<strikes.length() {
    let mut j = i
    while j > 0 && strikes[j] < strikes[j - 1] {
      let strike = strikes[j]
      strikes[j] = strikes[j - 1]
      strikes[j - 1] = strike
      let vol = volatilities[j]
      volatilities[j] = volatilities[j - 1]
      volatilities[j - 1] = vol
      j -= 1
    }
  }
  let smile : &@volatility.SmileSection = if strikes.length() == 1 {
    let section = @volatility.FlatSmileSection::with_exercise_time(
      time,
      volatilities[0] * sqrt_time / sqrt_time,
      self.day_counter_,
      atm_level=@base.null(),
    )
    let section : &@volatility.SmileSection = section
    section
  } else {
    let std_devs = volatilities.map(fn(vol) { vol * sqrt_time })
    let atm_level = if self.has_atm_ {
      let atm_index = self.put_deltas_.length()
      BlackVolTermStructure::black_vol_time(
        self.interpolators_[atm_index],
        time,
        1.0,
        extrapolate=true,
      )
    } else {
      1.0
    }
    let section = @volatility.InterpolatedSmileSection::new(
      time,
      strikes,
      std_devs,
      atm_level,
      interpolator=match self.interpolation_method_ {
        Linear =>
          @interpolations.InterpolationFactory::with_update_flag(fn(
            x,
            y,
            update,
          ) {
            @interpolations.LinearInterpolation::new(x, y, update~)
          })
        NaturalCubic =>
          @interpolations.InterpolationFactory::with_update_flag(fn(
            x,
            y,
            update,
          ) {
            @interpolations.KrugerCubic::new(x, y, update~)
          })
        FinancialCubic =>
          @interpolations.InterpolationFactory::with_update_flag(fn(
            x,
            y,
            update,
          ) {
            @interpolations.CubicInterpolation::new(
              x,
              y,
              approximation=@interpolations.Kruger,
              monotonic=true,
              left_condition=@interpolations.SecondDerivative,
              left_condition_value=0.0,
              right_condition=@interpolations.FirstDerivative,
              update~,
            )
          })
        CubicSpline =>
          @interpolations.InterpolationFactory::with_update_flag(fn(
            x,
            y,
            update,
          ) {
            @interpolations.CubicNaturalSpline::new(x, y, update~)
          })
      },
      day_counter=self.day_counter_,
      flat_strike_extrapolation=self.flat_strike_extrapolation_,
    )
    let section : &@volatility.SmileSection = section
    section
  }
  smile
}

///|
pub fn BlackVolatilitySurfaceDelta::black_vol_smile_date(
  self : BlackVolatilitySurfaceDelta,
  date : @time.Date,
) -> &@volatility.SmileSection raise @base.QlError {
  let time = self.day_counter_.year_fraction(self.reference_date_, date)
  self.blackVolSmile(time)
}

///|
pub impl BlackVolTermStructure for BlackVolatilitySurfaceDelta with fn black_vol_base(
  self,
) {
  self.base_
}

///|
pub impl @observe.Observable for BlackVolatilitySurfaceDelta with fn node(self) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for BlackVolatilitySurfaceDelta with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for BlackVolatilitySurfaceDelta with fn max_date(
  _,
) {
  @time.Date::max_date()
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVolatilitySurfaceDelta with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVolatilitySurfaceDelta with fn min_strike(
  _,
) {
  0.0
}

///|
pub impl @volatility.VolatilityTermStructure for BlackVolatilitySurfaceDelta with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
pub impl BlackVolTermStructure for BlackVolatilitySurfaceDelta with fn atm_level(
  self,
  time,
) raise @base.QlError {
  self.atm_level(time)
}

///|
pub impl BlackVolTermStructure for BlackVolatilitySurfaceDelta with fn black_vol_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  let time = if time > self.times_[self.times_.length() - 1] &&
    self.time_extrapolation_type_ == FlatVolatility {
    self.times_[self.times_.length() - 1]
  } else {
    time
  }
  if strike == 0.0 || @base.is_null(strike) {
    if self.has_atm_ {
      let atm_index = self.put_deltas_.length()
      BlackVolTermStructure::black_vol_time(
        self.interpolators_[atm_index],
        time,
        @base.null(),
        extrapolate=true,
      )
    } else {
      self.blackVolSmile(time).volatility(self.atm_level(time))
    }
  } else {
    self.blackVolSmile(time).volatility(strike)
  }
}

///|
/// Calls the concrete visitor using the typed callback mapping in K0001.
pub fn BlackVolatilitySurfaceDelta::accept(
  self : BlackVolatilitySurfaceDelta,
  visitor : @observe.Visitor[BlackVolatilitySurfaceDelta],
) -> Unit raise {
  (visitor.visit)(self)
}

///|
pub impl BlackVolatilityTermStructure for BlackVolatilitySurfaceDelta with fn accept(
  self,
  visitor,
) raise {
  // Typed visitor dispatch follows the approved MoonBit mapping in K0001.
  (visitor.visit)(self)
}
