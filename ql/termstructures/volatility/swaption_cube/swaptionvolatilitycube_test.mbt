// Ported from QuantLib v1.44 test-suite/swaptionvolatilitycube.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2026 Aaditya Panikath
// Market data from the test suite's swaptionvolstructuresutilities.hpp.
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2006 Giorgio Facchinetti

///|
priv struct SwaptionCubeTestVars {
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  atm_options : Array[@time.Period]
  atm_swaps : Array[@time.Period]
  atm_values : Array[Array[Double]]
  atm_quotes : Array[Array[@observe.Handle[&@quotes.Quote]]]
  atm_handle : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  cube_options : Array[@time.Period]
  cube_swaps : Array[@time.Period]
  cube_strikes : Array[Double]
  cube_values : Array[Array[Double]]
  cube_quotes : Array[Array[@observe.Handle[&@quotes.Quote]]]
  swap_index : &@coupons_swaps.SwapIndex
  short_swap_index : &@coupons_swaps.SwapIndex
}

///|
fn SwaptionCubeTestVars::new() -> SwaptionCubeTestVars raise @base.QlError {
  let today = @time.Date::new(2026, 1, 2)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let atm_options = [
    @time.Period::new(1, @time.Months),
    @time.Period::new(6, @time.Months),
    @time.Period::new(1, @time.Years),
    @time.Period::new(5, @time.Years),
    @time.Period::new(10, @time.Years),
    @time.Period::new(30, @time.Years),
  ]
  let atm_swaps = [1, 5, 10, 30].map(n => @time.Period::new(n, @time.Years))
  let atm_values = [
    [0.1300, 0.1560, 0.1390, 0.1220],
    [0.1440, 0.1580, 0.1460, 0.1260],
    [0.1600, 0.1590, 0.1470, 0.1290],
    [0.1640, 0.1470, 0.1370, 0.1220],
    [0.1400, 0.1300, 0.1250, 0.1100],
    [0.1130, 0.1090, 0.1070, 0.0930],
  ]
  let atm_quotes = atm_values.map(row => {
    row.map(value => @quotes.make_quote_handle(value))
  })
  let atm_matrix = @swaption.SwaptionVolatilityMatrix::with_settlement_days_quote(
    calendar,
    @time.ModifiedFollowing,
    atm_options,
    atm_swaps,
    atm_quotes,
    day_counter,
  )
  let atm_handle : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  atm_handle.link_to(Some(atm_matrix))
  let cube_options = [1, 10, 30].map(n => @time.Period::new(n, @time.Years))
  let cube_swaps = [2, 10, 30].map(n => @time.Period::new(n, @time.Years))
  let cube_strikes = [-0.020, -0.005, 0.0, 0.005, 0.020]
  let cube_values = [
    [0.0599, 0.0049, 0.0, -0.0001, 0.0127],
    [0.0729, 0.0086, 0.0, -0.0024, 0.0098],
    [0.0738, 0.0102, 0.0, -0.0039, 0.0065],
    [0.0465, 0.0063, 0.0, -0.0032, -0.0010],
    [0.0558, 0.0084, 0.0, -0.0050, -0.0057],
    [0.0576, 0.0083, 0.0, -0.0043, -0.0014],
    [0.0437, 0.0059, 0.0, -0.0030, -0.0006],
    [0.0533, 0.0078, 0.0, -0.0045, -0.0046],
    [0.0545, 0.0079, 0.0, -0.0042, -0.0020],
  ]
  let cube_quotes = cube_values.map(row => {
    row.map(value => @quotes.make_quote_handle(value))
  })
  let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
      @observe.Observable::node(y)
    },
  )
  forwarding.link_to(
    Some(
      @yield.FlatForward::with_settlement_days_rate(
        0,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        0.05,
        day_counter,
      ),
    ),
  )
  let swap_index : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
    @time.Period::new(2, @time.Years),
    forwarding~,
  )
  let short_swap_index : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
    @time.Period::new(1, @time.Years),
    forwarding~,
  )
  {
    calendar,
    day_counter,
    atm_options,
    atm_swaps,
    atm_values,
    atm_quotes,
    atm_handle,
    cube_options,
    cube_swaps,
    cube_strikes,
    cube_values,
    cube_quotes,
    swap_index,
    short_swap_index,
  }
}

///|
fn SwaptionCubeTestVars::interpolated_cube(
  self : SwaptionCubeTestVars,
) -> @swaption_cube.InterpolatedSwaptionVolatilityCube raise @base.QlError {
  @swaption_cube.InterpolatedSwaptionVolatilityCube::new(
    self.atm_handle,
    self.cube_options,
    self.cube_swaps,
    self.cube_strikes,
    self.cube_quotes,
    self.swap_index,
    self.short_swap_index,
    false,
  )
}

///|
fn SwaptionCubeTestVars::sabr_cube(
  self : SwaptionCubeTestVars,
  atm? : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  spreads? : Array[Array[@observe.Handle[&@quotes.Quote]]],
  indexes? : (&@coupons_swaps.SwapIndex, &@coupons_swaps.SwapIndex),
  alpha~ : Double = 0.2,
  fixed~ : Array[Bool] = [false, false, false, false],
  atm_calibrated~ : Bool = true,
  single_pass~ : Bool = false,
  max_error_tolerance~ : Double = @base.null(),
  error_accept~ : Double = @base.null(),
) -> @swaption_cube.XabrSwaptionVolatilityCube raise @base.QlError {
  let guesses = Array::makei(self.cube_quotes.length(), _ => {
    [alpha, 0.5, 0.4, 0.0].map(@quotes.make_quote_handle)
  })
  let (swap_index, short_swap_index) = indexes.unwrap_or(
    (self.swap_index, self.short_swap_index),
  )
  @swaption_cube.XabrSwaptionVolatilityCube::new(
    atm.unwrap_or(self.atm_handle),
    self.cube_options,
    self.cube_swaps,
    self.cube_strikes,
    spreads.unwrap_or(self.cube_quotes),
    swap_index,
    short_swap_index,
    false,
    guesses,
    fixed,
    atm_calibrated,
    max_error_tolerance~,
    error_accept~,
    single_pass_calibration=single_pass,
  )
}

///|
fn SwaptionCubeTestVars::zabr_cube(
  self : SwaptionCubeTestVars,
  atm? : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  fixed_gamma~ : Bool = true,
  gamma~ : Double = 1.0,
) -> @swaption_cube.ZabrSwaptionVolatilityCube raise @base.QlError {
  @swaption_cube.ZabrSwaptionVolatilityCube::new(
    atm.unwrap_or(self.atm_handle),
    self.cube_options,
    self.cube_swaps,
    self.cube_strikes,
    self.cube_quotes,
    self.swap_index,
    self.short_swap_index,
    false,
    self.zabr_guesses(gamma),
    [false, true, false, false, fixed_gamma],
    true,
  )
}

///|
fn SwaptionCubeTestVars::zabr_guesses(
  self : SwaptionCubeTestVars,
  gamma : Double,
) -> Array[Array[@observe.Handle[&@quotes.Quote]]] {
  Array::makei(self.cube_quotes.length(), _ => {
    [0.2, 0.5, 0.4, 0.0, gamma].map(@quotes.make_quote_handle)
  })
}

///|
fn cube_vol_handle(
  vol : &@swaption.SwaptionVolatilityStructure,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let handle = @observe.Handle::new(v => @observe.Observable::node(v))
  handle.link_to(Some(vol))
  handle
}

///|
fn SwaptionCubeTestVars::atm_surface(
  self : SwaptionCubeTestVars,
  volatility_type : @volatility.VolatilityType,
  scale~ : Double = 1.0,
  shifts~ : Array[Array[Double]] = [],
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let quotes = if scale == 1.0 {
    self.atm_quotes
  } else {
    self.atm_values.map(row => {
      row.map(v => @quotes.make_quote_handle(scale * v))
    })
  }
  cube_vol_handle(
    @swaption.SwaptionVolatilityMatrix::with_settlement_days_quote(
      self.calendar,
      @time.ModifiedFollowing,
      self.atm_options,
      self.atm_swaps,
      quotes,
      self.day_counter,
      volatility_type~,
      shifts~,
    ),
  )
}

///|
fn SwaptionCubeTestVars::assert_atm_recovery(
  self : SwaptionCubeTestVars,
  cube : &@swaption_cube.SwaptionVolatilityCube,
  tolerance : Double,
) -> Unit raise {
  for option in self.atm_options {
    for swap in self.atm_swaps {
      let strike = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
        cube, option, swap,
      )
      let expected = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        self.atm_handle.get(),
        option,
        swap,
        strike,
        extrapolate=true,
      )
      let actual = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        cube,
        option,
        swap,
        strike,
        extrapolate=true,
      )
      @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
    }
  }
}

///|
fn SwaptionCubeTestVars::assert_spread_recovery(
  self : SwaptionCubeTestVars,
  cube : &@swaption_cube.SwaptionVolatilityCube,
  tolerance : Double,
) -> Unit raise {
  for i, option in self.cube_options {
    for j, swap in self.cube_swaps {
      let atm_strike = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
        cube, option, swap,
      )
      let atm_vol = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        @swaption_cube.SwaptionVolatilityCube::atm_vol(cube).get(),
        option,
        swap,
        atm_strike,
        extrapolate=true,
      )
      for k, spread in self.cube_strikes {
        let vol = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
          cube,
          option,
          swap,
          atm_strike + spread,
          extrapolate=true,
        )
        @testkit.assert_golden(
          vol - atm_vol,
          self.cube_values[i * self.cube_swaps.length() + j][k],
          atol=tolerance,
          rtol=0.0,
        )
      }
    }
  }
}

///|
test "swaptionvolatilitycube.cpp::testAtmVols" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.interpolated_cube()
    vars.assert_atm_recovery(cube, 1.0e-16)
  })
}

///|
test "swaptionvolatilitycube.cpp::testSmile" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.interpolated_cube()
    vars.assert_spread_recovery(cube, 1.0e-16)
  })
}

///|
test "swaptionvolatilitycube.cpp::testSabrVols" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.sabr_cube()
    vars.assert_atm_recovery(cube, 3.0e-4)
    vars.assert_spread_recovery(cube, 12.0e-4)
  })
}

///|
test "swaptionvolatilitycube.cpp::testSabrNormalVolatility" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.sabr_cube(atm=vars.atm_surface(Normal))
    vars.assert_atm_recovery(cube, 7.0e-4)
  })
}

///|
test "swaptionvolatilitycube.cpp::testSpreadedCube" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.sabr_cube()
    let spread = @quotes.SimpleQuote::new(Some(0.0001))
    let spreaded = @swaption.SpreadedSwaptionVolatility::new(
      cube_vol_handle(cube),
      @quotes.quote_handle(spread),
    )
    for option in vars.cube_options {
      for swap in vars.cube_swaps {
        let original_smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
          cube, option, swap,
        )
        let spreaded_smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
          spreaded, option, swap,
        )
        for k in 1..<100 {
          let strike = k.to_double() * 0.01
          let original = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
            cube, option, swap, strike,
          )
          let bumped = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
            spreaded, option, swap, strike,
          )
          let amount = @quotes.Quote::value(spread)
          @testkit.assert_golden(
            bumped - original,
            amount,
            atol=1.0e-16,
            rtol=0.0,
          )
          let original = @volatility.SmileSection::volatility(
            original_smile, strike,
          )
          let bumped = @volatility.SmileSection::volatility(
            spreaded_smile, strike,
          )
          @testkit.assert_golden(
            bumped - original,
            amount,
            atol=1.0e-16,
            rtol=0.0,
          )
        }
      }
    }
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(spreaded))
    let before = flag.verify()
    @curvebase.TermStructure::update(cube)
    let updated = flag.verify()
    assert_true(updated > before)
    spread.set_value(0.001)
    assert_true(flag.verify() > updated)
  })
}

///|
fn SwaptionCubeTestVars::check_reference_date_change(
  self : SwaptionCubeTestVars,
  make_cube : () -> &@swaption.SwaptionVolatilityStructure raise @base.QlError,
) -> Unit raise {
  let before = make_cube()
  guard @observe.Settings::current().evaluation_date() is Some(reference_date) else {
    fail("missing evaluation date")
  }
  let next_date = self.calendar.advance(
    reference_date,
    1,
    Days,
    convention=ModifiedFollowing,
  )
  @observe.Settings::set(evaluation_date=Some(next_date))
  let after = make_cube()
  for option in self.cube_options {
    for swap in self.cube_swaps {
      for spread in self.cube_strikes {
        let strike = 0.03 + spread
        let v0 = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
          before,
          option,
          swap,
          strike,
          extrapolate=false,
        )
        let v1 = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
          after,
          option,
          swap,
          strike,
          extrapolate=false,
        )
        @testkit.assert_golden(v0, v1, atol=1.0e-14, rtol=0.0)
      }
    }
  }
  @observe.Settings::set(evaluation_date=Some(reference_date))
}

///|
test "swaptionvolatilitycube.cpp::testObservability" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    vars.check_reference_date_change(() => vars.sabr_cube())
    vars.check_reference_date_change(() => vars.interpolated_cube())
  })
}

///|
fn cube_years(years : Int32) -> @time.Period {
  @time.Period::new(years, Years)
}

///|
fn cube_option_time(
  atm : &@swaption.SwaptionVolatilityStructure,
  tenor : @time.Period,
) -> Double raise @base.QlError {
  @curvebase.TermStructure::time_from_reference(
    atm,
    @volatility.VolatilityTermStructure::option_date_from_tenor(atm, tenor),
  )
}

///|
fn cube_grid_row(
  matrix : @linear_algebra.Matrix,
  option_time : Double,
  swap_length : Double,
) -> Int32 raise @base.QlError {
  for row in 0..<matrix.rows() {
    if @math.close_enough(matrix[(row, 0)], swap_length) &&
      @math.close_enough(matrix[(row, 1)], option_time) {
      return row
    }
  }
  @base.ql_fail("parameter row not found")
}

///|
fn cube_row_parameters(
  matrix : @linear_algebra.Matrix,
  row : Int32,
) -> Array[Double] {
  Array::makei(4, i => matrix[(row, i + 2)])
}

///|
fn normal_corner_spread(
  parameters : @linear_algebra.Matrix,
  atm : &@swaption.SwaptionVolatilityStructure,
  option_time : Double,
  swap_length : Double,
  target_forward : Double,
  target_strike : Double,
  target_spread : Double,
  ratio_moneyness : Bool,
) -> Double raise @base.QlError {
  let row = cube_grid_row(parameters, option_time, swap_length)
  let forward = parameters[(row, 6)]
  let smile = @parametric.SabrSmileSection::with_exercise_time(
    option_time,
    forward,
    cube_row_parameters(parameters, row),
    volatility_type=Normal,
  )
  let strike = if ratio_moneyness {
    forward * target_strike / target_forward
  } else {
    forward + target_spread
  }
  let source_atm = @swaption.SwaptionVolatilityStructure::volatility_time_length(
    atm,
    option_time,
    swap_length,
    forward,
    extrapolate=true,
  )
  @volatility.SmileSection::volatility(smile, strike) - source_atm
}

///|
test "swaptionvolatilitycube.cpp::testSabrNormalTwoPassUsesStrikeSpreadMoneyness" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    guard @observe.Settings::current().evaluation_date() is Some(today) else {
      fail("missing evaluation date")
    }
    let dates = [today]
    for year in [1, 5, 15, 70] {
      dates.push(vars.calendar.advance(today, year, Years))
    }
    let curve = @yield.ZeroCurve::new(
      dates,
      [0.01, 0.015, 0.025, 0.035, 0.045],
      vars.day_counter,
      calendar=vars.calendar,
    )
    let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
        @observe.Observable::node(y)
      },
    )
    forwarding.link_to(Some(curve))
    let swap_index : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
      cube_years(2),
      forwarding~,
    )
    let short_index : &@coupons_swaps.SwapIndex = @swap_indexes.EuriborSwapIsdaFixA::new(
      cube_years(1),
      forwarding~,
    )
    let spreads = vars.cube_values.map(row => {
      row.map(v => @quotes.make_quote_handle(0.03 * v))
    })
    let normal = vars.atm_surface(Normal, scale=0.05)
    let atm = normal.get()
    let cube = vars.sabr_cube(
      atm=normal,
      spreads~,
      indexes=(swap_index, short_index),
      alpha=0.05,
      fixed=[false, true, false, false],
    )
    let target = cube_years(5)
    let target_time = cube_option_time(atm, target)
    let target_length = @swaption.SwaptionVolatilityStructure::swap_length_tenor(
      atm, target,
    )
    let target_forward = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
      cube, target, target,
    )
    let target_spread = 0.02
    let target_strike = target_forward + target_spread
    let params = cube.sparse_sabr_parameters()
    let option_nodes = [
      cube_option_time(atm, cube_years(1)),
      cube_option_time(atm, cube_years(10)),
    ]
    let swap_nodes = [
      @swaption.SwaptionVolatilityStructure::swap_length_tenor(
        atm,
        cube_years(2),
      ),
      @swaption.SwaptionVolatilityStructure::swap_length_tenor(
        atm,
        cube_years(10),
      ),
    ]
    let option_weight = (target_time - option_nodes[0]) /
      (option_nodes[1] - option_nodes[0])
    let swap_weight = (target_length - swap_nodes[0]) /
      (swap_nodes[1] - swap_nodes[0])
    let dense_vols = cube.vol_cube_atm_calibrated()
    let actual = dense_vols[(
        cube_grid_row(dense_vols, target_time, target_length),
        6,
      )]
    let target_atm = @swaption.SwaptionVolatilityStructure::volatility_time_length(
      atm,
      target_time,
      target_length,
      target_forward,
      extrapolate=true,
    )
    for ratio in [false, true] {
      let corners = @linear_algebra.Matrix::new(2, 2)
      for i, time in option_nodes {
        for j, length in swap_nodes {
          corners[(i, j)] = normal_corner_spread(
            params, atm, time, length, target_forward, target_strike, target_spread,
            ratio,
          )
        }
      }
      let expected = target_atm +
        (
          (1.0 - option_weight) *
          (
            (1.0 - swap_weight) * corners[(0, 0)] +
            swap_weight * corners[(0, 1)]
          ) +
          option_weight *
          (
            (1.0 - swap_weight) * corners[(1, 0)] +
            swap_weight * corners[(1, 1)]
          )
        )
      if ratio {
        assert_true((actual - expected).abs() > 1.0e-8)
      } else {
        @testkit.assert_golden(actual, expected, atol=1.0e-12, rtol=0.0)
      }
    }
  })
}

///|
fn check_asymmetric_atm_recovery(
  vars : SwaptionCubeTestVars,
  surface : @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  smile_spreads : Array[Double],
) -> Unit raise {
  let spreads = Array::makei(vars.cube_quotes.length(), _ => {
    smile_spreads.map(@quotes.make_quote_handle)
  })
  let atm = surface.get()
  let volatility_type = @swaption.SwaptionVolatilityStructure::volatility_type(
    atm,
  )
  let fixed = [false, true, false, false]
  let anchored = vars.sabr_cube(
    atm=surface,
    spreads~,
    alpha=0.05,
    fixed~,
    single_pass=true,
  )
  let parameters = anchored.dense_sabr_parameters()
  for option in vars.cube_options {
    let time = cube_option_time(atm, option)
    for swap in vars.cube_swaps {
      let length = @swaption.SwaptionVolatilityStructure::swap_length_tenor(
        atm, swap,
      )
      let strike = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
        anchored, option, swap,
      )
      let expected = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        atm,
        option,
        swap,
        strike,
        extrapolate=true,
      )
      let actual = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        anchored,
        option,
        swap,
        strike,
        extrapolate=true,
      )
      @testkit.assert_golden(actual, expected, atol=1.0e-10, rtol=0.0)
      let row = cube_grid_row(parameters, time, length)
      @testkit.assert_golden(parameters[(row, 3)], 0.5, atol=1.0e-12, rtol=0.0)
      let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
        anchored, option, swap,
      )
      check_sabr_smile_dispatch(
        smile,
        cube_row_parameters(parameters, row),
        vars.cube_strikes,
      )
    }
  }
  let market = anchored.vol_cube_atm_calibrated()
  let mut has_ratio_adjustment = false
  for row in 0..<parameters.rows() {
    let time = parameters[(row, 1)]
    let length = parameters[(row, 0)]
    let forward = parameters[(row, 6)]
    let shift = @swaption.SwaptionVolatilityStructure::shift_time_length(
      atm, time, length,
    )
    let smile = @parametric.SabrSmileSection::with_exercise_time(
      time,
      forward,
      cube_row_parameters(parameters, row),
      shift~,
      volatility_type~,
    )
    let mut squared_error = 0.0
    let mut max_error = 0.0
    for i, strike_spread in vars.cube_strikes {
      let error = @volatility.SmileSection::volatility(
          smile,
          forward + strike_spread,
        ) -
        market[(row, i + 2)]
      squared_error += error * error
      max_error = max_error.max(error.abs())
    }
    let rms = (squared_error / (vars.cube_strikes.length() - 1).to_double()).sqrt()
    @testkit.assert_golden(parameters[(row, 7)], rms, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(
      parameters[(row, 8)],
      max_error,
      atol=1.0e-12,
      rtol=0.0,
    )
    let atm_vol = @swaption.SwaptionVolatilityStructure::volatility_time_length(
      atm,
      time,
      length,
      forward,
      extrapolate=true,
    )
    for i, spread in smile_spreads {
      let adjustment = market[(row, i + 2)] - atm_vol - spread
      if volatility_type == Normal {
        @testkit.assert_golden(adjustment, 0.0, atol=1.0e-12, rtol=0.0)
      } else {
        has_ratio_adjustment = has_ratio_adjustment ||
          adjustment.abs() > 1.0e-10
      }
    }
  }
  if volatility_type == ShiftedLognormal {
    assert_true(has_ratio_adjustment)
  }
  let two_pass = vars.sabr_cube(atm=surface, spreads~, alpha=0.05, fixed~)
  let unanchored = vars.sabr_cube(
    atm=surface,
    spreads~,
    alpha=0.05,
    fixed~,
    single_pass=true,
    atm_calibrated=false,
  )
  for cube in [two_pass, unanchored] {
    let mut has_unanchored_node = false
    for option in vars.cube_options {
      for swap in vars.cube_swaps {
        let strike = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
          cube, option, swap,
        )
        let expected = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
          atm,
          option,
          swap,
          strike,
          extrapolate=true,
        )
        let actual = @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
          cube,
          option,
          swap,
          strike,
          extrapolate=true,
        )
        has_unanchored_node = has_unanchored_node ||
          (actual - expected).abs() > 1.0e-8
      }
    }
    assert_true(has_unanchored_node)
  }
  if volatility_type == ShiftedLognormal {
    let calibration_parameters = unanchored.dense_sabr_parameters()
    let mut largest_calibration_error = 0.0
    let mut largest_anchored_error = 0.0
    for row in 0..<parameters.rows() {
      largest_calibration_error = largest_calibration_error.max(
        calibration_parameters[(row, 7)],
      )
      largest_anchored_error = largest_anchored_error.max(parameters[(row, 7)])
    }
    assert_true(largest_anchored_error > largest_calibration_error)
    let tolerance = 0.5 * (largest_calibration_error + largest_anchored_error)
    let tolerance_cube = vars.sabr_cube(
      atm=surface,
      spreads~,
      alpha=0.05,
      fixed~,
      single_pass=true,
      max_error_tolerance=tolerance,
      error_accept=0.0020,
    )
    ignore(tolerance_cube.dense_sabr_parameters())
  }
}

///|
test "swaptionvolatilitycube.cpp::testSabrAtmCalibrationWithAsymmetricSmile" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let shifts = Array::makei(vars.atm_options.length(), i => {
      Array::makei(vars.atm_swaps.length(), j => 0.001 * (i + 2 * j).to_double())
    })
    check_asymmetric_atm_recovery(
      vars,
      vars.atm_surface(ShiftedLognormal, shifts~),
      [0.045, 0.015, 0.0, 0.010, 0.030],
    )
    check_asymmetric_atm_recovery(vars, vars.atm_surface(Normal, scale=0.05), [
      0.00135, 0.00045, 0.0, 0.00030, 0.00090,
    ])
  })
}

///|
fn cube_parameters_at(
  grid : @linear_algebra.Matrix,
  option_time : Double,
  swap_length : Double,
  count : Int32,
) -> Array[Double] raise @base.QlError {
  // The C++ tests downcast the returned smiles. Check the fitted grid
  // parameters and verify that the public smiles evaluate with those parameters.
  let mut left = -1
  let mut right = -1
  for row in 0..<grid.rows() {
    if @math.close_enough(grid[(row, 1)], option_time) {
      let length = grid[(row, 0)]
      if @math.close_enough(length, swap_length) {
        return Array::makei(count, i => grid[(row, i + 2)])
      }
      if length < swap_length {
        left = row
      } else if right == -1 {
        right = row
      }
    }
  }
  @base.ql_require(left >= 0 && right >= 0, "parameter tenor is not bracketed")
  let weight = (swap_length - grid[(left, 0)]) /
    (grid[(right, 0)] - grid[(left, 0)])
  Array::makei(count, i => {
    (1.0 - weight) * grid[(left, i + 2)] + weight * grid[(right, i + 2)]
  })
}

///|
fn check_sabr_smile_dispatch(
  actual : &@volatility.SmileSection,
  parameters : Array[Double],
  spreads : Array[Double],
) -> Unit raise {
  let forward = @volatility.SmileSection::atm_level(actual)
  let expected = @parametric.SabrSmileSection::with_exercise_time(
    @volatility.SmileSection::exercise_time(actual),
    forward,
    parameters,
    shift=@volatility.SmileSection::shift(actual),
    volatility_type=@volatility.SmileSection::volatility_type(actual),
  )
  check_cube_smile_dispatch(actual, expected, spreads)
}

///|
fn check_cube_smile_dispatch(
  actual : &@volatility.SmileSection,
  expected : &@volatility.SmileSection,
  spreads : Array[Double],
) -> Unit raise {
  let forward = @volatility.SmileSection::atm_level(actual)
  for spread in spreads {
    let strike = forward + spread
    @testkit.assert_golden(
      @volatility.SmileSection::volatility(actual, strike),
      @volatility.SmileSection::volatility(expected, strike),
      atol=1.0e-12,
      rtol=0.0,
    )
  }
}

///|
test "swaptionvolatilitycube.cpp::testSabrParameters" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.sabr_cube()
    let expiry = cube_years(10)
    let grid = cube.dense_sabr_parameters()
    let parameters = []
    let forwards = []
    for tenor in [2, 4, 3] {
      let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
        cube,
        expiry,
        cube_years(tenor),
      )
      let time = @volatility.SmileSection::exercise_time(smile)
      let params = cube_parameters_at(grid, time, tenor.to_double(), 4)
      check_sabr_smile_dispatch(smile, params, vars.cube_strikes)
      parameters.push(params)
      forwards.push(@volatility.SmileSection::atm_level(smile))
    }
    for i in [0, 1, 3, 2] {
      @testkit.assert_golden(
        parameters[2][i],
        0.5 * (parameters[0][i] + parameters[1][i]),
        atol=1.0e-4,
        rtol=0.0,
      )
    }
    @testkit.assert_golden(
      forwards[2],
      0.5 * (forwards[0] + forwards[1]),
      atol=1.0e-4,
      rtol=0.0,
    )
  })
}
