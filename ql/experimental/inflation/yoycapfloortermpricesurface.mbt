// Ported from QuantLib v1.44 ql/experimental/inflation/yoycapfloortermpricesurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/inflation/yoycapfloortermpricesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2009 Bernd Engelmann

///|
/// Shared price-surface state, protected in QuantLib (K0016).
pub(all) struct YoYCapFloorTermPriceSurfaceBase {
  term_structure_ : @curvebase.TermStructureBase
  mut fixing_days_ : UInt32
  mut business_day_convention_ : @time.BusinessDayConvention
  mut yoy_index_ : @inflation_term.YoYInflationIndex
  mut observation_lag_ : @time.Period
  mut nominal_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  mut cap_strikes_ : Array[Double]
  mut floor_strikes_ : Array[Double]
  mut maturities_ : Array[@time.Period]
  mut maturity_times_ : Array[Double]
  cap_prices_ : @linear_algebra.Matrix
  floor_prices_ : @linear_algebra.Matrix
  mut index_is_interpolated_ : Bool
  mut strikes_ : Array[Double]
  priv mut yoy_ : (
    &@inflation_term.YoYInflationTermStructure,
    () -> @time.Date raise @base.QlError,
  )?
  mut atm_yoy_swap_time_rates_ : (Array[Double], Array[Double])
  mut atm_yoy_swap_date_rates_ : (Array[@time.Date], Array[Double])
}

///|
/// Installs the protected YoY curve together with its date accessor (K0016).
/// Derived implementations must supply a checked `max_date` when installing a
/// curve that bootstraps lazily. Reinstalling the same curve without `max_date`
/// retains its current accessor.
pub fn YoYCapFloorTermPriceSurfaceBase::set_yoy_ts(
  self : Self,
  curve : &@inflation_term.YoYInflationTermStructure,
  max_date? : () -> @time.Date raise @base.QlError,
) -> Unit {
  let accessor = match (max_date, self.yoy_) {
    (Some(accessor), _) => accessor
    (None, Some((installed, accessor))) if physical_equal(installed, curve) =>
      accessor
    _ => () => @curvebase.TermStructure::max_date(curve)
  }
  self.yoy_ = Some((curve, accessor))
}

///|
/// Returns the protected YoY curve installed on this surface (K0016).
pub fn YoYCapFloorTermPriceSurfaceBase::yoy_ts(
  self : Self,
) -> &@inflation_term.YoYInflationTermStructure raise @base.QlError {
  match self.yoy_ {
    Some((curve, _)) => curve
    None => @base.ql_fail("YoY inflation curve has not been calculated")
  }
}

///|
/// Queries the installed curve, propagating any lazy bootstrap failure.
pub fn YoYCapFloorTermPriceSurfaceBase::max_date_checked(
  self : Self,
) -> @time.Date raise @base.QlError {
  match self.yoy_ {
    Some((_, max_date)) => max_date()
    None => @base.ql_fail("YoY inflation curve has not been calculated")
  }
}

///|
/// Validates the market quotes and owns copies of the input grids.
pub fn YoYCapFloorTermPriceSurfaceBase::new(
  fixing_days : UInt32,
  observation_lag : @time.Period,
  yoy_index : @inflation_term.YoYInflationIndex,
  interpolation : @inflation_term.InterpolationType,
  nominal_ts : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  cap_strikes : Array[Double],
  floor_strikes : Array[Double],
  maturities : Array[@time.Period],
  cap_prices : @linear_algebra.Matrix,
  floor_prices : @linear_algebra.Matrix,
) -> Self raise @base.QlError {
  let term_structure_ = @curvebase.TermStructureBase::with_settlement_days(
    0,
    calendar,
    day_counter~,
  )
  @base.ql_require(floor_strikes.length() > 1, "not enough floor strikes")
  @base.ql_require(cap_strikes.length() > 1, "not enough cap strikes")
  @base.ql_require(maturities.length() > 1, "not enough maturities")
  @base.ql_require(
    floor_strikes.length() == floor_prices.rows(),
    "floor strikes vs floor price rows not equal",
  )
  @base.ql_require(
    cap_strikes.length() == cap_prices.rows(),
    "cap strikes vs cap price rows not equal",
  )
  @base.ql_require(
    maturities.length() == floor_prices.columns(),
    "maturities vs floor price columns not equal",
  )
  @base.ql_require(
    maturities.length() == cap_prices.columns(),
    "maturities vs cap price columns not equal",
  )
  let zero = @time.Period::new(0, @time.Days)
  for column, maturity in maturities {
    @base.ql_require(maturity.greater_than(zero), "non-positive maturities")
    if column > 0 {
      @base.ql_require(
        maturity.greater_than(maturities[column - 1]),
        "non-increasing maturities",
      )
    }
    for row in 0..<floor_prices.rows() {
      let price = floor_prices[(row, column)]
      @base.ql_require(price > 0.0, "non-positive floor price: \{price}")
      if row > 0 {
        @base.ql_require(
          price >= floor_prices[(row - 1, column)],
          "non-increasing floor prices",
        )
      }
    }
    for row in 0..<cap_prices.rows() {
      let price = cap_prices[(row, column)]
      @base.ql_require(price > 0.0, "non-positive cap price: \{price}")
      if row > 0 {
        @base.ql_require(
          price <= cap_prices[(row - 1, column)],
          "non-decreasing cap prices",
        )
      }
    }
  }
  let strikes = floor_strikes.copy()
  let max_floor_strike = floor_strikes[floor_strikes.length() - 1]
  for strike in cap_strikes {
    if strike > max_floor_strike + 1.0e-7 {
      strikes.push(strike)
    }
  }
  @base.ql_require(strikes.length() > 2, "overall not enough strikes")
  for i in 1..<strikes.length() {
    @base.ql_require(strikes[i] > strikes[i - 1], "cfStrikes not increasing")
  }
  {
    term_structure_,
    fixing_days_: fixing_days,
    business_day_convention_: business_day_convention,
    yoy_index_: yoy_index,
    observation_lag_: observation_lag.copy(),
    nominal_ts_: nominal_ts,
    cap_strikes_: cap_strikes.copy(),
    floor_strikes_: floor_strikes.copy(),
    maturities_: maturities.map(maturity => maturity.copy()),
    maturity_times_: [],
    cap_prices_: cap_prices.copy(),
    floor_prices_: floor_prices.copy(),
    index_is_interpolated_: @inflation_term.CPI::is_interpolated(
      interpolation,
      index=yoy_index,
    ),
    strikes_: strikes,
    yoy_: None,
    atm_yoy_swap_time_rates_: ([], []),
    atm_yoy_swap_date_rates_: ([], []),
  }
}

///|
/// Cap and floor term prices for year-on-year inflation.
pub(open) trait YoYCapFloorTermPriceSurface: @curvebase.TermStructure {
  fn surface_base(Self) -> YoYCapFloorTermPriceSurfaceBase
  fn observation_lag(Self) -> @time.Period = _
  fn frequency(Self) -> @time.Frequency = _
  fn atm_yoy_swap_time_rates(Self) -> (Array[Double], Array[Double])
  fn atm_yoy_swap_date_rates(Self) -> (Array[@time.Date], Array[Double])
  fn yoy_ts(Self) -> &@inflation_term.YoYInflationTermStructure raise @base.QlError
  fn business_day_convention(Self) -> @time.BusinessDayConvention = _
  fn fixing_days(Self) -> UInt32 = _
  fn base_date(Self) -> @time.Date raise @base.QlError
  fn price(Self, @time.Date, Double) -> Double raise @base.QlError
  fn cap_price(Self, @time.Date, Double) -> Double raise @base.QlError
  fn floor_price(Self, @time.Date, Double) -> Double raise @base.QlError
  fn atm_yoy_swap_rate(Self, @time.Date, extrapolate? : Bool) -> Double raise @base.QlError
  fn atm_yoy_rate(
    Self,
    @time.Date,
    obs_lag? : @time.Period,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError
  fn price_tenor(Self, @time.Period, Double) -> Double raise @base.QlError = _
  fn cap_price_tenor(Self, @time.Period, Double) -> Double raise @base.QlError = _
  fn floor_price_tenor(Self, @time.Period, Double) -> Double raise @base.QlError = _
  fn atm_yoy_swap_rate_tenor(Self, @time.Period, extrapolate? : Bool) -> Double raise @base.QlError = _
  fn atm_yoy_rate_tenor(
    Self,
    @time.Period,
    obs_lag? : @time.Period,
    extrapolate? : Bool,
  ) -> Double raise @base.QlError = _
  fn strikes(Self) -> Array[Double] = _
  fn cap_strikes(Self) -> Array[Double] = _
  fn floor_strikes(Self) -> Array[Double] = _
  fn maturities(Self) -> Array[@time.Period] = _
  fn min_strike(Self) -> Double = _
  fn max_strike(Self) -> Double = _
  fn min_maturity(Self) -> @time.Date raise @base.QlError = _
  fn max_maturity(Self) -> @time.Date raise @base.QlError = _
  fn yoy_option_date_from_tenor(Self, @time.Period) -> @time.Date raise @base.QlError = _
  /// Protected in QuantLib.
  fn check_strike(Self, Double) -> Bool = _
  /// Protected in QuantLib.
  fn check_maturity(Self, @time.Date) -> Bool raise @base.QlError = _
}

///|
pub fn &YoYCapFloorTermPriceSurface::index_is_interpolated(self : Self) -> Bool {
  self.surface_base().index_is_interpolated_
}

///|
pub fn &YoYCapFloorTermPriceSurface::yoy_index(
  self : Self,
) -> @inflation_term.YoYInflationIndex {
  self.surface_base().yoy_index_
}

///|
impl YoYCapFloorTermPriceSurface with fn observation_lag(self) {
  self.surface_base().observation_lag_.copy()
}

///|
impl YoYCapFloorTermPriceSurface with fn frequency(self) {
  @inflation_term.InflationIndex::frequency(self.surface_base().yoy_index_)
}

///|
impl YoYCapFloorTermPriceSurface with fn business_day_convention(self) {
  self.surface_base().business_day_convention_
}

///|
impl YoYCapFloorTermPriceSurface with fn fixing_days(self) {
  self.surface_base().fixing_days_
}

///|
impl YoYCapFloorTermPriceSurface with fn price_tenor(self, tenor, strike) {
  self.price(self.yoy_option_date_from_tenor(tenor), strike)
}

///|
impl YoYCapFloorTermPriceSurface with fn cap_price_tenor(self, tenor, strike) {
  self.cap_price(self.yoy_option_date_from_tenor(tenor), strike)
}

///|
impl YoYCapFloorTermPriceSurface with fn floor_price_tenor(self, tenor, strike) {
  self.floor_price(self.yoy_option_date_from_tenor(tenor), strike)
}

///|
impl YoYCapFloorTermPriceSurface with fn atm_yoy_swap_rate_tenor(
  self,
  tenor,
  extrapolate~ = true,
) {
  self.atm_yoy_swap_rate(self.yoy_option_date_from_tenor(tenor), extrapolate~)
}

///|
impl YoYCapFloorTermPriceSurface with fn atm_yoy_rate_tenor(
  self,
  tenor,
  obs_lag?,
  extrapolate~ = true,
) {
  self.atm_yoy_rate(
    self.yoy_option_date_from_tenor(tenor),
    obs_lag?,
    extrapolate~,
  )
}

///|
impl YoYCapFloorTermPriceSurface with fn strikes(self) {
  self.surface_base().strikes_.copy()
}

///|
impl YoYCapFloorTermPriceSurface with fn cap_strikes(self) {
  self.surface_base().cap_strikes_.copy()
}

///|
impl YoYCapFloorTermPriceSurface with fn floor_strikes(self) {
  self.surface_base().floor_strikes_.copy()
}

///|
impl YoYCapFloorTermPriceSurface with fn maturities(self) {
  self.surface_base().maturities_.map(maturity => maturity.copy())
}

///|
impl YoYCapFloorTermPriceSurface with fn min_strike(self) {
  self.surface_base().strikes_[0]
}

///|
impl YoYCapFloorTermPriceSurface with fn max_strike(self) {
  let strikes = self.surface_base().strikes_
  strikes[strikes.length() - 1]
}

///|
impl YoYCapFloorTermPriceSurface with fn min_maturity(self) {
  @curvebase.TermStructure::reference_date(self).add_period(
    self.surface_base().maturities_[0],
  )
}

///|
impl YoYCapFloorTermPriceSurface with fn max_maturity(self) {
  let maturities = self.surface_base().maturities_
  @curvebase.TermStructure::reference_date(self).add_period(
    maturities[maturities.length() - 1],
  )
}

///|
impl YoYCapFloorTermPriceSurface with fn yoy_option_date_from_tenor(self, tenor) {
  @curvebase.TermStructure::reference_date(self).add_period(tenor)
}

///|
impl YoYCapFloorTermPriceSurface with fn check_strike(self, strike) {
  self.min_strike() <= strike && strike <= self.max_strike()
}

///|
impl YoYCapFloorTermPriceSurface with fn check_maturity(self, date) {
  self.min_maturity() <= date && date <= self.max_maturity()
}

///|
/// Interpolates cap/floor prices and bootstraps a YoY curve from their parity.
pub struct InterpolatedYoYCapFloorTermPriceSurface {
  priv surface_base_ : YoYCapFloorTermPriceSurfaceBase
  priv interpolation_data_ : InterpolatedYoYCapFloorTermPriceSurfaceData
}

///|
/// Interpolation factories and installed interpolations, protected in QuantLib (K0016).
pub(all) struct InterpolatedYoYCapFloorTermPriceSurfaceData {
  mut interpolator2d_ : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise
  mut interpolator1d_ : @interpolations.InterpolationFactory
  mut cap_price_ : @interpolations.Interpolation2D
  mut floor_price_ : @interpolations.Interpolation2D
  mut atm_yoy_swap_rate_curve_ : @interpolations.Interpolation
}

///|
/// Creates the protected interpolation state before either calculation stage runs.
pub fn InterpolatedYoYCapFloorTermPriceSurfaceData::new(
  interpolator2d~ : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise = @interpolations.Bicubic::interpolate,
  interpolator1d~ : @interpolations.InterpolationFactory = @interpolations.InterpolationFactory::without_update_flag((
      times,
      rates,
    ) => @interpolations.Cubic::new().interpolate(times, rates),
  ),
) -> Self {
  {
    interpolator2d_: interpolator2d,
    interpolator1d_: interpolator1d,
    cap_price_: @interpolations.Interpolation2D::new(),
    floor_price_: @interpolations.Interpolation2D::new(),
    atm_yoy_swap_rate_curve_: @interpolations.Interpolation::new(),
  }
}

///|
/// Uses Bicubic and Cubic by default, as in QuantLib's surface fixture.
/// The two C++ template interpolators can be supplied as MoonBit factories.
pub fn InterpolatedYoYCapFloorTermPriceSurface::new(
  fixing_days : UInt32,
  observation_lag : @time.Period,
  yoy_index : @inflation_term.YoYInflationIndex,
  interpolation : @inflation_term.InterpolationType,
  nominal_ts : @observe.Handle[&@yield.YieldTermStructure],
  day_counter : @time.DayCounter,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  cap_strikes : Array[Double],
  floor_strikes : Array[Double],
  maturities : Array[@time.Period],
  cap_prices : @linear_algebra.Matrix,
  floor_prices : @linear_algebra.Matrix,
  interpolator2d? : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise,
  interpolator1d? : @interpolations.InterpolationFactory,
) -> Self raise {
  let self : InterpolatedYoYCapFloorTermPriceSurface = {
    surface_base_: YoYCapFloorTermPriceSurfaceBase::new(
      fixing_days, observation_lag, yoy_index, interpolation, nominal_ts, day_counter,
      calendar, business_day_convention, cap_strikes, floor_strikes, maturities,
      cap_prices, floor_prices,
    ),
    interpolation_data_: InterpolatedYoYCapFloorTermPriceSurfaceData::new(
      interpolator2d?,
      interpolator1d?,
    ),
  }
  self.perform_calculations()
  self
}

///|
/// Gives derived implementations access to this surface's protected interpolations.
pub fn InterpolatedYoYCapFloorTermPriceSurface::interpolated_data(
  self : Self,
) -> InterpolatedYoYCapFloorTermPriceSurfaceData {
  self.interpolation_data_
}

///|
pub impl @observe.Observable for InterpolatedYoYCapFloorTermPriceSurface with fn node(
  self,
) {
  self.surface_base_.term_structure_.node
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYCapFloorTermPriceSurface with fn base(
  self,
) {
  self.surface_base_.term_structure_
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYCapFloorTermPriceSurface with fn reference_date(
  self,
) {
  let base = self.surface_base_.term_structure_
  // QuantLib's notify-only update leaves the reference date cached after the
  // first calculation, even when the evaluation date changes.
  match base.reference_date_ {
    Some(date) => date
    None => base.reference_date(self)
  }
}

///|
/// QuantLib's update only forwards the notification.
pub fn InterpolatedYoYCapFloorTermPriceSurface::update(self : Self) -> Unit {
  @observe.Observable::node(self).touch()
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYCapFloorTermPriceSurface with fn update(
  self,
) {
  InterpolatedYoYCapFloorTermPriceSurface::update(self)
}

///|
/// Returns the installed curve's end date and propagates bootstrap failures.
pub fn InterpolatedYoYCapFloorTermPriceSurface::max_date_checked(
  self : Self,
) -> @time.Date raise @base.QlError {
  self.surface_base_.max_date_checked()
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYCapFloorTermPriceSurface with fn max_date(
  self,
) {
  self.max_date_checked() catch {
    _ => @base.null()
  }
}

///|
pub impl @curvebase.TermStructure for InterpolatedYoYCapFloorTermPriceSurface with fn max_time(
  self,
) {
  @curvebase.TermStructure::time_from_reference(self, self.max_date_checked())
}

///|
pub extend InterpolatedYoYCapFloorTermPriceSurface with @curvebase.TermStructure::{
  max_date,
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn surface_base(
  self,
) {
  self.surface_base_
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn atm_yoy_swap_time_rates(
  self,
) {
  let (times, rates) = self.surface_base_.atm_yoy_swap_time_rates_
  (times.copy(), rates.copy())
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn atm_yoy_swap_date_rates(
  self,
) {
  let (dates, rates) = self.surface_base_.atm_yoy_swap_date_rates_
  (dates.copy(), rates.copy())
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn yoy_ts(
  self,
) {
  self.surface_base_.yoy_ts()
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn base_date(
  self,
) {
  @inflation_term.InflationTermStructure::base_date(self.yoy_ts())
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn price(
  self,
  date,
  strike,
) {
  if strike > self.atm_yoy_swap_rate(date) {
    self.cap_price(date, strike)
  } else {
    self.floor_price(date, strike)
  }
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn cap_price(
  self,
  date,
  strike,
) {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  @base.ql_wrap(() => self.interpolation_data_.cap_price_.call(time, strike))
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn floor_price(
  self,
  date,
  strike,
) {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  @base.ql_wrap(() => self.interpolation_data_.floor_price_.call(time, strike))
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn atm_yoy_swap_rate(
  self,
  date,
  extrapolate~ = true,
) {
  let time = @curvebase.TermStructure::time_from_reference(self, date)
  self.interpolation_data_.atm_yoy_swap_rate_curve_.call(
    time,
    allow_extrapolation=extrapolate,
  )
}

///|
pub impl YoYCapFloorTermPriceSurface for InterpolatedYoYCapFloorTermPriceSurface with fn atm_yoy_rate(
  self,
  date,
  obs_lag?,
  extrapolate~ = true,
) {
  let default_lag = @time.Period::new(-1, @time.Days)
  let lag = match obs_lag {
    Some(lag) if !lag.equal_checked(default_lag) => lag
    _ => self.observation_lag()
  }
  self.yoy_ts().yoy_rate(date.sub_period(lag), extrapolate~)
}

///|
pub extend InterpolatedYoYCapFloorTermPriceSurface with YoYCapFloorTermPriceSurface::{
  observation_lag,
  frequency,
  atm_yoy_swap_time_rates,
  atm_yoy_swap_date_rates,
  yoy_ts,
  business_day_convention,
  fixing_days,
  base_date,
  price,
  cap_price,
  floor_price,
  atm_yoy_swap_rate,
  atm_yoy_rate,
  price_tenor,
  cap_price_tenor,
  floor_price_tenor,
  atm_yoy_swap_rate_tenor,
  atm_yoy_rate_tenor,
  strikes,
  cap_strikes,
  floor_strikes,
  maturities,
  min_strike,
  max_strike,
  min_maturity,
  max_maturity,
  yoy_option_date_from_tenor,
}

///|
pub fn InterpolatedYoYCapFloorTermPriceSurface::index_is_interpolated(
  self : Self,
) -> Bool {
  let surface : &YoYCapFloorTermPriceSurface = self
  surface.index_is_interpolated()
}

///|
pub fn InterpolatedYoYCapFloorTermPriceSurface::yoy_index(
  self : Self,
) -> @inflation_term.YoYInflationIndex {
  let surface : &YoYCapFloorTermPriceSurface = self
  surface.yoy_index()
}

///|
/// Cap-minus-floor objective at a fixed time. QuantLib exposes it to derived
/// surfaces as the protected ObjectiveFunction (K0016).
pub struct YoYCapFloorIntersection {
  time : Double
  cap : () -> @interpolations.Interpolation2D
  floor : () -> @interpolations.Interpolation2D
}

///|
/// The accessors resolve the referenced interpolation slots at evaluation time.
pub fn YoYCapFloorIntersection::new(
  time : Double,
  cap : () -> @interpolations.Interpolation2D,
  floor : () -> @interpolations.Interpolation2D,
) -> Self {
  { time, cap, floor, }
}

///|
pub impl @solvers1d.SolverFunction for YoYCapFloorIntersection with fn value(
  self,
  strike,
) {
  (self.cap)().call(self.time, strike, allow_extrapolation=true) -
  (self.floor)().call(self.time, strike, allow_extrapolation=true)
}

///|
pub impl @solvers1d.SolverFunction for YoYCapFloorIntersection with fn derivative(
  _,
  _,
) {
  None
}

///|
pub extend YoYCapFloorIntersection with @solvers1d.SolverFunction::{value}

///|
/// Searches outwards from the highest floor strike in half-percent steps.
fn YoYCapFloorIntersection::bracket(
  self : Self,
  highest_floor_strike : Double,
) -> (Double, Double)? raise {
  let search_step = 0.0050
  let max_search_range = 0.0201
  let num_trials = (max_search_range / search_step).to_int()
  let floor = (self.floor)()
  let cap = (self.cap)()
  let down = floor.call(self.time, highest_floor_strike) >
    cap.call(self.time, highest_floor_strike)
  for trial in 1..<=num_trials {
    let shift = trial.to_double() * search_step
    let strike = if down {
      highest_floor_strike - shift
    } else {
      highest_floor_strike + shift
    }
    let floor_price = floor.call(self.time, strike)
    let cap_price = cap.call(self.time, strike)
    if down && floor_price < cap_price {
      return Some((strike, strike + search_step))
    }
    if !down && floor_price > cap_price {
      return Some((strike - search_step, strike))
    }
  }
  None
}

///|
/// Calculates the intrinsic-value bounds used when a short-tenor intersection
/// cannot be used.
fn YoYCapFloorIntersection::swap_rate_bounds(
  self : Self,
  surface : YoYCapFloorTermPriceSurfaceBase,
) -> (Double, Double) raise {
  let num_years = yoy_surface_rounded_years(self.time)
  let mut sum_discount = 0.0
  for year in 1..<=num_years {
    sum_discount += surface.nominal_ts_.get().discount_time(year.to_double())
  }
  let annuity = sum_discount * 10000.0
  let floor = (self.floor)()
  let cap = (self.cap)()
  let mut lower = -1.0e10
  for strike in surface.floor_strikes_ {
    let price = floor.call(self.time, strike)
    let bound = strike - price / annuity
    if bound > lower {
      lower = bound
    }
  }
  let mut upper = 1.0e10
  for strike in surface.cap_strikes_ {
    let price = cap.call(self.time, strike)
    let bound = strike + price / annuity
    if bound < upper {
      upper = bound
    }
  }
  (lower, upper)
}

///|
fn yoy_surface_rounded_years(time : Double) -> Int32 raise @base.QlError {
  let years = time.round()
  @base.ql_require(
    years >= 0.0 && years <= 2147483647.0,
    "invalid rounded YoY surface maturity: \{time}",
  )
  years.to_int()
}

///|
/// Builds the price interpolations and ATM swap curve for a derived surface.
/// Maps the protected C++ intersect() entry point (K0016).
pub fn InterpolatedYoYCapFloorTermPriceSurfaceData::intersect(
  self : Self,
  surface : &YoYCapFloorTermPriceSurface,
) -> Unit raise {
  let base = YoYCapFloorTermPriceSurface::surface_base(surface)
  // QuantLib clears and refills these vectors, invalidating their old
  // iterators. Give each rebuilt grid its own storage so any interpolation
  // still installed after a failure retains valid samples (K0081).
  let maturity_times = []
  base.maturity_times_ = maturity_times
  for tenor in base.maturities_ {
    maturity_times.push(
      @curvebase.TermStructure::time_from_reference(
        surface,
        surface.yoy_option_date_from_tenor(tenor),
      ),
    )
  }
  self.cap_price_ = (self.interpolator2d_)(
    maturity_times,
    base.cap_strikes_,
    base.cap_prices_,
  )
  self.cap_price_.enable_extrapolation()
  self.floor_price_ = (self.interpolator2d_)(
    maturity_times,
    base.floor_strikes_,
    base.floor_prices_,
  )
  self.floor_price_.enable_extrapolation()

  let swap_times = []
  let time_rates = []
  let swap_dates = []
  let date_rates = []
  base.atm_yoy_swap_date_rates_ = (swap_dates, date_rates)
  base.atm_yoy_swap_time_rates_ = (swap_times, time_rates)

  let max_extrapolation_maturity = 5.01
  let intrinsic_value_add_on = 0.001
  let solver = @solvers1d.Brent::new()
  let solver_tolerance = 1.0e-7
  let highest_floor_strike = base.floor_strikes_[base.floor_strikes_.length() -
    1]
  let bounds = []
  let intersections = []
  for time in maturity_times {
    let objective = YoYCapFloorIntersection::new(time, () => self.cap_price_, () => {
      self.floor_price_
    })
    let (lower, upper) = objective.swap_rate_bounds(base)
    bounds.push((lower, upper))
    let rate = match objective.bracket(highest_floor_strike) {
      Some((lo, hi)) => {
        let guess = (hi + lo) / 2.0
        let root = solver.solve_with_bracket(
          objective, solver_tolerance, guess, lo, hi,
        ) catch {
          error =>
            @base.ql_fail(
              "cap/floor intersection finding failed at t = \{time}, error msg: \{error}",
            )
        }
        if root <= lower {
          if time > max_extrapolation_maturity {
            @base.ql_fail(
              "cap/floor intersection finding failed at t = \{time}, error msg: intersection value is below the arbitrage free lower bound \{lower}",
            )
          }
          None
        } else {
          Some(root)
        }
      }
      None => {
        if time > max_extrapolation_maturity {
          @base.ql_fail(
            "cap/floor intersection finding failed at t = \{time}, error msg: no interection found inside the admissible range",
          )
        }
        None
      }
    }
    intersections.push(rate)
  }

  let mut valid_count = 0
  for i, tenor in base.maturities_ {
    match intersections[i] {
      Some(rate) => {
        swap_times.push(maturity_times[i])
        time_rates.push(rate)
        // QuantLib 1.44 intersect() indexes the date by the count of valid
        // intersections, while the time and rate belong to the current tenor.
        swap_dates.push(
          surface.yoy_option_date_from_tenor(base.maturities_[valid_count]),
        )
        date_rates.push(rate)
        valid_count += 1
      }
      None => {
        let date = @curvebase.TermStructure::reference_date(surface).add_period(
          tenor,
        )
        swap_dates.push(date)
        swap_times.push(
          @curvebase.TermStructure::time_from_reference(surface, date),
        )
        let (lower, upper) = bounds[i]
        let rate = lower + intrinsic_value_add_on
        let rate = if rate > upper { 0.5 * (lower + upper) } else { rate }
        time_rates.push(rate)
        date_rates.push(rate)
      }
    }
  }
  self.atm_yoy_swap_rate_curve_ = @interpolations.interpolate_with_default_update(
    self.interpolator1d_,
    swap_times,
    time_rates,
  )
}

///|
/// Bootstraps from the surface's current ATM swap rate implementation.
/// Maps the protected C++ calculateYoYTermStructure() entry point (K0016).
pub fn calculate_yoy_term_structure(
  surface : &YoYCapFloorTermPriceSurface,
) -> Unit raise {
  let base = YoYCapFloorTermPriceSurface::surface_base(surface)
  let reference_date = @curvebase.TermStructure::reference_date(surface)
  let last_tenor = base.maturities_[base.maturities_.length() - 1]
  let last_time = @curvebase.TermStructure::time_from_reference(
    surface,
    reference_date.add_period(last_tenor),
  )
  let num_years = yoy_surface_rounded_years(last_time)
  let nominal_reference = @curvebase.TermStructure::reference_date(
    base.nominal_ts_.get(),
  )
  let day_counter = @curvebase.TermStructure::day_counter(surface)
  let helpers = []
  for year in 1..<=num_years {
    let maturity = nominal_reference.add_period(
      @time.Period::new(year, @time.Years),
    )
    helpers.push(
      @curves.YearOnYearInflationSwapHelper::new(
        @quotes.make_quote_handle(
          surface.atm_yoy_swap_rate(maturity, extrapolate=true),
        ),
        surface.observation_lag(),
        maturity,
        @curvebase.TermStructure::calendar(surface),
        base.business_day_convention_,
        day_counter,
        surface.yoy_index(),
        if surface.index_is_interpolated() {
          @inflation_term.Linear
        } else {
          @inflation_term.Flat
        },
        base.nominal_ts_,
      ),
    )
  }
  let frequency = @inflation_term.InflationIndex::frequency(surface.yoy_index())
  let (base_date, _) = @inflation_term.inflation_period(
    nominal_reference.sub_period(surface.observation_lag()),
    frequency,
  )
  let base_yoy_rate = surface.atm_yoy_swap_rate(
    reference_date,
    extrapolate=true,
  )
  let curve = @curves.PiecewiseYoYInflationCurve::new(
    nominal_reference,
    base_date,
    base_yoy_rate,
    frequency,
    day_counter,
    helpers.map(helper => helper as &@termstructures.BootstrapHelper),
  )
  @observe.LazyObjectBehavior::recalculate(curve)
  base.set_yoy_ts(curve, max_date=() => curve.max_date())
  for i, helper in helpers {
    let tenor = @time.Period::new(i + 1, @time.Years)
    let original = surface.atm_yoy_swap_rate(
      surface.yoy_option_date_from_tenor(tenor),
      extrapolate=true,
    )
    let implied = helper.impliedQuote()
    @base.ql_require(
      (implied - original).abs() < 1.0e-5,
      "could not reprice helper \{i}, data \{original}, implied quote \{implied}",
    )
  }
}

///|
/// Runs only the protected intersection stage on this surface.
pub fn InterpolatedYoYCapFloorTermPriceSurface::intersect(
  self : Self,
) -> Unit raise {
  self.interpolation_data_.intersect(self)
}

///|
/// Runs only the protected bootstrap stage on this surface.
pub fn InterpolatedYoYCapFloorTermPriceSurface::calculate_yoy_term_structure(
  self : Self,
) -> Unit raise {
  calculate_yoy_term_structure(self)
}

///|
/// Recalculates the intersections and bootstraps the resulting YoY curve.
/// Each stage publishes its state in QuantLib's order, including on failure.
pub fn InterpolatedYoYCapFloorTermPriceSurface::perform_calculations(
  self : Self,
) -> Unit raise {
  self.intersect()
  self.calculate_yoy_term_structure()
}
