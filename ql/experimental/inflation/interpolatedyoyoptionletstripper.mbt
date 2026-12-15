// Ported from QuantLib v1.44 ql/experimental/inflation/interpolatedyoyoptionletstripper.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
/// Interpolated stripping of YoY optionlet volatilities along each strike.
pub struct InterpolatedYoYOptionletStripper {
  state_ : InterpolatedYoYOptionletStripperBase
  interpolator_ : &@piecewise.BootstrapInterpolator
}

///|
/// State corresponding to the C++ protected volatility curves and base state.
pub(all) struct InterpolatedYoYOptionletStripperBase {
  stripper_base : YoYOptionletStripperBase
  mut vol_curves : Array[&@inflation_volatility.YoYOptionletVolatilitySurface]
}

///|
pub fn InterpolatedYoYOptionletStripperBase::new() -> InterpolatedYoYOptionletStripperBase {
  { stripper_base: YoYOptionletStripperBase::new(), vol_curves: [], }
}

///|
pub fn InterpolatedYoYOptionletStripper::new(
  interpolator? : &@piecewise.BootstrapInterpolator,
) -> InterpolatedYoYOptionletStripper {
  let linear : &@piecewise.BootstrapInterpolator = @piecewise.StandardBootstrapInterpolator::Linear
  {
    state_: InterpolatedYoYOptionletStripperBase::new(),
    interpolator_: interpolator.unwrap_or(linear),
  }
}

///|
/// Accesses the state for derived strippers.
pub fn InterpolatedYoYOptionletStripper::protected_state(
  self : InterpolatedYoYOptionletStripper,
) -> InterpolatedYoYOptionletStripperBase {
  self.state_
}

///|
pub fn InterpolatedYoYOptionletStripper::min_strike(
  self : InterpolatedYoYOptionletStripper,
) -> Double {
  self.strikes()[0]
}

///|
pub fn InterpolatedYoYOptionletStripper::max_strike(
  self : InterpolatedYoYOptionletStripper,
) -> Double {
  let strikes = self.strikes()
  strikes[strikes.length() - 1]
}

///|
pub fn InterpolatedYoYOptionletStripper::strikes(
  self : InterpolatedYoYOptionletStripper,
) -> Array[Double] {
  self.state_.stripper_base.price_surface_.unwrap().strikes().copy()
}

///|
pub fn InterpolatedYoYOptionletStripper::initialize(
  self : InterpolatedYoYOptionletStripper,
  surface : &YoYCapFloorTermPriceSurface,
  pricer : &@inflation_engine.YoYInflationCapFloorEngine,
  slope : Double,
) -> Unit raise {
  let state = self.state_.stripper_base
  state.price_surface_ = Some(surface)
  state.pricer_ = Some(pricer)
  let lag = surface.observation_lag()
  state.lag_ = lag
  let frequency = surface.frequency()
  state.frequency_ = frequency
  let index_is_interpolated = surface.index_is_interpolated()
  state.index_is_interpolated_ = index_is_interpolated
  let calendar = @curvebase.TermStructure::calendar(surface)
  let day_counter = @curvebase.TermStructure::day_counter(surface)
  let convention = surface.business_day_convention()
  let fixing_days = surface.fixing_days()
  let floor_strikes = surface.floor_strikes()
  let maturities = surface.maturities()
  guard floor_strikes is [.., max_floor] && maturities is [min_tenor, ..] else {
    @base.ql_fail("YoY price surface requires floor strikes and maturities")
  }
  let curve_handle = @observe.Handle::new(@observe.Observable::node)
  curve_handle.link_to(Some(surface.yoy_ts()))
  let index = YYGenericCPI::new(
    frequency,
    false,
    lag,
    Default::default(),
    term_structure=curve_handle,
  ).as_yoy_inflation_index()
  let mut option_type = @rates_options.YoYInflationCapFloorType::Floor
  for strike in surface.strikes() {
    if strike > max_floor {
      option_type = @rates_options.YoYInflationCapFloorType::Cap
    }
    let price = if option_type == @rates_options.YoYInflationCapFloorType::Cap {
      surface.cap_price_tenor(min_tenor, strike)
    } else {
      surface.floor_price_tenor(min_tenor, strike)
    }
    let lo = 0.00001
    let hi = 0.08
    let found = try {
      let objective = InitialVolatilityObjective::new(
        surface, pricer, index, option_type, strike, slope, price,
      )
      @solvers1d.Brent::new().solve_with_bracket(
        objective,
        1.0e-7,
        (hi + lo) / 2.0,
        lo,
        hi,
      )
    } catch {
      @base.QlError::_ as error =>
        @base.ql_fail(
          "failed to find solution here because: " + error.message(),
        )
      error =>
        @base.ql_fail(
          "failed to find solution here because: " + error.to_string(),
        )
    }
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for maturity in maturities {
      let quote = @quotes.QuoteHandleInput::Value(
        if option_type == @rates_options.YoYInflationCapFloorType::Cap {
          surface.cap_price_tenor(maturity, strike)
        } else {
          surface.floor_price_tenor(maturity, strike)
        },
      )
      let option_date = surface.yoy_option_date_from_tenor(maturity)
      let option_time = @curvebase.TermStructure::time_from_reference(
        surface, option_date,
      )
      let years = @core_math.floor(option_time + 0.5).to_int()
      let helper = YoYOptionletHelper::new(
        quote,
        10000.0,
        option_type,
        lag,
        day_counter,
        calendar,
        fixing_days,
        index,
        @inflation_term.InterpolationType::Flat,
        strike,
        years,
        pricer,
      )
      let constant = @inflation_volatility.ConstantYoYOptionletVolatility::new(
        found,
        0,
        calendar,
        convention,
        day_counter,
        lag,
        frequency,
        false,
        min_strike=-1.0,
        max_strike=3.0,
      )
      helper.setTermStructure(Some(constant))
      helpers.push(helper)
    }
    let first_time = @curvebase.TermStructure::time_from_reference(
      surface,
      surface.yoy_option_date_from_tenor(min_tenor),
    )
    let base_volatility = found - slope * first_time * found
    let eps = strike.max(0.02) / 1000.0
    let curve = PiecewiseYoYOptionletVolatilityCurve::new(
      0,
      calendar,
      convention,
      day_counter,
      lag,
      frequency,
      index_is_interpolated,
      strike - eps,
      strike + eps,
      base_volatility,
      helpers,
      interpolator=self.interpolator_,
    )
    @observe.LazyObjectBehavior::recalculate(curve)
    // QuantLib retains earlier curves on both repeated and failed initialization.
    self.state_.vol_curves.push(curve)
  }
}

///|
/// Protected C++ objective for matching the shortest quoted cap/floor price.
pub struct InitialVolatilityObjective {
  priv capfloor : @rates_options.YoYInflationCapFloor
  priv pricer : &@inflation_engine.YoYInflationCapFloorEngine
  priv price : Double
  priv slope : Double
  priv lag : @time.Period
  priv frequency : @time.Frequency
  priv dates : Array[@time.Date]
  priv time_span : Double
}

///|
pub fn InitialVolatilityObjective::new(
  surface : &YoYCapFloorTermPriceSurface,
  pricer : &@inflation_engine.YoYInflationCapFloorEngine,
  index : @inflation_term.YoYInflationIndex,
  option_type : @rates_options.YoYInflationCapFloorType,
  strike : Double,
  slope : Double,
  price : Double,
) -> InitialVolatilityObjective raise @base.QlError {
  let lag = surface.observation_lag()
  let frequency = @inflation_term.InflationIndex::frequency(index)
  let first_maturity = surface.min_maturity()
  let years = @core_math.floor(
    0.5 + @curvebase.TermStructure::time_from_reference(surface, first_maturity),
  ).to_int()
  let capfloor = @builders.MakeYoYInflationCapFloor::new(
      option_type,
      index,
      years,
      @curvebase.TermStructure::calendar(surface),
      lag,
      @inflation_term.InterpolationType::Flat,
    )
    .with_nominal(10000.0)
    .with_strike(strike)
    .build()
  let start = surface.base_date()
  let end = first_maturity.add_days(7)
  let start_time = @curvebase.TermStructure::time_from_reference(surface, start)
  let end_time = @curvebase.TermStructure::time_from_reference(surface, end)
  @base.ql_require(
    years > 0,
    "first maturity in price surface not > 0: \{years}",
  )
  capfloor.set_pricing_engine(pricer)
  {
    capfloor,
    pricer,
    price,
    slope,
    lag,
    frequency,
    dates: [start, end],
    time_span: end_time - start_time,
  }
}

///|
pub impl @solvers1d.SolverFunction for InitialVolatilityObjective with fn value(
  self,
  guess,
) raise {
  let curve = InterpolatedYoYOptionletVolatilityCurveBase::new(
    0,
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    @time.ModifiedFollowing,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    self.lag,
    self.frequency,
    false,
    self.dates,
    [guess - self.slope * self.time_span * guess, guess],
    -1.0,
    3.0,
  )
  let handle : @observe.Handle[
    &@inflation_volatility.YoYOptionletVolatilitySurface,
  ] = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  self.pricer.setVolatility(handle)
  self.price - @valuation.Instrument::npv(self.capfloor)
}

///|
pub impl @solvers1d.SolverFunction for InitialVolatilityObjective with fn derivative(
  _,
  _,
) raise {
  None
}

///|
pub fn InterpolatedYoYOptionletStripper::slice(
  self : InterpolatedYoYOptionletStripper,
  date : @time.Date,
) -> (Array[Double], Array[Double]) raise @base.QlError {
  self.state_.slice_base(self, date)
}

///|
/// Evaluates the stored curves using the derived stripper's strike grid.
pub fn InterpolatedYoYOptionletStripperBase::slice_base(
  self : InterpolatedYoYOptionletStripperBase,
  stripper : &YoYOptionletStripper,
  date : @time.Date,
) -> (Array[Double], Array[Double]) raise @base.QlError {
  let strikes = stripper.strikes().copy()
  @base.ql_require(
    strikes.length() <= self.vol_curves.length(),
    "YoY optionlet stripper has uncalibrated strike curves",
  )
  let vols = Array::make(strikes.length(), 0.0)
  for i in 0..<strikes.length() {
    vols[i] = @inflation_volatility.YoYOptionletVolatilitySurface::volatility(
      self.vol_curves[i],
      date,
      strikes[i],
    )
  }
  (strikes, vols)
}

///|
pub impl YoYOptionletStripper for InterpolatedYoYOptionletStripper with fn base(
  self,
) {
  self.state_.stripper_base
}

///|
pub impl YoYOptionletStripper for InterpolatedYoYOptionletStripper with fn initialize(
  self,
  surface,
  pricer,
  slope,
) raise {
  InterpolatedYoYOptionletStripper::initialize(self, surface, pricer, slope)
}

///|
pub impl YoYOptionletStripper for InterpolatedYoYOptionletStripper with fn min_strike(
  self,
) {
  self.min_strike()
}

///|
pub impl YoYOptionletStripper for InterpolatedYoYOptionletStripper with fn max_strike(
  self,
) {
  self.max_strike()
}

///|
pub impl YoYOptionletStripper for InterpolatedYoYOptionletStripper with fn strikes(
  self,
) {
  self.strikes()
}

///|
pub impl YoYOptionletStripper for InterpolatedYoYOptionletStripper with fn slice(
  self,
  date,
) raise {
  self.slice(date)
}
