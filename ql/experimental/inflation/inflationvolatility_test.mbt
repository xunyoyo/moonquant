// Ported from QuantLib v1.44 test-suite/inflationvolatility.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
priv struct InflationVolatilityFixture {
  prices : @inflation.InterpolatedYoYCapFloorTermPriceSurface
  yoy_index : @inflation_term.YoYInflationIndex
  nominal : @observe.Handle[&@yield.YieldTermStructure]
  calendar : @time.Calendar
  day_counter : @time.DayCounter
}

///|
pub(all) struct RepricingYoYStripper {
  base : @inflation.YoYOptionletStripperBase
  mut generation : Int32
}

///|
pub(all) struct PreloadedYoYStripper {
  state : @inflation.InterpolatedYoYOptionletStripperBase
}

///|
pub impl @inflation.YoYOptionletStripper for PreloadedYoYStripper with fn base(
  self,
) {
  self.state.stripper_base
}

///|
pub impl @inflation.YoYOptionletStripper for PreloadedYoYStripper with fn initialize(
  _,
  _,
  _,
  _,
) raise {

}

///|
pub impl @inflation.YoYOptionletStripper for PreloadedYoYStripper with fn min_strike(
  self,
) {
  @inflation.YoYOptionletStripper::strikes(self)[0]
}

///|
pub impl @inflation.YoYOptionletStripper for PreloadedYoYStripper with fn max_strike(
  self,
) {
  @inflation.YoYOptionletStripper::strikes(self)[1]
}

///|
pub impl @inflation.YoYOptionletStripper for PreloadedYoYStripper with fn strikes(
  _,
) {
  [0.01, 0.02]
}

///|
pub impl @inflation.YoYOptionletStripper for PreloadedYoYStripper with fn slice(
  self,
  date,
) raise @base.QlError {
  self.state.slice_base(self, date)
}

///|
pub impl @inflation.YoYOptionletStripper for RepricingYoYStripper with fn base(
  self,
) {
  self.base
}

///|
pub impl @inflation.YoYOptionletStripper for RepricingYoYStripper with fn initialize(
  self,
  surface,
  pricer,
  _,
) {
  self.base.price_surface_ = Some(surface)
  self.base.pricer_ = Some(pricer)
  self.base.lag_ = surface.observation_lag()
  self.base.frequency_ = surface.frequency()
  self.base.index_is_interpolated_ = surface.index_is_interpolated()
  self.generation += 1
}

///|
pub impl @inflation.YoYOptionletStripper for RepricingYoYStripper with fn min_strike(
  self,
) {
  @inflation.YoYOptionletStripper::strikes(self)[0]
}

///|
pub impl @inflation.YoYOptionletStripper for RepricingYoYStripper with fn max_strike(
  self,
) {
  let strikes = @inflation.YoYOptionletStripper::strikes(self)
  strikes[strikes.length() - 1]
}

///|
pub impl @inflation.YoYOptionletStripper for RepricingYoYStripper with fn strikes(
  self,
) {
  match self.base.price_surface_ {
    Some(surface) => surface.strikes()
    None => []
  }
}

///|
pub impl @inflation.YoYOptionletStripper for RepricingYoYStripper with fn slice(
  self,
  date,
) raise {
  guard self.base.price_surface_ is Some(surface) else {
    @base.ql_fail("stripper has not been initialized")
  }
  let time = @curvebase.TermStructure::time_from_reference(surface, date)
  let (times, rates) = surface.atm_yoy_swap_time_rates()
  let level = if rates.is_empty() { 0.02 } else { rates[0] }
  let level = level + self.generation.to_double() * 0.001
  let mut vol = 0.01 + time * 0.0001 + level * 0.0
  let strikes = surface.strikes()
  if times.is_empty() {
    vol = vol + 0.0
  }
  (strikes, strikes.map(_ => vol))
}

///|
fn inflation_volatility_fixture() -> InflationVolatilityFixture raise {
  let today = @time.Date::new(2007, 11, 23)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let times = [
    0.0109589, 0.0684932, 0.263014, 0.317808, 0.567123, 0.816438, 1.06575, 1.31507,
    1.56438, 2.0137, 3.01918, 4.01644, 5.01644, 6.01644, 7.01644, 8.01644, 9.02192,
    10.0192, 12.0192, 15.0247, 20.0301, 25.0356, 30.0329, 40.0384, 50.0466,
  ]
  let nominal_rates = [
    0.0415600, 0.0426840, 0.0470980, 0.0458506, 0.0449550, 0.0439784, 0.0431887,
    0.0426604, 0.0422925, 0.0424591, 0.0421477, 0.0421853, 0.0424016, 0.0426969,
    0.0430804, 0.0435011, 0.0439368, 0.0443825, 0.0452589, 0.0463389, 0.0472636,
    0.0473401, 0.0470629, 0.0461092, 0.0450794,
  ]
  let nominal_dates = times.map(time => {
    let years = time.to_int()
    let days = ((time - years.to_double()) * 365.0).to_int()
    today.add_period(@time.Period::new(years, @time.Years)).add_days(days)
  })
  let cubic = @interpolations.InterpolationFactory::without_update_flag((xs, ys) => {
    @interpolations.Cubic::new().interpolate(xs, ys)
  })
  let nominal_curve = @yield.InterpolatedZeroCurve::new(
    nominal_dates,
    nominal_rates,
    day_counter,
    interpolator=cubic,
  )
  let nominal : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  nominal.link_to(Some(nominal_curve), register_as_observer=false)

  let yoy_rates = [
    0.0237951, 0.0238749, 0.0240334, 0.0241934, 0.0243567, 0.0245323, 0.0247213,
    0.0249348, 0.0251768, 0.0254337, 0.0257258, 0.0260217, 0.0263006, 0.0265538,
    0.0267803, 0.0269378, 0.0270608, 0.0271363, 0.0272, 0.0272512, 0.0272927, 0.027317,
    0.0273615, 0.0273811, 0.0274063, 0.0274307, 0.0274625, 0.027527, 0.0275952, 0.0276734,
    0.027794,
  ]
  let base_date = @inflation_term.inflation_period(
      today.sub_period(@time.Period::new(1, @time.Months)),
      @time.Monthly,
    ).0
  let cap_start_date = calendar.advance(
    today,
    -2,
    @time.Months,
    convention=@time.ModifiedFollowing,
  )
  let yoy_dates = [base_date]
  for i in 1..<yoy_rates.length() {
    yoy_dates.push(
      calendar.advance(
        cap_start_date,
        i,
        @time.Years,
        convention=@time.ModifiedFollowing,
      ),
    )
  }
  let yoy_curve = @curves.InterpolatedYoYInflationCurve::new(
    today,
    yoy_dates,
    yoy_rates,
    @time.Monthly,
    day_counter,
  )
  let yoy_handle : @observe.Handle[&@inflation_term.YoYInflationTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  yoy_handle.link_to(Some(yoy_curve))
  let yoy_index = @inflation_term.YoYInflationIndex::from_underlying(
    @inflation_indexes.EUHICP::new().as_zero_inflation_index(),
    term_structure=yoy_handle,
  )
  let cap_prices = @linear_algebra.Matrix::from_rows([
    [116.225, 204.945, 296.285, 434.29, 654.47, 844.775, 1132.33],
    [34.305, 71.575, 114.1, 184.33, 307.595, 421.395, 602.35],
    [6.37, 19.085, 35.635, 66.42, 127.69, 189.685, 296.195],
    [1.325, 5.745, 12.585, 26.945, 58.95, 94.08, 158.985],
    [0.501, 2.37, 5.38, 13.065, 31.91, 53.95, 96.97],
    [0.501, 0.695, 1.47, 4.415, 12.86, 23.75, 46.7],
  ])
  let floor_prices = @linear_algebra.Matrix::from_rows([
    [0.501, 0.851, 2.44, 6.645, 16.23, 26.85, 46.365],
    [0.501, 2.236, 5.555, 13.075, 28.46, 44.525, 73.08],
    [1.025, 3.935, 9.095, 19.64, 39.93, 60.375, 96.02],
    [2.465, 7.885, 16.155, 31.6, 59.34, 86.21, 132.045],
    [6.9, 17.92, 32.085, 56.08, 95.95, 132.85, 194.18],
    [23.52, 47.625, 74.085, 114.355, 175.72, 229.565, 316.285],
  ])
  let prices = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
    0U,
    @time.Period::new(3, @time.Months),
    yoy_index,
    @inflation_term.Linear,
    nominal,
    day_counter,
    calendar,
    @time.ModifiedFollowing,
    [0.02, 0.025, 0.03, 0.035, 0.04, 0.05],
    [-0.01, 0.0, 0.005, 0.01, 0.015, 0.02],
    [3, 5, 7, 10, 15, 20, 30].map(year => @time.Period::new(year, @time.Years)),
    cap_prices,
    floor_prices,
    interpolator2d=@interpolations.Bicubic::interpolate,
    interpolator1d=cubic,
  )
  { prices, yoy_index, nominal, calendar, day_counter, }
}

///|
test "inflationvolatility.cpp::testYoYPriceSurfaceToVol" {
  @observe.with_saved_settings(() => {
    let fixture = inflation_volatility_fixture()
    let empty_volatility : @observe.Handle[
      &@inflation_volatility.YoYOptionletVolatilitySurface,
    ] = @observe.Handle::new(@observe.Observable::node)
    let pricer = @inflation_engine.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
      fixture.yoy_index,
      empty_volatility,
      fixture.nominal,
    )
    let stripper = @inflation.InterpolatedYoYOptionletStripper::new()
    let surface = @inflation.KInterpolatedYoYOptionletVolatilitySurface::new(
      0,
      fixture.calendar,
      @time.ModifiedFollowing,
      fixture.day_counter,
      fixture.prices.observation_lag(),
      fixture.prices,
      pricer,
      stripper,
      -0.5,
    )
    let base_date = @inflation_volatility.YoYOptionletVolatilitySurface::base_date(
      surface,
    )
    let expected_by_year = [
      (
        1,
        [
          0.0129, 0.0094, 0.0083, 0.0073, 0.0064, 0.0058, 0.0042, 0.0046, 0.0053,
          0.0064, 0.0098,
        ],
      ),
      (
        3,
        [
          0.0080, 0.0058, 0.0051, 0.0045, 0.0040, 0.0035, 0.0026, 0.0028, 0.0033,
          0.0040, 0.0061,
        ],
      ),
    ]
    for row in expected_by_year {
      let (years, expected) = row
      let date = base_date.add_period(@time.Period::new(years, @time.Years))
      let (strikes, values) = surface.d_slice(date)
      assert_eq(strikes.length(), expected.length())
      for i in 0..<strikes.length() {
        assert_true(
          (values[i] - expected[i]).abs() < 0.0001,
          msg="could not recover \{years}yr vol at strike \{strikes[i]}: \{values[i]} vs \{expected[i]}",
        )
      }
    }
    // Exercise the strike interpolation through the inherited time API.
    let term : &@curvebase.TermStructure = surface
    let reference = term.reference_date()
    assert_eq(
      term.max_date(),
      reference.add_period(@time.Period::new(30, @time.Years)),
    )
    assert_eq(surface.min_strike(), stripper.min_strike())
    assert_eq(surface.max_strike(), stripper.max_strike())
    let slice_date = reference.add_period(@time.Period::new(1, @time.Years))
    let (strikes, values) = surface.d_slice(slice_date)
    let strike = (strikes[0] + strikes[1]) / 2.0
    let expected = (values[0] + values[1]) / 2.0
    values[0] = 0.0
    let actual = @inflation_volatility.YoYOptionletVolatilitySurface::volatility_time(
      surface, 1.0, strike,
    )
    @testkit.assert_golden(actual, expected, atol=1.0e-15, rtol=0.0)
  })
}

///|
test "inflationvolatility.cpp::testYoYPriceSurfaceToATM" {
  @observe.with_saved_settings(() => {
    let prices = inflation_volatility_fixture().prices
    let (times, rates) = prices.atm_yoy_swap_time_rates()
    let (dates, _) = prices.atm_yoy_swap_date_rates()
    let cached_curve = [
      0.024586, 0.0247575, 0.0249396, 0.0252596, 0.0258498, 0.0262883, 0.0267915,
    ]
    let swaps = [
      0.024586, 0.0247575, 0.0249396, 0.0252596, 0.0258498, 0.0262883, 0.0267915,
    ]
    let yoy = [
      0.0247659, 0.0251437, 0.0255945, 0.0265015, 0.0280457, 0.0285534, 0.0295884,
    ]
    let eps = 2.0e-5
    assert_eq(times.length(), cached_curve.length())
    assert_eq(dates.length(), swaps.length())
    for i in 0..<times.length() {
      assert_true(
        (rates[i] - cached_curve[i]).abs() < eps,
        msg="could not recover cached YoY swap curve: \{rates[i]} vs \{cached_curve[i]}",
      )
    }
    for i in 0..<dates.length() {
      let rate = prices.atm_yoy_swap_rate(dates[i])
      assert_true(
        (rate - swaps[i]).abs() < eps,
        msg="could not recover YoY swap rate at \{dates[i]}: \{rate} vs \{swaps[i]}",
      )
    }
    for i in 0..<dates.length() {
      let rate = prices.atm_yoy_rate(dates[i])
      assert_true(
        (rate - yoy[i]).abs() < eps,
        msg="could not recover cached YoY curve at \{dates[i]}: \{rate} vs \{yoy[i]}",
      )
    }
  })
}

///|
test "inflationvolatility.cpp::testConstantVolatilityQuoteIsObserved" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let quote = @quotes.SimpleQuote::new(Some(0.01))
    let handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
      @observe.Observable::node,
    )
    handle.link_to(Some(quote))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let cpi = @inflation_volatility.ConstantCPIVolatility::with_quote(
      handle,
      0,
      calendar,
      @time.Following,
      day_counter,
      lag,
      @time.Monthly,
      false,
    )
    let yoy = @inflation_volatility.ConstantYoYOptionletVolatility::with_quote(
      handle,
      0,
      calendar,
      @time.Following,
      day_counter,
      lag,
      @time.Monthly,
      false,
    )
    let cpi_flag = @observe.Node::new()
    let yoy_flag = @observe.Node::new()
    cpi_flag.register_with(@observe.Observable::node(cpi))
    yoy_flag.register_with(@observe.Observable::node(yoy))
    let cpi_revision = cpi_flag.verify()
    let yoy_revision = yoy_flag.verify()
    quote.set_value(0.02)
    assert_true(cpi_flag.verify() > cpi_revision)
    assert_true(yoy_flag.verify() > yoy_revision)
    @testkit.assert_close_percent(
      @inflation_volatility.CPIVolatilitySurface::volatility_time(
        cpi, 1.0, 0.02,
      ),
      0.02,
      1.0e-10,
    )
    @testkit.assert_close_percent(
      @inflation_volatility.YoYOptionletVolatilitySurface::volatility_time(
        yoy, 1.0, 0.02,
      ),
      0.02,
      1.0e-10,
    )
  })
}

///|
test "reinitializing YoY stripper retains its original curves and appends new ones" {
  @observe.with_saved_settings(() => {
    let fixture = inflation_volatility_fixture()
    let empty_vol : @observe.Handle[
      &@inflation_volatility.YoYOptionletVolatilitySurface,
    ] = @observe.Handle::new(@observe.Observable::node)
    let pricer = @inflation_engine.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
      fixture.yoy_index,
      empty_vol,
      fixture.nominal,
    )
    let stripper = @inflation.InterpolatedYoYOptionletStripper::new()
    stripper.initialize(fixture.prices, pricer, -0.5)
    let date = fixture.prices
      .base_date()
      .add_period(@time.Period::new(1, @time.Years))
    let (_, first) = stripper.slice(date)
    let surface_base = @inflation.YoYCapFloorTermPriceSurface::surface_base(
      fixture.prices,
    )
    let altered_floors = surface_base.floor_prices_.copy()
    for row in 0..<altered_floors.rows() {
      for column in 0..<altered_floors.columns() {
        altered_floors.set(
          (row, column),
          altered_floors.get_checked(row, column) + 0.01,
        )
      }
    }
    let second_surface = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
      0U,
      fixture.prices.observation_lag(),
      fixture.yoy_index,
      @inflation_term.Linear,
      fixture.nominal,
      fixture.day_counter,
      fixture.calendar,
      @time.ModifiedFollowing,
      fixture.prices.cap_strikes(),
      fixture.prices.floor_strikes(),
      fixture.prices.maturities(),
      surface_base.cap_prices_,
      altered_floors,
      interpolator2d=@interpolations.Bicubic::interpolate,
    )
    stripper.initialize(second_surface, pricer, -0.5)
    let (_, after_reinitialize) = stripper.slice(date)
    assert_eq(after_reinitialize, first)
    assert_eq(stripper.protected_state().vol_curves.length(), 22)
  })
}

///|
test "derived YoY stripper can slice installed curves without a price surface" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let state = @inflation.InterpolatedYoYOptionletStripperBase::new()
    let first : &@inflation_volatility.YoYOptionletVolatilitySurface = @inflation_volatility.ConstantYoYOptionletVolatility::new(
      0.01,
      0,
      calendar,
      @time.Following,
      day_counter,
      lag,
      @time.Monthly,
      false,
      min_strike=-1.0,
      max_strike=3.0,
    )
    let second : &@inflation_volatility.YoYOptionletVolatilitySurface = @inflation_volatility.ConstantYoYOptionletVolatility::new(
      0.02,
      0,
      calendar,
      @time.Following,
      day_counter,
      lag,
      @time.Monthly,
      false,
      min_strike=-1.0,
      max_strike=3.0,
    )
    state.vol_curves.push(first)
    state.vol_curves.push(second)
    let stripper : &@inflation.YoYOptionletStripper = PreloadedYoYStripper::{
      state,
    }
    assert_true(stripper.base().price_surface_ is None)
    let (strikes, vols) = stripper.slice(
      today.add_period(@time.Period::new(1, @time.Years)),
    )
    assert_eq(strikes, [0.01, 0.02])
    @testkit.assert_golden(vols[0], 0.01, atol=1.0e-15, rtol=0.0)
    @testkit.assert_golden(vols[1], 0.02, atol=1.0e-15, rtol=0.0)
  })
}

///|
test "failed first calibration leaves the new strike grid observable" {
  @observe.with_saved_settings(() => {
    let fixture = inflation_volatility_fixture()
    let empty_vol : @observe.Handle[
      &@inflation_volatility.YoYOptionletVolatilitySurface,
    ] = @observe.Handle::new(@observe.Observable::node)
    let pricer = @inflation_engine.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
      fixture.yoy_index,
      empty_vol,
      fixture.nominal,
    )
    let stripper = @inflation.InterpolatedYoYOptionletStripper::new()
    let outcome = Ok(stripper.initialize(fixture.prices, pricer, 1.0e300)) catch {
      error => Err(error)
    }
    assert_true(outcome is Err(_))
    assert_eq(stripper.strikes(), fixture.prices.strikes())
    assert_eq(stripper.min_strike(), -0.01)
    assert_eq(stripper.max_strike(), 0.05)
    assert_eq(stripper.protected_state().vol_curves.length(), 0)
  })
}

///|
test "K interpolated surface preserves same date slice across calculation refresh" {
  @observe.with_saved_settings(() => {
    let fixture = inflation_volatility_fixture()
    let empty_vol : @observe.Handle[
      &@inflation_volatility.YoYOptionletVolatilitySurface,
    ] = @observe.Handle::new(@observe.Observable::node)
    let pricer = @inflation_engine.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
      fixture.yoy_index,
      empty_vol,
      fixture.nominal,
    )
    let stripper : &@inflation.YoYOptionletStripper = RepricingYoYStripper::{
      base: @inflation.YoYOptionletStripperBase::new(),
      generation: 0,
    }
    let surface = @inflation.KInterpolatedYoYOptionletVolatilitySurface::new(
      0,
      fixture.calendar,
      @time.ModifiedFollowing,
      fixture.day_counter,
      fixture.prices.observation_lag(),
      fixture.prices,
      pricer,
      stripper,
      -0.5,
    )
    let date = @inflation_volatility.YoYOptionletVolatilitySurface::base_date(
      surface,
    ).add_period(@time.Period::new(1, @time.Years))
    let (_, before) = surface.d_slice(date)
    @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior::perform_calculations(
      surface,
    )
    let (_, after) = surface.d_slice(date)
    assert_eq(after, before)
  })
}

///|
test "downstream K surface can extend base volatility and calculation hooks" {
  @observe.with_saved_settings(() => {
    let fixture = inflation_volatility_fixture()
    let empty_vol : @observe.Handle[
      &@inflation_volatility.YoYOptionletVolatilitySurface,
    ] = @observe.Handle::new(@observe.Observable::node)
    let pricer = @inflation_engine.YoYInflationUnitDisplacedBlackCapFloorEngine::new(
      fixture.yoy_index,
      empty_vol,
      fixture.nominal,
    )
    let stripper : &@inflation.YoYOptionletStripper = RepricingYoYStripper::{
      base: @inflation.YoYOptionletStripperBase::new(),
      generation: 0,
    }
    let state = @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBase::new(
      0,
      fixture.calendar,
      @time.ModifiedFollowing,
      fixture.day_counter,
      fixture.prices.observation_lag(),
      fixture.prices,
      pricer,
      stripper,
      -0.5,
    )
    state.perform_calculations_base()
    let derived = DownstreamKSurface::{ state, }
    let date = @inflation_volatility.YoYOptionletVolatilitySurface::base_date(
      derived,
    ).add_period(@time.Period::new(1, @time.Years))
    let (strikes, values) = state.d_slice(date)
    assert_true(values[0] > 0.0)
    let base_value = state.volatility_at_date_base(
      derived,
      date,
      (strikes[0] + strikes[1]) / 2.0,
    )
    let extended_date_value = @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior::volatility_at_date_impl(
      derived,
      date,
      (strikes[0] + strikes[1]) / 2.0,
    )
    @testkit.assert_golden(
      extended_date_value,
      base_value + 0.0001,
      atol=1.0e-15,
      rtol=0.0,
    )
    let extended_time_value = @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior::volatility_at_time(
      derived,
      1.0,
      (strikes[0] + strikes[1]) / 2.0,
    )
    let time_date = @curvebase.TermStructure::reference_date(derived).add_period(
      @time.Period::new(1, @time.Years),
    )
    let base_time_value = state.volatility_at_date_base(
      derived,
      time_date,
      (strikes[0] + strikes[1]) / 2.0,
    )
    @testkit.assert_golden(
      extended_time_value,
      base_time_value + 0.0003,
      atol=1.0e-15,
      rtol=0.0,
    )
    @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior::perform_calculations(
      derived,
    )
  })
}

///|
pub(all) struct DownstreamKSurface {
  state : @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBase
}

///|
pub impl @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior for DownstreamKSurface with fn strike_surface_base(
  self,
) {
  self.state
}

///|
pub impl @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior for DownstreamKSurface with fn volatility_at_date_impl(
  self,
  date,
  strike,
) raise {
  self.state.volatility_at_date_base(self, date, strike) + 0.0001
}

///|
pub impl @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior for DownstreamKSurface with fn volatility_at_time(
  self,
  time,
  strike,
) raise {
  self.state.volatility_at_time_base(self, time, strike) + 0.0002
}

///|
pub impl @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior for DownstreamKSurface with fn perform_calculations(
  self,
) raise {
  self.state.perform_calculations_base()
}

///|
pub impl @observe.Observable for DownstreamKSurface with fn node(self) {
  self.state.yoy_base.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for DownstreamKSurface with fn base(self) {
  self.state.yoy_base.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for DownstreamKSurface with fn max_date(self) {
  @curvebase.TermStructure::max_date(self.state.cap_floor_prices)
}

///|
pub impl @curvebase.TermStructure for DownstreamKSurface with fn max_time(self) raise {
  @curvebase.TermStructure::time_from_reference(
    self,
    @curvebase.TermStructure::max_date(self),
  )
}

///|
pub impl @curvebase.TermStructure for DownstreamKSurface with fn publish_self(
  self,
) {
  @inflation_volatility.publish_yoy_optionlet_volatility_surface(self)
}

///|
pub impl @volatility.VolatilityTermStructure for DownstreamKSurface with fn volatility_base(
  self,
) {
  self.state.yoy_base.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for DownstreamKSurface with fn min_strike(
  self,
) {
  self.state.stripper.min_strike()
}

///|
pub impl @volatility.VolatilityTermStructure for DownstreamKSurface with fn max_strike(
  self,
) {
  self.state.stripper.max_strike()
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for DownstreamKSurface with fn yoy_base(
  self,
) {
  self.state.yoy_base
}

///|
pub impl @inflation_volatility.YoYOptionletVolatilitySurface for DownstreamKSurface with fn volatility_impl(
  self,
  length,
  strike,
) raise {
  @inflation.KInterpolatedYoYOptionletVolatilitySurfaceBehavior::volatility_at_time(
    self, length, strike,
  )
}
