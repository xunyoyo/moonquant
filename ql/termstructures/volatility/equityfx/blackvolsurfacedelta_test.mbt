// Ported from QuantLib v1.44 test-suite/blackvolsurfacedelta.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 Quaternion Risk Management Ltd
// Copyright (C) 2020 Skandinaviska Enskilda Banken AB (publ)
// Copyright (C) 2025 Paolo D'Elia
// Copyright (C) 2026 Yassine Idyiahia

///|
fn delta_surface_fixture(
  reference_date : @time.Date,
  dates : Array[@time.Date],
  vols : @linear_algebra.Matrix,
  has_atm : Bool,
  spot_value : Double,
  domestic_rate : Double,
  foreign_rate : Double,
  delta_type~ : @quotes.DeltaType = @quotes.Spot,
  atm_type~ : @quotes.AtmType = @quotes.AtmDeltaNeutral,
  interpolation_method~ : SmileInterpolationMethod = Linear,
  flat_strike_extrapolation~ : Bool = false,
  time_extrapolation_type~ : Type = FlatVolatility,
) -> BlackVolatilitySurfaceDelta raise @base.QlError {
  let day_counter = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let domestic : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, domestic_rate, day_counter,
  )
  let foreign : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, foreign_rate, day_counter,
  )
  let domestic_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let foreign_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  domestic_handle.link_to(Some(domestic))
  foreign_handle.link_to(Some(foreign))
  BlackVolatilitySurfaceDelta::new(
    reference_date,
    dates,
    [-0.25],
    [0.25],
    has_atm,
    vols,
    day_counter,
    calendar,
    @quotes.make_quote_handle(spot_value),
    domestic_handle,
    foreign_handle,
    delta_type~,
    atm_type~,
    interpolation_method~,
    flat_strike_extrapolation~,
    time_extrapolation_type~,
  )
}

///|
fn delta_surface_reference_dates(
  reference_date : @time.Date,
) -> Array[@time.Date] raise @base.QlError {
  [
    reference_date.add_period(@time.Period::new(1, @time.Months)),
    reference_date.add_period(@time.Period::new(6, @time.Months)),
    reference_date.add_period(@time.Period::new(1, @time.Years)),
    reference_date.add_period(@time.Period::new(2, @time.Years)),
  ]
}

///|
fn delta_surface_vols() -> @linear_algebra.Matrix raise @base.QlError {
  @linear_algebra.Matrix::from_rows([
    [0.15, 0.13, 0.135],
    [0.14, 0.11, 0.125],
    [0.13, 0.10, 0.12],
    [0.125, 0.095, 0.115],
  ])
}

///|
test "blackvolsurfacedelta.cpp::testBlackVolSurfaceDeltaConstantVol" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let dates = [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)]
    let vols = @linear_algebra.Matrix::new(2, 2, fill=0.10)
    let surface = delta_surface_fixture(
      reference_date, dates, vols, false, 1.0, 0.011, 0.012,
    )
    let black_vol : &BlackVolTermStructure = surface
    for time in [0.25, 0.5, 1.0, 1.5, 2.0, 2.5, 10.0] {
      let mut strike = 0.5
      while strike < 2.0 {
        @testkit.assert_close_percent(
          black_vol.black_vol_time(time, strike, extrapolate=true),
          0.10,
          1.0e-12,
        )
        strike += 0.05
      }
    }
  })
}

///|
test "blackvolsurfacedelta.cpp::testBlackVolSurfaceDeltaNonConstantVol" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let dates = delta_surface_reference_dates(reference_date)
    let surface = delta_surface_fixture(
      reference_date,
      dates,
      delta_surface_vols(),
      true,
      1.18,
      0.02,
      0.035,
    )
    let smile_1m = surface.black_vol_smile_date(dates[0])
    @testkit.assert_close_percent(
      smile_1m.volatility(1.18),
      0.13010360399,
      1.0e-8,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let smile_15d = surface.blackVolSmile(
      day_counter.year_fraction(reference_date, reference_date.add_days(15)),
    )
    @testkit.assert_close_percent(
      smile_15d.volatility(1.18),
      0.13007226607,
      1.0e-8,
    )
    let smile_3m = surface.blackVolSmile(
      day_counter.year_fraction(
        reference_date,
        reference_date.add_period(@time.Period::new(3, @time.Months)),
      ),
    )
    @testkit.assert_close_percent(
      smile_3m.volatility(1.18),
      0.115077252583,
      1.0e-8,
    )
    let smile_6m = surface.black_vol_smile_date(dates[1])
    @testkit.assert_close_percent(
      smile_6m.volatility(1.10),
      0.1411379628132,
      1.0e-8,
    )
    @testkit.assert_close_percent(
      smile_6m.volatility(1.30),
      0.136291154962,
      1.0e-8,
    )
  })
}

///|
test "blackvolsurfacedelta.cpp::testSmileInterpolation" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let dates = delta_surface_reference_dates(reference_date)
    let methods = [
      @equityfx.Linear,
      @equityfx.NaturalCubic,
      @equityfx.FinancialCubic,
      @equityfx.CubicSpline,
    ]
    let expected = [
      [
        0.11, 0.14882625471, 0.13265179475, 0.17882625471, 0.14765179475, 0.33413127354,
        0.23825897375,
      ],
      [
        0.11, 0.15285738778, 0.13548210924, 0.16572286711, 0.13314942082, 0.0, 0.0,
      ],
      [
        0.11, 0.15285738778, 0.13548210924, 0.16572286711, 0.13314942082, 0.0, 0.0,
      ],
      [
        0.11, 0.15226345029, 0.13619688725, 0.16765348886, 0.12948693808, 0.0, 0.0,
      ],
    ]
    for i in 0..<methods.length() {
      let surface = delta_surface_fixture(
        reference_date,
        dates,
        delta_surface_vols(),
        true,
        1.18,
        0.02,
        0.035,
        atm_type=@quotes.AtmSpot,
        interpolation_method=methods[i],
      )
      let smile = surface.black_vol_smile_date(dates[1])
      let strikes = [
        1.18,
        1.08,
        1.28,
        smile.min_strike() - 0.1,
        smile.max_strike() + 0.1,
        smile.min_strike() - 0.5,
        smile.max_strike() + 0.5,
      ]
      for j in 0..<strikes.length() {
        @testkit.assert_close_percent(
          smile.volatility(strikes[j]),
          expected[i][j],
          1.0e-8,
        )
      }
    }
  })
}

///|
test "blackvolsurfacedelta.cpp::testSmileSectionWithAtmLevel" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let dates = [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)]
    let spot = @quotes.make_quote_handle(1.0)
    let domestic = @yield.FlatForward::with_rate(
      reference_date, 0.011, day_counter,
    )
    let foreign = @yield.FlatForward::with_rate(
      reference_date, 0.012, day_counter,
    )
    fn curve_handle(
      curve : &@yield.YieldTermStructure,
    ) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
      let handle = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      })
      handle.link_to(Some(curve))
      handle
    }
    let surface = BlackVolatilitySurfaceDelta::new(
      reference_date,
      dates,
      [-0.25],
      [0.25],
      false,
      @linear_algebra.Matrix::new(2, 2, fill=0.10),
      day_counter,
      @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
      spot,
      curve_handle(domestic),
      curve_handle(foreign),
    )
    let black_vol : &BlackVolTermStructure = surface
    let maturity = @time.Date::new(2011, 7, 1)
    let smile = black_vol.smile_section(maturity)
    let time = day_counter.year_fraction(reference_date, maturity)
    let discount = domestic.discount(maturity)
    let expected_forward = spot.get().value() *
      foreign.discount(maturity) /
      discount
    let tolerance = 1.0e-12
    @testkit.assert_golden(
      black_vol.atm_level(time),
      expected_forward,
      atol=tolerance,
      rtol=0.0,
    )
    @testkit.assert_golden(
      smile.atm_level(),
      expected_forward,
      atol=tolerance,
      rtol=0.0,
    )
    let volatility = smile.volatility(expected_forward)
    let call_price = smile.option_price(expected_forward, discount~)
    let expected_call = @formulas.black_formula(
      @valuation.Call,
      expected_forward,
      expected_forward,
      volatility * time.sqrt(),
      discount~,
    )
    @testkit.assert_golden(call_price, expected_call, atol=tolerance, rtol=0.0)
  })
}

///|
test "blackvolsurfacedelta.cpp::testTimeExtrapolation" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let dates = delta_surface_reference_dates(reference_date)
    let vols = delta_surface_vols()
    let methods = [
      @equityfx.FlatVolatility,
      @equityfx.LinearVariance,
      @equityfx.UseInterpolator,
    ]
    let expected = [
      [0.095, 0.11684859871, 0.11438709864, 0.095, 0.11684859871, 0.11438709864],
      [
        0.095, 0.11684859871, 0.11438709864, 0.09327379053, 0.11174756764, 0.11128755593,
      ],
      [
        0.095, 0.11684859871, 0.11438709864, 0.09327379053, 0.11174756764, 0.11128755593,
      ],
    ]
    for i in 0..<methods.length() {
      let surface = delta_surface_fixture(
        reference_date,
        dates,
        vols,
        true,
        1.18,
        0.02,
        0.035,
        atm_type=@quotes.AtmSpot,
        time_extrapolation_type=methods[i],
      )
      if methods[i] == @equityfx.UseInterpolator {
        @curvebase.TermStructure::enable_extrapolation(surface)
      }
      let black_vol : &BlackVolTermStructure = surface
      let strikes = [1.18, 1.08, 1.28]
      let maturities = [
        dates[3],
        reference_date.add_period(@time.Period::new(3, @time.Years)),
      ]
      for time_index in 0..<maturities.length() {
        for strike_index in 0..<strikes.length() {
          @testkit.assert_close_percent(
            black_vol.black_vol(maturities[time_index], strikes[strike_index]),
            expected[i][time_index * 3 + strike_index],
            1.0e-8,
          )
        }
      }
    }
  })
}

///|
test "blackvolsurfacedelta.cpp market data invalidates downstream term-structure caches" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let spot_quote = @quotes.SimpleQuote::new(Some(1.18))
    let spot_handle = @quotes.quote_handle(spot_quote)
    let domestic_quote = @quotes.SimpleQuote::new(Some(0.02))
    let domestic_quote_handle = @quotes.quote_handle(domestic_quote)
    let domestic_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      reference_date,
      domestic_quote_handle,
      day_counter~,
    )
    let domestic_curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    domestic_curve_handle.link_to(Some(domestic_curve))
    let foreign_quote = @quotes.SimpleQuote::new(Some(0.035))
    let foreign_quote_handle = @quotes.quote_handle(foreign_quote)
    let foreign_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      reference_date,
      foreign_quote_handle,
      day_counter~,
    )
    let foreign_curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    foreign_curve_handle.link_to(Some(foreign_curve))
    let surface = @equityfx.BlackVolatilitySurfaceDelta::new(
      reference_date,
      [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)],
      [-0.25],
      [0.25],
      false,
      @linear_algebra.Matrix::new(2, 2, fill=0.10),
      day_counter,
      calendar,
      spot_handle,
      domestic_curve_handle,
      foreign_curve_handle,
    )
    let surface_node = @observe.Observable::node(surface)
    let downstream = @observe.Node::new()
    downstream.register_with_observables(surface_node)
    let mut revision = downstream.verify()

    spot_quote.set_value(1.20)
    let after_spot = downstream.verify()
    assert_true(after_spot > revision)
    revision = after_spot

    domestic_quote.set_value(0.025)
    let after_domestic = downstream.verify()
    assert_true(after_domestic > revision)
    revision = after_domestic

    foreign_quote.set_value(0.04)
    let after_foreign = downstream.verify()
    assert_true(after_foreign > revision)
    revision = after_foreign

    let replacement_spot = @quotes.SimpleQuote::new(Some(1.22))
    spot_handle.link_to(Some(replacement_spot))
    let after_spot_relink = downstream.verify()
    assert_true(after_spot_relink > revision)
    revision = after_spot_relink

    let replacement_domestic_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.03, day_counter,
    )
    domestic_curve_handle.link_to(Some(replacement_domestic_curve))
    let after_domestic_relink = downstream.verify()
    assert_true(after_domestic_relink > revision)
    revision = after_domestic_relink

    let replacement_foreign_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.045, day_counter,
    )
    foreign_curve_handle.link_to(Some(replacement_foreign_curve))
    assert_true(downstream.verify() > revision)
  })
}

///|
test "blackvolsurfacedelta.cpp zero-strike adapter honors ATM quotes and flat time extrapolation" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let dates = delta_surface_reference_dates(reference_date)
    let surface = delta_surface_fixture(
      reference_date,
      dates,
      delta_surface_vols(),
      true,
      1.18,
      0.02,
      0.035,
      atm_type=@quotes.AtmSpot,
      flat_strike_extrapolation=true,
    )
    let black_vol : &BlackVolTermStructure = surface
    let time = @daycounters.ActualActual::new(
        @daycounters.ActualActualConvention::ISDA,
      )
      .to_day_counter()
      .year_fraction(reference_date, dates[1])
    let section = black_vol.smile_section_time(time)
    @testkit.assert_close_percent(section.volatility(0.0), 0.11, 1.0e-12)
    @testkit.assert_close_fraction(
      surface.blackVolSmile(time).atm_level(),
      0.11,
      1.0e-12,
    )
    let date_smile = surface.black_vol_smile_date(dates[1])
    @testkit.assert_close_fraction(date_smile.atm_level(), 0.11, 1.0e-12)
    @testkit.assert_close_fraction(
      date_smile.volatility(0.0),
      surface.blackVolSmile(time).volatility(0.0),
      1.0e-12,
    )
    @testkit.assert_close_percent(
      black_vol.black_vol_time(time, 0.0),
      0.11,
      1.0e-12,
    )
    let final_time = @daycounters.ActualActual::new(
        @daycounters.ActualActualConvention::ISDA,
      )
      .to_day_counter()
      .year_fraction(reference_date, dates[dates.length() - 1])
    for strike in [1.08, 1.18, 1.28] {
      @testkit.assert_close_fraction(
        black_vol.black_vol_time(final_time + 1.0, strike),
        black_vol.black_vol_time(final_time, strike),
        1.0e-12,
      )
      @testkit.assert_close_fraction(
        black_vol
        .smile_section_time(final_time + 1.0, extrapolate=true)
        .volatility(strike),
        black_vol
        .smile_section_time(final_time, extrapolate=true)
        .volatility(strike),
        1.0e-12,
      )
    }

    let no_atm_surface = delta_surface_fixture(
      reference_date,
      dates,
      @linear_algebra.Matrix::new(4, 2, fill=0.10),
      false,
      1.18,
      0.02,
      0.035,
    )
    let no_atm_black_vol : &BlackVolTermStructure = no_atm_surface
    let forward = no_atm_surface.atm_level(time)
    @testkit.assert_close_fraction(
      no_atm_black_vol.smile_section_time(time).volatility(0.0),
      no_atm_black_vol.smile_section_time(time).volatility(forward),
      1.0e-12,
    )
  })
}

///|
test "blackvolsurfacedelta.cpp single-strike smile keeps an empty ATM level" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let domestic : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.0, day_counter,
    )
    let foreign : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.0, day_counter,
    )
    let domestic_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let foreign_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    domestic_handle.link_to(Some(domestic))
    foreign_handle.link_to(Some(foreign))
    let surface = @equityfx.BlackVolatilitySurfaceDelta::new(
      reference_date,
      [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)],
      [-0.25],
      [],
      false,
      @linear_algebra.Matrix::new(2, 1, fill=0.10),
      day_counter,
      calendar,
      @quotes.make_quote_handle(1.0),
      domestic_handle,
      foreign_handle,
    )
    let smile = surface.blackVolSmile(0.5)
    assert_true(@base.is_null(smile.atm_level()))
    let result = Ok(smile.option_price(1.0)) catch { error => Err(error) }
    assert_true(result is Err(_))
  })
}

///|
test "blackvolsurfacedelta.cpp switch-time tolerance selects long-term conventions" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let domestic : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.01, day_counter,
    )
    let foreign : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.03, day_counter,
    )
    let domestic_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let foreign_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    domestic_handle.link_to(Some(domestic))
    foreign_handle.link_to(Some(foreign))
    let surface = @equityfx.BlackVolatilitySurfaceDelta::new(
      reference_date,
      [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)],
      [],
      [],
      true,
      @linear_algebra.Matrix::new(2, 1, fill=0.10),
      day_counter,
      calendar,
      @quotes.make_quote_handle(1.18),
      domestic_handle,
      foreign_handle,
      atm_type=@quotes.AtmSpot,
      switch_tenor=@time.Period::new(1, @time.Years),
      long_term_atm_type=@quotes.AtmFwd,
    )
    let long_term_reference = @equityfx.BlackVolatilitySurfaceDelta::new(
      reference_date,
      [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)],
      [-0.25],
      [0.25],
      true,
      @linear_algebra.Matrix::from_rows([[0.15, 0.10, 0.20], [0.15, 0.10, 0.20]]),
      day_counter,
      calendar,
      @quotes.make_quote_handle(1.18),
      domestic_handle,
      foreign_handle,
      atm_type=@quotes.AtmFwd,
      long_term_atm_type=@quotes.AtmFwd,
    )
    let mut time = 0.0
    for _ in 0..<10 {
      time += 0.1
    }
    let forward = surface.atm_level(time)
    @testkit.assert_close_fraction(
      surface.blackVolSmile(time).volatility(forward),
      long_term_reference.blackVolSmile(time).volatility(forward),
      1.0e-12,
    )
  })
}

///|
test "blackvolsurfacedelta.cpp discount queries preserve curve extrapolation settings" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2010, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let short_curve : &@yield.YieldTermStructure = @yield.InterpolatedDiscountCurve::new(
      [reference_date, @time.Date::new(2011, 1, 1)],
      [1.0, 0.98],
      day_counter,
    )
    let long_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.03, day_counter,
    )
    let short_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let long_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    short_handle.link_to(Some(short_curve))
    long_handle.link_to(Some(long_curve))
    let surface = @equityfx.BlackVolatilitySurfaceDelta::new(
      reference_date,
      [@time.Date::new(2011, 1, 1), @time.Date::new(2012, 1, 1)],
      [-0.25],
      [0.25],
      true,
      @linear_algebra.Matrix::new(2, 3, fill=0.10),
      day_counter,
      calendar,
      @quotes.make_quote_handle(1.0),
      short_handle,
      long_handle,
    )
    let smile_result = Ok(surface.blackVolSmile(1.5)) catch {
      error => Err(error)
    }
    let atm_result = Ok(surface.atm_level(1.5)) catch { error => Err(error) }
    let date_smile_result = Ok(
      surface.black_vol_smile_date(@time.Date::new(2011, 7, 1)),
    ) catch {
      error => Err(error)
    }
    assert_true(smile_result is Err(_))
    assert_true(atm_result is Err(_))
    assert_true(date_smile_result is Err(_))
  })
}
