// Ported from QuantLib v1.44 ql/experimental/inflation/kinterpolatedyoyoptionletvolatilitysurface.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// State corresponding to the C++ protected members.
pub(all) struct KInterpolatedYoYOptionletVolatilitySurfaceBase {
  yoy_base : @inflation_volatility.YoYOptionletVolatilitySurfaceBase
  mut cap_floor_prices : &YoYCapFloorTermPriceSurface
  mut pricer : &@inflation_engine.YoYInflationCapFloorEngine
  mut stripper : &YoYOptionletStripper
  mut interpolator : @interpolations.InterpolationFactory
  mut slope : Double
  mut last_slice : (
    @time.Date,
    (Array[Double], Array[Double]),
    @interpolations.Interpolation,
  )?
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurfaceBase::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  lag : @time.Period,
  cap_floor_prices : &YoYCapFloorTermPriceSurface,
  pricer : &@inflation_engine.YoYInflationCapFloorEngine,
  stripper : &YoYOptionletStripper,
  slope : Double,
  interpolator? : @interpolations.InterpolationFactory,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> KInterpolatedYoYOptionletVolatilitySurfaceBase raise @base.QlError {
  let frequency = @inflation_term.InflationIndex::frequency(
    cap_floor_prices.yoy_index(),
  )
  let yoy_base = @inflation_volatility.YoYOptionletVolatilitySurfaceBase::new(
    settlement_days,
    calendar,
    convention,
    day_counter,
    lag,
    frequency,
    false,
    volatility_type.unwrap_or(@volatility.ShiftedLognormal),
    displacement.unwrap_or(0.0),
  )
  {
    yoy_base,
    cap_floor_prices,
    pricer,
    stripper,
    slope,
    interpolator: interpolator.unwrap_or(yoy_volatility_linear_factory()),
    last_slice: None,
  }
}

///|
fn KInterpolatedYoYOptionletVolatilitySurfaceBase::slice_for(
  self : KInterpolatedYoYOptionletVolatilitySurfaceBase,
  date : @time.Date,
) -> ((Array[Double], Array[Double]), @interpolations.Interpolation) raise @base.QlError {
  if self.last_slice is Some((last_date, slice, interpolation)) &&
    date == last_date {
    return (slice, interpolation)
  }
  let (strikes, volatilities) = self.stripper.slice(date)
  let slice = (strikes.copy(), volatilities.copy())
  let interpolation = @interpolations.interpolate_with_default_update(
    self.interpolator,
    slice.0,
    slice.1,
  )
  self.last_slice = Some((date, slice, interpolation))
  (slice, interpolation)
}

///|
/// Protected hooks for strike interpolation and volatility stripping.
pub(open) trait KInterpolatedYoYOptionletVolatilitySurfaceBehavior: @inflation_volatility.YoYOptionletVolatilitySurface {
  fn strike_surface_base(Self) -> KInterpolatedYoYOptionletVolatilitySurfaceBase
  fn volatility_at_date_impl(Self, @time.Date, Double) -> Double raise @base.QlError = _
  fn volatility_at_time(Self, Double, Double) -> Double raise @base.QlError = _
  fn perform_calculations(Self) -> Unit raise = _
}

///|
/// Runs the protected C++ time conversion and dispatches to the date hook.
pub fn KInterpolatedYoYOptionletVolatilitySurfaceBase::volatility_at_time_base(
  _self : KInterpolatedYoYOptionletVolatilitySurfaceBase,
  surface : &KInterpolatedYoYOptionletVolatilitySurfaceBehavior,
  length : Double,
  strike : Double,
) -> Double raise @base.QlError {
  let years = @core_math.floor(length)
  let days = @core_math.floor((length - years) * 365.0).to_int()
  let date = @curvebase.TermStructure::reference_date(surface)
    .add_period(@time.Period::new(years.to_int(), @time.Years))
    .add_days(days)
  surface.volatility_at_date_impl(date, strike)
}

///|
impl KInterpolatedYoYOptionletVolatilitySurfaceBehavior with fn volatility_at_time(
  self,
  length,
  strike,
) raise {
  self.strike_surface_base().volatility_at_time_base(self, length, strike)
}

///|
/// Runs the protected C++ stripping step, retaining the cached date slice.
pub fn KInterpolatedYoYOptionletVolatilitySurfaceBase::perform_calculations_base(
  self : KInterpolatedYoYOptionletVolatilitySurfaceBase,
) -> Unit raise {
  self.stripper.initialize(self.cap_floor_prices, self.pricer, self.slope)
}

///|
impl KInterpolatedYoYOptionletVolatilitySurfaceBehavior with fn perform_calculations(
  self,
) raise {
  self.strike_surface_base().perform_calculations_base()
}

///|
/// Evaluates the protected C++ date implementation for a derived surface.
pub fn KInterpolatedYoYOptionletVolatilitySurfaceBase::volatility_at_date_base(
  self : KInterpolatedYoYOptionletVolatilitySurfaceBase,
  surface : &@curvebase.TermStructure,
  date : @time.Date,
  strike : Double,
) -> Double raise @base.QlError {
  let (_, interpolation) = self.slice_for(date)
  if surface.allows_extrapolation() {
    interpolation.enable_extrapolation()
  }
  interpolation.call(strike)
}

///|
impl KInterpolatedYoYOptionletVolatilitySurfaceBehavior with fn volatility_at_date_impl(
  self,
  date,
  strike,
) raise {
  self.strike_surface_base().volatility_at_date_base(self, date, strike)
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurfaceBase::d_slice(
  self : KInterpolatedYoYOptionletVolatilitySurfaceBase,
  date : @time.Date,
) -> (Array[Double], Array[Double]) raise @base.QlError {
  let ((strikes, volatilities), _) = self.slice_for(date)
  (strikes.copy(), volatilities.copy())
}

///|
/// Strike interpolation over date slices provided by a YoY optionlet stripper.
pub struct KInterpolatedYoYOptionletVolatilitySurface {
  strike_base : KInterpolatedYoYOptionletVolatilitySurfaceBase
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurface::new(
  settlement_days : Int32,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  lag : @time.Period,
  cap_floor_prices : &YoYCapFloorTermPriceSurface,
  pricer : &@inflation_engine.YoYInflationCapFloorEngine,
  stripper : &YoYOptionletStripper,
  slope : Double,
  interpolator? : @interpolations.InterpolationFactory,
  volatility_type? : @volatility.VolatilityType,
  displacement? : Double,
) -> KInterpolatedYoYOptionletVolatilitySurface raise {
  let strike_base = KInterpolatedYoYOptionletVolatilitySurfaceBase::new(
    settlement_days,
    calendar,
    convention,
    day_counter,
    lag,
    cap_floor_prices,
    pricer,
    stripper,
    slope,
    interpolator?,
    volatility_type?,
    displacement?,
  )
  let self : KInterpolatedYoYOptionletVolatilitySurface = { strike_base, }
  KInterpolatedYoYOptionletVolatilitySurfaceBehavior::perform_calculations(self)
  self
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurface::d_slice(
  self : KInterpolatedYoYOptionletVolatilitySurface,
  date : @time.Date,
) -> (Array[Double], Array[Double]) raise @base.QlError {
  self.strike_base.d_slice(date)
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurface::min_strike(
  self : KInterpolatedYoYOptionletVolatilitySurface,
) -> Double {
  self.strike_base.cap_floor_prices.strikes()[0]
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurface::max_strike(
  self : KInterpolatedYoYOptionletVolatilitySurface,
) -> Double {
  let strikes = self.strike_base.cap_floor_prices.strikes()
  strikes[strikes.length() - 1]
}

///|
pub fn KInterpolatedYoYOptionletVolatilitySurface::max_date(
  self : KInterpolatedYoYOptionletVolatilitySurface,
) -> @time.Date raise @base.QlError {
  let maturities = self.strike_base.cap_floor_prices.maturities()
  guard maturities is [.., last] else {
    @base.ql_fail("YoY price surface requires maturities")
  }
  @curvebase.TermStructure::reference_date(self).add_period(last)
}

///|
pub impl KInterpolatedYoYOptionletVolatilitySurfaceBehavior for KInterpolatedYoYOptionletVolatilitySurface with fn strike_surface_base(
  self,
) {
  self.strike_base
}

///|
pub impl @observe.Observable for KInterpolatedYoYOptionletVolatilitySurface with fn node(
  self,
) {
  self.strike_base.yoy_base.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn base(
  self,
) {
  self.strike_base.yoy_base.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn max_date(
  self,
) {
  KInterpolatedYoYOptionletVolatilitySurface::max_date(self) catch {
    _ => @base.null()
  }
}

///|
pub impl @curvebase.TermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn max_time(
  self,
) raise {
  @curvebase.TermStructure::time_from_reference(self, self.max_date())
}

///|
pub impl @curvebase.TermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn publish_self(
  self,
) {
  @inflation_volatility.publish_yoy_optionlet_volatility_surface(self)
}

///|
pub impl @volatility.VolatilityTermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn volatility_base(
  self,
) {
  self.strike_base.yoy_base.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for KInterpolatedYoYOptionletVolatilitySurface with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for KInterpolatedYoYOptionletVolatilitySurface with fn yoy_base(
  self,
) {
  self.strike_base.yoy_base
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for KInterpolatedYoYOptionletVolatilitySurface with fn volatility_impl(
  self,
  length,
  strike,
) raise {
  KInterpolatedYoYOptionletVolatilitySurfaceBehavior::volatility_at_time(
    self, length, strike,
  )
}
