// Ported from QuantLib v1.44 test-suite/inflationcpicapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Chris Kenyon

///|
priv struct CPIOptionMarket {
  evaluation_date : @time.Date
  calendar : @time.Calendar
  index : @inflation_term.ZeroInflationIndex
  observation_lag : @time.Period
  cap_strikes : Array[Double]
  floor_strikes : Array[Double]
  maturities : Array[@time.Period]
  cap_prices : @linear_algebra.Matrix
  floor_prices : @linear_algebra.Matrix
  surface : @inflation.InterpolatedCPICapFloorTermPriceSurface
}

///|
fn cpi_premium_matrix(
  quotes : Array[Array[Double]],
) -> @linear_algebra.Matrix raise @base.QlError {
  let prices = @linear_algebra.Matrix::new(quotes[0].length(), quotes.length())
  for j, row in quotes {
    for i, quote in row {
      prices[(i, j)] = quote / 10000.0
    }
  }
  prices
}

///|
fn with_cpi_option_market(run : (CPIOptionMarket) -> Unit raise) -> Unit raise {
  @observe.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.UnitedKingdom::new()),
    )
    let evaluation_date = calendar.adjust(@time.Date::new(2010, 6, 1))
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let convention = @time.ModifiedFollowing
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let observation_lag = @time.Period::new(2, @time.Months)

    let historical_index = @inflation_indexes.UKRPI::new().as_zero_inflation_index()
    defer (@curvebase.Index::clear_fixings(historical_index) catch { _ => () })
    let fixings = [
      206.1, 207.3, 208.0, 208.9, 209.7, 210.9, 209.8, 211.4, 212.1, 214.0, 215.1,
      216.8, 216.5, 217.2, 218.4, 217.7, 216.0, 212.9, 210.1, 211.4, 211.3, 211.5,
      212.8, 213.4, 213.4, 214.4, 215.3, 216.0, 216.6, 218.0, 217.9, 219.2, 220.7,
      222.8,
    ]
    let first_fixing = @time.Date::new(2007, 7, 1)
    for i, fixing in fixings {
      @curvebase.Index::add_fixing(
        historical_index,
        first_fixing.add_period(@time.Period::new(i, @time.Months)),
        fixing,
        force_overwrite=true,
      )
    }

    let nominal_data = [
      (2010, 6, 2, 0.499997),
      (2010, 6, 3, 0.524992),
      (2010, 6, 8, 0.524974),
      (2010, 6, 15, 0.549942),
      (2010, 6, 22, 0.549913),
      (2010, 7, 1, 0.574864),
      (2010, 8, 2, 0.624668),
      (2010, 9, 1, 0.724338),
      (2010, 9, 16, 0.769461),
      (2010, 12, 1, 0.997501),
      (2011, 3, 17, 0.916996),
      (2011, 6, 16, 0.984339),
      (2011, 9, 22, 1.06085),
      (2011, 12, 22, 1.141788),
      (2012, 6, 1, 1.504426),
      (2013, 6, 3, 1.92064),
      (2014, 6, 2, 2.290824),
      (2015, 6, 1, 2.614394),
      (2016, 6, 1, 2.887445),
      (2017, 6, 1, 3.122128),
      (2018, 6, 1, 3.322511),
      (2019, 6, 3, 3.483997),
      (2020, 6, 1, 3.616896),
      (2022, 6, 1, 3.8281),
      (2025, 6, 2, 4.0341),
      (2030, 6, 3, 4.070854),
      (2035, 6, 1, 4.023202),
      (2040, 6, 1, 3.954748),
      (2050, 6, 1, 3.870953),
      (2060, 6, 1, 3.85298),
      (2070, 6, 2, 3.757542),
      (2080, 6, 3, 3.651379),
    ]
    let nominal_dates = []
    let nominal_rates = []
    for (year, month, day, rate) in nominal_data {
      nominal_dates.push(@time.Date::new(year, month, day))
      nominal_rates.push(rate / 100.0)
    }
    let nominal_curve = @yield.InterpolatedZeroCurve::new(
      nominal_dates, nominal_rates, day_counter,
    )
    let nominal_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    nominal_handle.link_to(Some(nominal_curve))

    let zciis_data = [
      (2011, 3.087),
      (2012, 3.12),
      (2013, 3.059),
      (2014, 3.11),
      (2015, 3.15),
      (2016, 3.207),
      (2017, 3.253),
      (2018, 3.288),
      (2019, 3.314),
      (2020, 3.401),
      (2022, 3.458),
      (2025, 3.52),
      (2030, 3.655),
      (2035, 3.668),
      (2040, 3.695),
      (2050, 3.634),
      (2060, 3.629),
    ]
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for (year, rate) in zciis_data {
      helpers.push(
        @curves.ZeroCouponInflationSwapHelper::new(
          @quotes.make_quote_handle(rate / 100.0),
          observation_lag,
          @time.Date::new(year, 6, 1),
          calendar,
          convention,
          day_counter,
          historical_index,
          @inflation_term.Flat,
        ),
      )
    }
    let inflation_curve = @curves.PiecewiseZeroInflationCurve::new(
      evaluation_date,
      historical_index.last_fixing_date(),
      @inflation_term.InflationIndex::frequency(historical_index),
      day_counter,
      helpers,
    )
    let inflation_handle : @observe.Handle[
      &@inflation_term.ZeroInflationTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    inflation_handle.link_to(Some(inflation_curve))
    let index = @inflation_indexes.UKRPI::new(term_structure=inflation_handle).as_zero_inflation_index()

    let maturities = [3, 5, 7, 10, 15, 20, 30].map(years => {
      @time.Period::new(years, @time.Years)
    })
    let cap_strikes = [0.03, 0.04, 0.05, 0.06]
    let floor_strikes = [-0.01, 0.0, 0.01, 0.02]
    let cap_prices = cpi_premium_matrix([
      [227.6, 100.27, 38.8, 14.94],
      [345.32, 127.9, 40.59, 14.11],
      [477.95, 170.19, 50.62, 16.88],
      [757.81, 303.95, 107.62, 43.61],
      [1140.73, 481.89, 168.4, 63.65],
      [1537.6, 607.72, 172.27, 54.87],
      [2211.67, 839.24, 184.75, 45.03],
    ])
    let floor_prices = cpi_premium_matrix([
      [15.62, 28.38, 53.61, 104.6],
      [21.45, 36.73, 66.66, 129.6],
      [24.45, 42.08, 77.04, 152.24],
      [39.25, 63.52, 109.2, 203.44],
      [36.82, 63.62, 116.97, 232.73],
      [39.7, 67.47, 121.79, 238.56],
      [41.48, 73.9, 139.75, 286.75],
    ])
    let surface = @inflation.InterpolatedCPICapFloorTermPriceSurface::new(
      1.0,
      zciis_data[0].1 / 100.0,
      observation_lag,
      calendar,
      convention,
      day_counter,
      index,
      @inflation_term.Flat,
      nominal_handle,
      cap_strikes,
      floor_strikes,
      maturities,
      cap_prices,
      floor_prices,
      interpolator=(times, strikes, prices) => {
        @interpolations.Bilinear::interpolate(times, strikes, prices)
      },
    )
    run({
      evaluation_date,
      calendar,
      index,
      observation_lag,
      cap_strikes,
      floor_strikes,
      maturities,
      cap_prices,
      floor_prices,
      surface,
    })
  })
}

///|
test "inflationcpicapfloor.cpp::cpicapfloorpricesurface" {
  with_cpi_option_market(market => {
    for i, strike in market.floor_strikes {
      for j, tenor in market.maturities {
        let expected = market.floor_prices[(i, j)]
        let actual = market.surface.floor_price_tenor(tenor, strike)
        assert_true(
          (expected - actual).abs() < 1.0e-7,
          msg="floor grid ({i}, {j}): expected {expected}, got {actual}",
        )
      }
    }
    for i, strike in market.cap_strikes {
      for j, tenor in market.maturities {
        let expected = market.cap_prices[(i, j)]
        let actual = market.surface.cap_price_tenor(tenor, strike)
        assert_true(
          (expected - actual).abs() < 1.0e-7,
          msg="cap grid ({i}, {j}): expected {expected}, got {actual}",
        )
      }
    }
    let premium = market.surface.price_tenor(
      @time.Period::new(3, @time.Years),
      0.01,
    )
    @testkit.assert_golden(
      premium,
      market.floor_prices[(2, 0)],
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "inflationcpicapfloor.cpp::cpicapfloorpricer" {
  with_cpi_option_market(market => {
    let start_date = market.evaluation_date
    let maturity = start_date.add_period(@time.Period::new(3, @time.Years))
    let base_cpi = @inflation_term.CPI::lagged_fixing(
      market.index,
      start_date,
      market.observation_lag,
      @inflation_term.Linear,
    )
    let cap = @rates_options.CPICapFloor::new(
      @valuation.Call,
      1.0,
      start_date,
      base_cpi,
      maturity,
      market.calendar,
      @time.Unadjusted,
      market.calendar,
      @time.ModifiedFollowing,
      0.03,
      market.index,
      market.observation_lag,
      observation_interpolation=@inflation_term.Linear,
    )
    let surface_handle : @observe.Handle[
      &@inflation.CPICapFloorTermPriceSurface,
    ] = @observe.Handle::new(@observe.Observable::node)
    surface_handle.link_to(Some(market.surface))
    cap.set_pricing_engine(
      @inflation.InterpolatingCPICapFloorEngine::new(surface_handle),
    )
    let cached = market.cap_prices[(0, 0)]
    let npv = @valuation.Instrument::npv(cap)
    assert_true(
      (cached - npv).abs() < 1.0e-10,
      msg="expected {cached}, got {npv}",
    )
  })
}
