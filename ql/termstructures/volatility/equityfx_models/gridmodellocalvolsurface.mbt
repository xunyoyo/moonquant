// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/gridmodellocalvolsurface.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/equityfx/gridmodellocalvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Klaus Spanderen

///|
pub using @equityfx {type FixedLocalVolSurfaceExtrapolation as Extrapolation}

///|
/// Local volatility surface parameterized on date and strike grids.
pub struct GridModelLocalVolSurface {
  priv volatility_base_ : @volatility.VolatilityTermStructureBase
  priv calibrated_model_ : @models.CalibratedModelBase
  priv reference_date_ : @time.Date
  priv times_ : Array[Double]
  priv strikes_ : Array[Array[Double]]
  priv day_counter_ : @time.DayCounter
  priv lower_extrapolation_ : Extrapolation
  priv upper_extrapolation_ : Extrapolation
  priv mut local_vol_ : &@equityfx.LocalVolTermStructure?
}

///|
/// Creates a model whose parameters initially set every grid volatility to one.
pub fn GridModelLocalVolSurface::new(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  strikes : Array[Array[Double]],
  day_counter : @time.DayCounter,
  lower_extrapolation? : Extrapolation,
  upper_extrapolation? : Extrapolation,
) -> GridModelLocalVolSurface raise @base.QlError {
  @base.ql_require(dates.length() > 0, "empty date vector")
  @base.ql_require(strikes.length() > 0, "empty strike grid")
  let strike_count = strikes[0].length()
  @base.ql_require(strike_count > 0, "empty strike grid")
  for index in 1..<strikes.length() {
    @base.ql_require(
      strikes[index].length() == strike_count,
      "strike vectors must have the same dimension",
    )
  }
  let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
  let calendar = @time.Calendar::new(implementation=Some(null_calendar))
  let volatility_base_ = @volatility.VolatilityTermStructureBase::with_reference_date(
    reference_date,
    calendar,
    @time.Following,
    day_counter~,
  )
  let times = Array::make(dates.length(), 0.0)
  for index in 0..<dates.length() {
    times[index] = day_counter.year_fraction(reference_date, dates[index])
  }
  let calibrated_model = @models.CalibratedModelBase::new(
    dates.length() * strike_count,
  )
  let parameters = calibrated_model.arguments()
  for index in 0..<parameters.length() {
    let constant = @base.ql_wrap(fn() raise {
      @models.ConstantParameter::with_value(
        1.0,
        @optimization.PositiveConstraint::new(),
      )
    })
    parameters[index] = @models.ParameterLike::parameter(constant)
  }
  calibrated_model.set_arguments(parameters)
  let surface : GridModelLocalVolSurface = {
    volatility_base_,
    calibrated_model_: calibrated_model,
    reference_date_: reference_date,
    times_: times,
    strikes_: strikes.copy(),
    day_counter_: day_counter,
    lower_extrapolation_: lower_extrapolation.unwrap_or(
      @equityfx.ConstantExtrapolation,
    ),
    upper_extrapolation_: upper_extrapolation.unwrap_or(
      @equityfx.ConstantExtrapolation,
    ),
    local_vol_: None,
  }
  GridModelLocalVolSurface::generate_local_vol(surface) catch {
    error => raise error
  }
  surface
}

///|
/// Rebuilds the fixed local-volatility surface from current model parameters.
fn GridModelLocalVolSurface::generate_local_vol(
  self : GridModelLocalVolSurface,
) -> Unit raise @base.QlError {
  let parameters = self.calibrated_model_.arguments()
  let matrix = @linear_algebra.Matrix::new(
    self.strikes_[0].length(),
    self.times_.length(),
  )
  for index in 0..<parameters.length() {
    let row = index / self.times_.length()
    let column = index % self.times_.length()
    let value = @base.ql_wrap(fn() raise { parameters[index].value(0.0) })
    matrix.set_checked(row, column, value)
  }
  let fixed_surface = @equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    self.reference_date_,
    self.times_,
    self.strikes_,
    matrix,
    self.day_counter_,
    lower_extrapolation=self.lower_extrapolation_,
    upper_extrapolation=self.upper_extrapolation_,
  )
  let local_vol : &@equityfx.LocalVolTermStructure = fixed_surface
  self.local_vol_ = Some(local_vol)
}

///|
/// Returns the maximum date represented by the current fixed surface.
pub fn GridModelLocalVolSurface::max_date(
  self : GridModelLocalVolSurface,
) -> @time.Date {
  match self.local_vol_ {
    Some(surface) => @curvebase.TermStructure::max_date(surface)
    None => self.reference_date_
  }
}

///|
pub fn GridModelLocalVolSurface::max_time(
  self : GridModelLocalVolSurface,
) -> Double {
  self.times_[self.times_.length() - 1]
}

///|
pub fn GridModelLocalVolSurface::min_strike(
  self : GridModelLocalVolSurface,
) -> Double {
  match self.local_vol_ {
    Some(surface) => @volatility.VolatilityTermStructure::min_strike(surface)
    None => self.strikes_[0][0]
  }
}

///|
pub fn GridModelLocalVolSurface::max_strike(
  self : GridModelLocalVolSurface,
) -> Double {
  match self.local_vol_ {
    Some(surface) => @volatility.VolatilityTermStructure::max_strike(surface)
    None => {
      let grid = self.strikes_[self.strikes_.length() - 1]
      grid[grid.length() - 1]
    }
  }
}

///|
/// Updates the term-structure observers and recalculates model parameters.
pub fn GridModelLocalVolSurface::update(
  self : GridModelLocalVolSurface,
) -> Unit {
  self.volatility_base_.term_structure().update()
  @models.CalibratedModel::generate_arguments(self)
  self.calibrated_model_.node().touch()
}

///|
pub impl @observe.Observable for GridModelLocalVolSurface with fn node(self) {
  self.calibrated_model_.node()
}

///|
pub impl @curvebase.TermStructure for GridModelLocalVolSurface with fn base(
  self,
) {
  self.volatility_base_.term_structure()
}

///|
pub impl @curvebase.TermStructure for GridModelLocalVolSurface with fn max_date(
  self,
) {
  GridModelLocalVolSurface::max_date(self)
}

///|
pub impl @curvebase.TermStructure for GridModelLocalVolSurface with fn max_time(
  self,
) raise @base.QlError {
  GridModelLocalVolSurface::max_time(self)
}

///|
pub impl @curvebase.TermStructure for GridModelLocalVolSurface with fn update(
  self,
) {
  GridModelLocalVolSurface::update(self)
}

///|
pub impl @volatility.VolatilityTermStructure for GridModelLocalVolSurface with fn volatility_base(
  self,
) {
  self.volatility_base_
}

///|
pub impl @volatility.VolatilityTermStructure for GridModelLocalVolSurface with fn min_strike(
  self,
) {
  GridModelLocalVolSurface::min_strike(self)
}

///|
pub impl @volatility.VolatilityTermStructure for GridModelLocalVolSurface with fn max_strike(
  self,
) {
  GridModelLocalVolSurface::max_strike(self)
}

///|
pub impl @equityfx.LocalVolTermStructure for GridModelLocalVolSurface with fn local_vol_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  match self.local_vol_ {
    Some(surface) =>
      @equityfx.LocalVolTermStructure::local_vol_time(
        surface,
        time,
        strike,
        extrapolate=true,
      )
    None => @base.ql_fail("local volatility surface has not been generated")
  }
}

///|
pub impl @models.CalibratedModel for GridModelLocalVolSurface with fn calibrated_model_base(
  self,
) {
  self.calibrated_model_
}

///|
pub impl @models.CalibratedModel for GridModelLocalVolSurface with fn update(
  self,
) {
  GridModelLocalVolSurface::update(self)
}

///|
pub impl @models.CalibratedModel for GridModelLocalVolSurface with fn generate_arguments(
  self,
) {
  GridModelLocalVolSurface::generate_local_vol(self) catch {
    _ => abort("failed to generate local volatility surface")
  }
}
