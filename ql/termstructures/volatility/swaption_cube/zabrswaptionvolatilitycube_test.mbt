// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/zabrswaptionvolatilitycube.hpp.
// Ported from QuantLib v1.44 test-suite/swaptionvolatilitycube.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006, 2008 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2014 Peter Caspers
// Copyright (C) 2026 Aaditya Panikath

///|
fn zabr_cube_fit_settings() -> @swaption_cube.XabrFitSettings {
  {
    vega_weighted: false,
    end_criteria: None,
    optimization_method: None,
    error_accept: 1.0e-12,
    use_max_error: false,
    max_guesses: 1,
    shift: 0.0,
    volatility_type: ShiftedLognormal,
  }
}

///|
test "ZABR factory recovers fixed five-parameter interpolation" {
  let model : &@swaption_cube.XabrModelTraits = @swaption_cube.SwaptionVolCubeZabrModel::new()
  let forward = 0.035
  let expiry = 2.0
  let parameters = [0.045, 0.6, 0.45, -0.25, 0.75]
  let smile = @zabr.ZabrSmileSection::with_exercise_time(
    expiry,
    forward,
    parameters,
    @zabr.ZabrShortMaturityLognormal,
  )
  let strikes = [0.02, 0.03, 0.04, 0.05]
  let volatilities = strikes.map(strike => {
    @volatility.SmileSection::volatility(smile, strike)
  })
  let fit = model.create_interpolation(
    strikes,
    volatilities,
    expiry,
    forward,
    parameters,
    [true, true, true, true, true],
    zabr_cube_fit_settings(),
  )
  fit.update() catch {
    error => fail(error.message())
  }
  assert_eq(fit.parameters(), parameters)
  assert_eq(model.extract_gamma(fit), 0.75)
  let interpolation = fit.as_interpolation()
  let probe = 0.025
  let expected = @volatility.SmileSection::volatility(smile, probe)
  assert_true((interpolation.call(probe) - expected).abs() < 1.0e-10)
}

///|
test "ZABR model factories expose concrete interpolation and smile interfaces" {
  let model : @swaption_cube.Model = @swaption_cube.SwaptionVolCubeZabrModel::new(
    evaluation=@zabr.ZabrShortMaturityNormal,
  )
  let expiry = 2.0
  let forward = Ref(0.035)
  let parameters = [0.045, 0.6, 0.45, -0.25, 0.75]
  let smile : @swaption_cube.ZabrSmileSection = model.create_smile_section(
    expiry,
    forward.val,
    parameters,
    0.0,
    ShiftedLognormal,
  )
  assert_eq(smile.model().gamma(), 0.75)
  let strikes = [0.02, 0.03, 0.04, 0.05]
  let vols = strikes.map(strike => {
    @volatility.SmileSection::volatility(smile, strike)
  })
  let fit : @swaption_cube.ZabrInterpolation = model.create_interpolation(
    strikes,
    vols,
    expiry,
    forward,
    parameters,
    [true, true, true, true, true],
    zabr_cube_fit_settings(),
  )
  assert_eq(fit.expiry(), expiry)
  assert_eq(fit.forward(), forward.val)
  fit.update()
  assert_eq(model.extract_gamma(fit), smile.model().gamma())
  for i, strike in strikes {
    @testkit.assert_golden(fit.call(strike), vols[i], atol=1.0e-12, rtol=0.0)
  }
}

///|
test "typed ZABR cube shares calibration state with its XABR view" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube : @swaption_cube.ZabrSwaptionVolatilityCube = vars.zabr_cube(
      gamma=0.75,
    )
    let surface : &@swaption.SwaptionVolatilityStructure = cube
    let cube_view = cube.as_xabr_cube()
    assert_true(@swaption_cube.as_swaption_volatility_cube(surface) is Some(_))
    assert_true(
      @swaption_cube.as_sabr_swaption_volatility_cube(surface) is None,
    )
    assert_true(
      @swaption.SwaptionVolatilityStructure::as_swaption_volatility_discrete(
        surface,
      )
      is Some(_),
    )
    assert_eq(
      @swaption_cube.SwaptionVolatilityCube::required_number_of_strikes(cube),
      1,
    )
    assert_eq(cube.sparse_sabr_parameters()[(0, 6)], 0.75)
    cube.recalibration(0.55, vars.cube_swaps[0])
    assert_eq(
      cube.dense_sabr_parameters()[(0, 3)],
      cube_view.dense_sabr_parameters()[(0, 3)],
    )
    assert_eq(cube.sparse_sabr_parameters()[(0, 3)], 0.55)
  })
}

///|
test "ZABR model supports the alternate short-maturity normal kernel" {
  let model : &@swaption_cube.XabrModelTraits = @swaption_cube.SwaptionVolCubeZabrModel::new(
    evaluation=@zabr.ZabrShortMaturityNormal,
  )
  let parameters = [0.045, 0.6, 0.45, -0.25, 1.0]
  let smile = model.create_smile_section(2.0, 0.035, parameters, 0.0, Normal)
  let atm = @volatility.SmileSection::atm_level(smile)
  assert_true(@volatility.SmileSection::volatility(smile, atm) > 0.0)
}

///|
test "ZABR model rejects shifted volatility structures" {
  let model : &@swaption_cube.XabrModelTraits = @swaption_cube.SwaptionVolCubeZabrModel::new()
  let result = Ok(
    model.create_smile_section(
      2.0,
      0.035,
      [0.045, 0.6, 0.45, -0.25, 1.0],
      0.02,
      ShiftedLognormal,
    ),
  ) catch {
    error => Err(error)
  }
  guard result is Err(Requirement(message)) else {
    fail("expected shifted-volatility requirement")
  }
  assert_true(message.contains("does not support shifted volatilities"))
}

///|
test "ZABR interpolation requires five parameters and five fixed flags" {
  let model : &@swaption_cube.XabrModelTraits = @swaption_cube.SwaptionVolCubeZabrModel::new()
  let parameters = [0.045, 0.6, 0.45, -0.25, 1.0]
  let flags = [true, true, true, true, true]
  for
    (guess, fixed, expected) in [
      (parameters[:4].to_owned(), flags, "5 parameters"),
      (parameters, flags[:4].to_owned(), "5 fixed flags"),
    ] {
    let result = Ok(
      model.create_interpolation(
        [0.03, 0.04],
        [0.2, 0.2],
        2.0,
        0.035,
        guess,
        fixed,
        zabr_cube_fit_settings(),
      ),
    ) catch {
      error => Err(error)
    }
    guard result is Err(Requirement(message)) else {
      fail("expected ZABR input length requirement")
    }
    assert_true(message.contains(expected), msg=message)
  }
}

///|
test "swaptionvolatilitycube.cpp::testZabrVols" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.zabr_cube()
    vars.assert_atm_recovery(cube, 5.0e-4)
    vars.assert_spread_recovery(cube, 15.0e-4)
    let option = cube_years(10)
    let swap = cube_years(2)
    ignore(
      @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
        cube, option, swap,
      ),
    )
    let strike = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
      cube, option, swap,
    )
    assert_true(
      @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        cube,
        option,
        swap,
        strike,
        extrapolate=true,
      ) >
      0.0,
    )
  })
}

///|
test "swaptionvolatilitycube.cpp::testZabrSmileSection" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.zabr_cube()
    let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
      cube,
      @time.Period::new(5, @time.Years),
      @time.Period::new(5, @time.Years),
    )
    let atm = @volatility.SmileSection::atm_level(smile)
    assert_true(atm > 0.0)
    for strike in [atm * 0.8, atm, atm * 1.2] {
      assert_true(@volatility.SmileSection::volatility(smile, strike) > 0.0)
    }
  })
}

///|
fn check_zabr_smile_dispatch(
  smile : &@volatility.SmileSection,
  parameters : Array[Double],
  spreads : Array[Double],
) -> Unit raise {
  let expected = @zabr.ZabrSmileSection::with_exercise_time(
    @volatility.SmileSection::exercise_time(smile),
    @volatility.SmileSection::atm_level(smile),
    parameters,
    @zabr.ZabrShortMaturityLognormal,
  )
  check_cube_smile_dispatch(smile, expected, spreads)
}

///|
test "swaptionvolatilitycube.cpp::testZabrParameters" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.zabr_cube()
    let grid = cube.dense_sabr_parameters()
    let parameters = []
    let forwards = []
    let vols = []
    for tenor in [2, 4, 3] {
      let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
        cube,
        cube_years(10),
        cube_years(tenor),
      )
      let time = @volatility.SmileSection::exercise_time(smile)
      let params = cube_parameters_at(grid, time, tenor.to_double(), 5)
      let forward = @volatility.SmileSection::atm_level(smile)
      check_zabr_smile_dispatch(smile, params, vars.cube_strikes)
      parameters.push(params)
      forwards.push(forward)
      vols.push(@volatility.SmileSection::volatility(smile, forward))
    }
    @testkit.assert_golden(
      forwards[2],
      0.5 * (forwards[0] + forwards[1]),
      atol=1.0e-4,
      rtol=0.0,
    )
    @testkit.assert_golden(
      vols[2],
      0.5 * (vols[0] + vols[1]),
      atol=5.0e-3,
      rtol=0.0,
    )
    for i in [0, 2, 3] {
      @testkit.assert_golden(
        parameters[2][i],
        0.5 * (parameters[0][i] + parameters[1][i]),
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "swaptionvolatilitycube.cpp::testZabrWithNonUnitGamma" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.zabr_cube(gamma=0.75)
    vars.assert_atm_recovery(cube, 8.0e-4)
    let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
      cube,
      @time.Period::new(5, @time.Years),
      @time.Period::new(5, @time.Years),
    )
    let atm = @volatility.SmileSection::atm_level(smile)
    for strike in [atm * 0.8, atm, atm * 1.2] {
      assert_true(@volatility.SmileSection::volatility(smile, strike) > 0.0)
    }
  })
}

///|
test "swaptionvolatilitycube.cpp::testZabrWithFreeGamma" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = vars.zabr_cube(fixed_gamma=false)
    let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
      cube,
      vars.cube_options[0],
      vars.cube_swaps[0],
    )
    let time = @volatility.SmileSection::exercise_time(smile)
    let length = @swaption.SwaptionVolatilityStructure::swap_length_tenor(
      cube,
      vars.cube_swaps[0],
    )
    let parameters = cube_parameters_at(
      cube.dense_sabr_parameters(),
      time,
      length,
      5,
    )
    let gamma = parameters[4]
    assert_true(gamma > 0.1)
    assert_true(gamma < 1.9)
    assert_true((gamma - 1.0).abs() > 1.0e-6)
    check_zabr_smile_dispatch(smile, parameters, vars.cube_strikes)
    assert_true(
      @volatility.SmileSection::volatility(
        smile,
        @volatility.SmileSection::atm_level(smile),
      ) >
      0.0,
    )
  })
}

///|
test "swaptionvolatilitycube.cpp::testZabrShiftedVolThrows" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let shifted_atm = vars.atm_surface(
      ShiftedLognormal,
      shifts=Array::makei(vars.atm_options.length(), _ => {
        Array::make(vars.atm_swaps.length(), 0.02)
      }),
    )
    let cube = vars.zabr_cube(atm=shifted_atm)
    let option = vars.cube_options[0]
    let swap = vars.cube_swaps[0]
    let strike = @swaption_cube.SwaptionVolatilityCube::atm_strike_from_tenors(
      cube, option, swap,
    )
    let rejected = Ok(
      @swaption.SwaptionVolatilityStructure::volatility_period_tenor(
        cube,
        option,
        swap,
        strike,
        extrapolate=true,
      ),
    ) catch {
      error => Err(error)
    }
    guard rejected is Err(Requirement(message)) else {
      fail("expected ZABR shifted volatility rejection")
    }
    assert_true(message.contains("does not support shifted volatilities"))
  })
}

///|
test "swaptionvolatilitycube.cpp::testZabrAlternativeKernel" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    let cube = @swaption_cube.XabrSwaptionVolatilityCube::new(
      vars.atm_handle,
      vars.cube_options,
      vars.cube_swaps,
      vars.cube_strikes,
      vars.cube_quotes,
      vars.swap_index,
      vars.short_swap_index,
      false,
      vars.zabr_guesses(1.0),
      [false, true, false, false, true],
      true,
      model=@swaption_cube.SwaptionVolCubeZabrModel::new(
        evaluation=@zabr.ZabrShortMaturityNormal,
      ),
    )
    let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
      cube,
      @time.Period::new(5, @time.Years),
      @time.Period::new(5, @time.Years),
    )
    let atm = @volatility.SmileSection::atm_level(smile)
    assert_true(atm > 0.0)
    assert_true(@volatility.SmileSection::volatility(smile, atm) > 0.0)
  })
}

///|
test "swaptionvolatilitycube.cpp::testZabrObservability" {
  @observe.with_saved_settings(() => {
    let vars = SwaptionCubeTestVars::new()
    vars.check_reference_date_change(() => vars.zabr_cube())
  })
}
