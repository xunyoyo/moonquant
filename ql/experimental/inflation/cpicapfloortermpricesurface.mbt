// Ported from QuantLib v1.44 ql/experimental/inflation/cpicapfloortermpricesurface.hpp.
// Ported from QuantLib v1.44 ql/experimental/inflation/cpicapfloortermpricesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011 Chris Kenyon
// Copyright (C) 2010 Chris Kenyon

///|
/// Shared price-surface state. The market inputs and grids are protected in
/// QuantLib and are available here for derived surfaces (K0016).
pub struct CPICapFloorTermPriceSurfaceBase {
  term_structure_ : @curvebase.TermStructureBase
  mut zero_inflation_index_ : @inflation_term.ZeroInflationIndex
  mut interpolation_type_ : @inflation_term.InterpolationType
  mut nominal_ts_ : @observe.Handle[&@yield.YieldTermStructure]
  mut cap_strikes_ : Array[Double]
  mut floor_strikes_ : Array[Double]
  mut maturities_ : Array[@time.Period]
  mut maturity_times_ : Array[Double]
  cap_prices_ : @linear_algebra.Matrix
  floor_prices_ : @linear_algebra.Matrix
  mut strikes_ : Array[Double]
  priv nominal_ : Double
  priv business_day_convention_ : @time.BusinessDayConvention
  priv observation_lag_ : @time.Period
  priv base_rate_ : Double
}

///|
/// CPI cap and floor prices quoted against annualized cumulative inflation.
pub(open) trait CPICapFloorTermPriceSurface: @curvebase.TermStructure {
  fn surface_base(Self) -> CPICapFloorTermPriceSurfaceBase
  fn price(Self, @time.Date, Double) -> Double raise @base.QlError
  fn cap_price(Self, @time.Date, Double) -> Double raise @base.QlError
  fn floor_price(Self, @time.Date, Double) -> Double raise @base.QlError
  fn price_tenor(Self, @time.Period, Double) -> Double raise @base.QlError = _
  fn cap_price_tenor(Self, @time.Period, Double) -> Double raise @base.QlError = _
  fn floor_price_tenor(Self, @time.Period, Double) -> Double raise @base.QlError = _
  fn cpi_option_date_from_tenor(Self, @time.Period) -> @time.Date raise @base.QlError = _
  fn observation_lag(Self) -> @time.Period = _
  fn frequency(Self) -> @time.Frequency = _
  fn base_date(Self) -> @time.Date raise @base.QlError = _
  fn base_rate(Self) -> Double = _
  fn nominal(Self) -> Double = _
  fn business_day_convention(Self) -> @time.BusinessDayConvention = _
  fn strikes(Self) -> Array[Double] = _
  fn cap_strikes(Self) -> Array[Double] = _
  fn floor_strikes(Self) -> Array[Double] = _
  fn maturities(Self) -> Array[@time.Period] = _
  fn cap_prices(Self) -> @linear_algebra.Matrix = _
  fn floor_prices(Self) -> @linear_algebra.Matrix = _
  fn min_strike(Self) -> Double = _
  fn max_strike(Self) -> Double = _
  fn min_date(Self) -> @time.Date raise @base.QlError = _
  /// Protected in QuantLib. The default checks the endpoints inclusively.
  fn check_strike(Self, Double) -> Bool = _
  /// Protected in QuantLib. The default checks the endpoints inclusively.
  fn check_maturity(Self, @time.Date) -> Bool raise @base.QlError = _
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::new(
  nominal : Double,
  base_rate : Double,
  observation_lag : @time.Period,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  zero_inflation_index : @inflation_term.ZeroInflationIndex,
  interpolation_type : @inflation_term.InterpolationType,
  nominal_ts : @observe.Handle[&@yield.YieldTermStructure],
  cap_strikes : Array[Double],
  floor_strikes : Array[Double],
  maturities : Array[@time.Period],
  cap_prices : @linear_algebra.Matrix,
  floor_prices : @linear_algebra.Matrix,
) -> CPICapFloorTermPriceSurfaceBase raise @base.QlError {
  let term_structure_ = @curvebase.TermStructureBase::with_settlement_days(
    0,
    calendar,
    day_counter~,
  )
  @base.ql_require(
    !zero_inflation_index.zero_inflation_term_structure().empty(),
    "ZITS missing from index",
  )
  @base.ql_require(!nominal_ts.empty(), "nominal TS missing")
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
  for j, maturity in maturities {
    @base.ql_require(maturity.greater_than(zero), "non-positive maturities")
    if j > 0 {
      @base.ql_require(
        maturity.greater_than(maturities[j - 1]),
        "non-increasing maturities",
      )
    }
    for i in 0..<floor_prices.rows() {
      let price = floor_prices[(i, j)]
      @base.ql_require(price > 0.0, "non-positive floor price: \{price}")
      if i > 0 {
        @base.ql_require(
          price >= floor_prices[(i - 1, j)],
          "non-increasing floor prices",
        )
      }
    }
    for i in 0..<cap_prices.rows() {
      let price = cap_prices[(i, j)]
      @base.ql_require(price > 0.0, "non-positive cap price: \{price}")
      if i > 0 {
        let previous = cap_prices[(i - 1, j)]
        @base.ql_require(
          price <= previous,
          "non-decreasing cap prices: \{price} then \{previous}",
        )
      }
    }
  }

  let strikes = floor_strikes.copy()
  let max_floor_strike = floor_strikes[floor_strikes.length() - 1]
  for strike in cap_strikes {
    if strike > max_floor_strike + 0.0000001 {
      strikes.push(strike)
    }
  }
  @base.ql_require(strikes.length() > 2, "overall not enough strikes")
  for i in 1..<strikes.length() {
    @base.ql_require(strikes[i] > strikes[i - 1], "cfStrikes not increasing")
  }
  {
    term_structure_,
    zero_inflation_index_: zero_inflation_index,
    interpolation_type_: interpolation_type,
    nominal_ts_: nominal_ts,
    cap_strikes_: cap_strikes.copy(),
    floor_strikes_: floor_strikes.copy(),
    maturities_: maturities.map(maturity => maturity.copy()),
    maturity_times_: [],
    cap_prices_: cap_prices.copy(),
    floor_prices_: floor_prices.copy(),
    strikes_: strikes,
    nominal_: nominal,
    business_day_convention_: business_day_convention,
    observation_lag_: observation_lag.copy(),
    base_rate_: base_rate,
  }
}

///|
/// Protected C++ state setters for downstream surface implementations.
pub fn CPICapFloorTermPriceSurfaceBase::set_zero_inflation_index(
  self : CPICapFloorTermPriceSurfaceBase,
  index : @inflation_term.ZeroInflationIndex,
) -> Unit {
  self.zero_inflation_index_ = index
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_interpolation_type(
  self : CPICapFloorTermPriceSurfaceBase,
  interpolation_type : @inflation_term.InterpolationType,
) -> Unit {
  self.interpolation_type_ = interpolation_type
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_nominal_ts(
  self : CPICapFloorTermPriceSurfaceBase,
  nominal_ts : @observe.Handle[&@yield.YieldTermStructure],
) -> Unit {
  self.nominal_ts_ = nominal_ts
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_cap_strikes(
  self : CPICapFloorTermPriceSurfaceBase,
  strikes : Array[Double],
) -> Unit {
  self.cap_strikes_ = strikes.copy()
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_floor_strikes(
  self : CPICapFloorTermPriceSurfaceBase,
  strikes : Array[Double],
) -> Unit {
  self.floor_strikes_ = strikes.copy()
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_maturities(
  self : CPICapFloorTermPriceSurfaceBase,
  maturities : Array[@time.Period],
) -> Unit {
  self.maturities_ = maturities.map(maturity => maturity.copy())
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_maturity_times(
  self : CPICapFloorTermPriceSurfaceBase,
  times : Array[Double],
) -> Unit {
  self.maturity_times_ = times.copy()
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_cap_prices(
  self : CPICapFloorTermPriceSurfaceBase,
  prices : @linear_algebra.Matrix,
) -> Unit {
  self.cap_prices_.assign(prices)
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_floor_prices(
  self : CPICapFloorTermPriceSurfaceBase,
  prices : @linear_algebra.Matrix,
) -> Unit {
  self.floor_prices_.assign(prices)
}

///|
pub fn CPICapFloorTermPriceSurfaceBase::set_strikes(
  self : CPICapFloorTermPriceSurfaceBase,
  strikes : Array[Double],
) -> Unit {
  self.strikes_ = strikes.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn price_tenor(self, tenor, strike) raise @base.QlError {
  self.price(self.cpi_option_date_from_tenor(tenor), strike)
}

///|
impl CPICapFloorTermPriceSurface with fn cap_price_tenor(self, tenor, strike) raise @base.QlError {
  self.cap_price(self.cpi_option_date_from_tenor(tenor), strike)
}

///|
impl CPICapFloorTermPriceSurface with fn floor_price_tenor(self, tenor, strike) raise @base.QlError {
  self.floor_price(self.cpi_option_date_from_tenor(tenor), strike)
}

///|
impl CPICapFloorTermPriceSurface with fn cpi_option_date_from_tenor(self, tenor) raise @base.QlError {
  @curvebase.TermStructure::calendar(self).adjust(
    @curvebase.TermStructure::reference_date(self).add_period(tenor),
    convention=self.business_day_convention(),
  )
}

///|
impl CPICapFloorTermPriceSurface with fn observation_lag(self) {
  self.surface_base().observation_lag_.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn frequency(self) {
  @inflation_term.InflationIndex::frequency(
    self.surface_base().zero_inflation_index_,
  )
}

///|
impl CPICapFloorTermPriceSurface with fn base_date(self) raise @base.QlError {
  @inflation_term.InflationTermStructure::base_date(
    self.surface_base().zero_inflation_index_
    .zero_inflation_term_structure()
    .get(),
  )
}

///|
impl CPICapFloorTermPriceSurface with fn base_rate(self) {
  self.surface_base().base_rate_
}

///|
impl CPICapFloorTermPriceSurface with fn nominal(self) {
  self.surface_base().nominal_
}

///|
impl CPICapFloorTermPriceSurface with fn business_day_convention(self) {
  self.surface_base().business_day_convention_
}

///|
impl CPICapFloorTermPriceSurface with fn strikes(self) {
  self.surface_base().strikes_.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn cap_strikes(self) {
  self.surface_base().cap_strikes_.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn floor_strikes(self) {
  self.surface_base().floor_strikes_.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn maturities(self) {
  self.surface_base().maturities_.map(maturity => maturity.copy())
}

///|
impl CPICapFloorTermPriceSurface with fn cap_prices(self) {
  // K0033: return a snapshot of the const Matrix&.
  self.surface_base().cap_prices_.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn floor_prices(self) {
  // K0033: return a snapshot of the const Matrix&.
  self.surface_base().floor_prices_.copy()
}

///|
impl CPICapFloorTermPriceSurface with fn min_strike(self) {
  self.surface_base().strikes_[0]
}

///|
impl CPICapFloorTermPriceSurface with fn max_strike(self) {
  let strikes = self.surface_base().strikes_
  strikes[strikes.length() - 1]
}

///|
impl CPICapFloorTermPriceSurface with fn min_date(self) raise @base.QlError {
  @curvebase.TermStructure::reference_date(self).add_period(
    self.surface_base().maturities_[0],
  )
}

///|
impl CPICapFloorTermPriceSurface with fn check_strike(self, strike) {
  self.min_strike() <= strike && strike <= self.max_strike()
}

///|
impl CPICapFloorTermPriceSurface with fn check_maturity(self, date) raise @base.QlError {
  if self.min_date() > date {
    return false
  }
  let max_date = @curvebase.TermStructure::max_date(self)
  if @base.is_null(max_date) {
    let surface : &CPICapFloorTermPriceSurface = self
    return date <= surface.max_date_checked()
  }
  date <= max_date
}

///|
pub fn &CPICapFloorTermPriceSurface::max_date_checked(
  self : &CPICapFloorTermPriceSurface,
) -> @time.Date raise @base.QlError {
  let maturities = CPICapFloorTermPriceSurface::surface_base(self).maturities_
  @curvebase.TermStructure::reference_date(self).add_period(
    maturities[maturities.length() - 1],
  )
}

///|
pub fn &CPICapFloorTermPriceSurface::zero_inflation_index(
  self : &CPICapFloorTermPriceSurface,
) -> @inflation_term.ZeroInflationIndex {
  CPICapFloorTermPriceSurface::surface_base(self).zero_inflation_index_
}

///|
/// Annualizes the ratio of the two lagged CPI fixings.
pub fn &CPICapFloorTermPriceSurface::atm_rate(
  self : &CPICapFloorTermPriceSurface,
  maturity : @time.Date,
) -> Double raise @base.QlError {
  let base = CPICapFloorTermPriceSurface::surface_base(self)
  let index = base.zero_inflation_index_
  let lag = base.observation_lag_
  let interpolation = base.interpolation_type_
  let reference_date = @curvebase.TermStructure::reference_date(self)
  let start_fixing = @inflation_term.CPI::lagged_fixing(
    index, reference_date, lag, interpolation,
  )
  let end_fixing = @inflation_term.CPI::lagged_fixing(
    index, maturity, lag, interpolation,
  )
  let time = @inflation_term.inflation_year_fraction(
    @inflation_term.InflationIndex::frequency(index),
    @inflation_term.CPI::is_interpolated(interpolation),
    @curvebase.TermStructure::day_counter(self),
    reference_date.sub_period(lag),
    maturity.sub_period(lag),
  )
  if time > 0.0 {
    @core_math.pow(end_fixing / start_fixing, 1.0 / time) - 1.0
  } else {
    CPICapFloorTermPriceSurface::base_rate(self)
  }
}

///|
/// Interpolates quoted prices and prices inferred from put-call parity.
pub struct InterpolatedCPICapFloorTermPriceSurface {
  surface_base_ : CPICapFloorTermPriceSurfaceBase
  interpolated_ : InterpolatedCPICapFloorTermPriceSurfaceData
}

///|
/// Interpolation state corresponding to protected members on the C++ surface.
pub struct InterpolatedCPICapFloorTermPriceSurfaceData {
  mut interpolator_ : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise
  cap_price_grid_ : @linear_algebra.Matrix
  floor_price_grid_ : @linear_algebra.Matrix
  mut cap_interpolation_ : @interpolations.Interpolation2D
  mut floor_interpolation_ : @interpolations.Interpolation2D
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::new() -> InterpolatedCPICapFloorTermPriceSurfaceData raise @base.QlError {
  InterpolatedCPICapFloorTermPriceSurfaceData::with_interpolator((
    times,
    strikes,
    prices,
  ) => Polynomial::new().interpolate(times, strikes, prices))
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::with_interpolator(
  factory : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise,
) -> InterpolatedCPICapFloorTermPriceSurfaceData raise @base.QlError {
  {
    interpolator_: factory,
    cap_price_grid_: @linear_algebra.Matrix::new(0, 0),
    floor_price_grid_: @linear_algebra.Matrix::new(0, 0),
    cap_interpolation_: @interpolations.Interpolation2D::new(),
    floor_interpolation_: @interpolations.Interpolation2D::new(),
  }
}

///|
/// Replaces the protected C++ two-dimensional interpolation factory.
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::set_interpolator(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  factory : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise,
) -> Unit {
  self.interpolator_ = factory
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::set_cap_price_grid(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  prices : @linear_algebra.Matrix,
) -> Unit {
  self.cap_price_grid_.assign(prices)
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::set_floor_price_grid(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  prices : @linear_algebra.Matrix,
) -> Unit {
  self.floor_price_grid_.assign(prices)
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::set_cap_interpolation(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  interpolation : @interpolations.Interpolation2D,
) -> Unit {
  self.cap_interpolation_ = interpolation.copy()
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::set_floor_interpolation(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  interpolation : @interpolations.Interpolation2D,
) -> Unit {
  self.floor_interpolation_ = interpolation.copy()
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::cap_price(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  surface : &CPICapFloorTermPriceSurface,
  date : @time.Date,
  strike : Double,
) -> Double raise @base.QlError {
  interpolated_cpi_cap_price(surface, self.cap_interpolation_, date, strike)
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::floor_price(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
  surface : &CPICapFloorTermPriceSurface,
  date : @time.Date,
  strike : Double,
) -> Double raise @base.QlError {
  interpolated_cpi_floor_price(surface, self.floor_interpolation_, date, strike)
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::cap_price_grid(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
) -> @linear_algebra.Matrix {
  self.cap_price_grid_.copy()
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurfaceData::floor_price_grid(
  self : InterpolatedCPICapFloorTermPriceSurfaceData,
) -> @linear_algebra.Matrix {
  self.floor_price_grid_.copy()
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurface::interpolated_data(
  self : InterpolatedCPICapFloorTermPriceSurface,
) -> InterpolatedCPICapFloorTermPriceSurfaceData {
  self.interpolated_
}

///|
/// Builds price interpolations eagerly. The factory takes times, strikes and
/// a matrix with strikes in rows and maturities in columns.
pub fn InterpolatedCPICapFloorTermPriceSurface::new(
  nominal : Double,
  base_rate : Double,
  observation_lag : @time.Period,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  zero_inflation_index : @inflation_term.ZeroInflationIndex,
  interpolation_type : @inflation_term.InterpolationType,
  nominal_ts : @observe.Handle[&@yield.YieldTermStructure],
  cap_strikes : Array[Double],
  floor_strikes : Array[Double],
  maturities : Array[@time.Period],
  cap_prices : @linear_algebra.Matrix,
  floor_prices : @linear_algebra.Matrix,
  interpolator? : (Array[Double], Array[Double], @linear_algebra.Matrix) -> @interpolations.Interpolation2D raise,
) -> InterpolatedCPICapFloorTermPriceSurface raise {
  let surface_base_ = CPICapFloorTermPriceSurfaceBase::new(
    nominal, base_rate, observation_lag, calendar, business_day_convention, day_counter,
    zero_inflation_index, interpolation_type, nominal_ts, cap_strikes, floor_strikes,
    maturities, cap_prices, floor_prices,
  )
  let interpolated_ = match interpolator {
    Some(factory) =>
      InterpolatedCPICapFloorTermPriceSurfaceData::with_interpolator(factory)
    None => InterpolatedCPICapFloorTermPriceSurfaceData::new()
  }
  let self = { surface_base_, interpolated_, }
  self.perform_calculations()
  self
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurface::zero_inflation_index(
  self : InterpolatedCPICapFloorTermPriceSurface,
) -> @inflation_term.ZeroInflationIndex {
  let surface : &CPICapFloorTermPriceSurface = self
  surface.zero_inflation_index()
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurface::atm_rate(
  self : InterpolatedCPICapFloorTermPriceSurface,
  maturity : @time.Date,
) -> Double raise @base.QlError {
  let surface : &CPICapFloorTermPriceSurface = self
  surface.atm_rate(maturity)
}

///|
pub fn InterpolatedCPICapFloorTermPriceSurface::max_date_checked(
  self : InterpolatedCPICapFloorTermPriceSurface,
) -> @time.Date raise @base.QlError {
  let surface : &CPICapFloorTermPriceSurface = self
  surface.max_date_checked()
}

///|
fn matching_cpi_strike(strikes : Array[Double], strike : Double) -> Int32? {
  for i, quoted_strike in strikes {
    if @ql_math.close_enough(quoted_strike, strike) {
      return Some(i)
    }
  }
  None
}

///|
/// Rebuilds the cap and floor surfaces from the quotes and current curves.
pub fn InterpolatedCPICapFloorTermPriceSurface::perform_calculations(
  self : InterpolatedCPICapFloorTermPriceSurface,
) -> Unit raise {
  perform_interpolated_cpi_price_calculations(self, self.interpolated_)
}

///|
/// Rebuilds interpolation state for a derived surface using its virtual CPI
/// date conversion and ATM methods (K0055).
pub fn perform_interpolated_cpi_price_calculations(
  surface : &CPICapFloorTermPriceSurface,
  state : InterpolatedCPICapFloorTermPriceSurfaceData,
) -> Unit raise {
  let base = CPICapFloorTermPriceSurface::surface_base(surface)
  let strikes = base.strikes_
  let maturities = base.maturities_
  let null_price : Double = @base.null()
  state.cap_price_grid_.swap(
    @linear_algebra.Matrix::new(
      strikes.length(),
      maturities.length(),
      fill=null_price,
    ),
  )
  state.floor_price_grid_.swap(
    @linear_algebra.Matrix::new(
      strikes.length(),
      maturities.length(),
      fill=null_price,
    ),
  )
  @base.ql_require(!base.nominal_ts_.empty(), "Yts is empty!!!")
  for j, maturity in maturities {
    let option_date = CPICapFloorTermPriceSurface::cpi_option_date_from_tenor(
      surface, maturity,
    )
    let discount = @yield.YieldTermStructure::discount(
      base.nominal_ts_.get(),
      option_date,
    )
    let atm_quote = surface.atm_rate(
      CPICapFloorTermPriceSurface::cpi_option_date_from_tenor(surface, maturity),
    )
    // QuantLib uses the raw tenor length even for tenors quoted in months.
    let exponent = maturity.length().to_double()
    let discounted_atm = @core_math.pow(1.0 + atm_quote, exponent) * discount
    for i, strike in strikes {
      let cumulative_strike = @core_math.pow(1.0 + strike, exponent)
      let floor_index = matching_cpi_strike(base.floor_strikes_, strike)
      let cap_index = matching_cpi_strike(base.cap_strikes_, strike)
      if floor_index is Some(row) {
        let floor = base.floor_prices_[(row, j)]
        state.floor_price_grid_[(i, j)] = floor
        if cap_index is None {
          state.cap_price_grid_[(i, j)] = floor +
            discounted_atm -
            cumulative_strike * discount
        }
      }
      if cap_index is Some(row) {
        let cap = base.cap_prices_[(row, j)]
        state.cap_price_grid_[(i, j)] = cap
        if floor_index is None {
          state.floor_price_grid_[(i, j)] = cap +
            cumulative_strike * discount -
            discounted_atm
        }
      }
    }
  }

  for i in 0..<strikes.length() {
    for j in 0..<maturities.length() {
      if state.cap_price_grid_[(i, j)] == null_price {
        @base.ql_require(
          false,
          "InterpolatedCPICapFloorTermPriceSurface: did not fill call price matrix at (\{i},\{j}), this is unexpected",
        )
      }
      if state.floor_price_grid_[(i, j)] == null_price {
        @base.ql_require(
          false,
          "InterpolatedCPICapFloorTermPriceSurface: did not fill floor price matrix at (\{i},\{j}), this is unexpected",
        )
      }
    }
  }

  base.maturity_times_ = maturities.map(maturity => {
    @curvebase.TermStructure::time_from_reference(
      surface,
      CPICapFloorTermPriceSurface::cpi_option_date_from_tenor(surface, maturity),
    )
  })
  state.set_cap_interpolation(
    (state.interpolator_)(base.maturity_times_, strikes, state.cap_price_grid_),
  )
  state.cap_interpolation_.enable_extrapolation()
  state.set_floor_interpolation(
    (state.interpolator_)(
      base.maturity_times_,
      strikes,
      state.floor_price_grid_,
    ),
  )
  state.floor_interpolation_.enable_extrapolation()
}

///|
pub impl @observe.Observable for InterpolatedCPICapFloorTermPriceSurface with fn node(
  self,
) {
  self.surface_base_.term_structure_.node
}

///|
pub impl @curvebase.TermStructure for InterpolatedCPICapFloorTermPriceSurface with fn base(
  self,
) {
  self.surface_base_.term_structure_
}

///|
pub impl @curvebase.TermStructure for InterpolatedCPICapFloorTermPriceSurface with fn max_date(
  self,
) {
  // The inherited MoonBit slot cannot raise. max_date_checked propagates
  // reference-date and date-arithmetic errors.
  self.max_date_checked() catch {
    _ => @base.null()
  }
}

///|
pub impl @curvebase.TermStructure for InterpolatedCPICapFloorTermPriceSurface with fn max_time(
  self,
) raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(self, self.max_date_checked())
}

///|
pub impl CPICapFloorTermPriceSurface for InterpolatedCPICapFloorTermPriceSurface with fn surface_base(
  self,
) {
  self.surface_base_
}

///|
pub impl CPICapFloorTermPriceSurface for InterpolatedCPICapFloorTermPriceSurface with fn price(
  self,
  date,
  strike,
) raise @base.QlError {
  let surface : &CPICapFloorTermPriceSurface = self
  interpolated_cpi_price(surface, date, strike)
}

///|
/// Reuses the interpolated price formula while dispatching cap and floor
/// pricing through the actual surface implementation (K0055).
pub fn interpolated_cpi_price(
  surface : &CPICapFloorTermPriceSurface,
  date : @time.Date,
  strike : Double,
) -> Double raise @base.QlError {
  let atm = surface.atm_rate(date)
  if strike > atm {
    CPICapFloorTermPriceSurface::cap_price(surface, date, strike)
  } else {
    CPICapFloorTermPriceSurface::floor_price(surface, date, strike)
  }
}

///|
pub fn interpolated_cpi_cap_price(
  surface : &CPICapFloorTermPriceSurface,
  interpolation : @interpolations.Interpolation2D,
  date : @time.Date,
  strike : Double,
) -> Double raise @base.QlError {
  let time = @curvebase.TermStructure::time_from_reference(surface, date)
  @base.ql_wrap(() => interpolation.call(time, strike))
}

///|
pub fn interpolated_cpi_floor_price(
  surface : &CPICapFloorTermPriceSurface,
  interpolation : @interpolations.Interpolation2D,
  date : @time.Date,
  strike : Double,
) -> Double raise @base.QlError {
  let time = @curvebase.TermStructure::time_from_reference(surface, date)
  @base.ql_wrap(() => interpolation.call(time, strike))
}

///|
pub impl CPICapFloorTermPriceSurface for InterpolatedCPICapFloorTermPriceSurface with fn cap_price(
  self,
  date,
  strike,
) raise @base.QlError {
  let surface : &CPICapFloorTermPriceSurface = self
  self.interpolated_.cap_price(surface, date, strike)
}

///|
pub impl CPICapFloorTermPriceSurface for InterpolatedCPICapFloorTermPriceSurface with fn floor_price(
  self,
  date,
  strike,
) raise @base.QlError {
  let surface : &CPICapFloorTermPriceSurface = self
  self.interpolated_.floor_price(surface, date, strike)
}

///|
pub extend InterpolatedCPICapFloorTermPriceSurface with CPICapFloorTermPriceSurface::{
  price,
  cap_price,
  floor_price,
  price_tenor,
  cap_price_tenor,
  floor_price_tenor,
  cpi_option_date_from_tenor,
  observation_lag,
  frequency,
  base_date,
  base_rate,
  nominal,
  business_day_convention,
  strikes,
  cap_strikes,
  floor_strikes,
  maturities,
  cap_prices,
  floor_prices,
  min_strike,
  max_strike,
  min_date,
}
