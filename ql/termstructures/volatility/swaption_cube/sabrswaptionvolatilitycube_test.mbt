// Ported from QuantLib v1.44 ql/termstructures/volatility/swaption/sabrswaptionvolatilitycube.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Giorgio Facchinetti
// Copyright (C) 2014, 2015 Peter Caspers
// Copyright (C) 2023 Ignacio Anguita
// Copyright (C) 2026 Aaditya Panikath

///|
test "ATM calibration queries the current ATM grid through the parent trait" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let yield_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
        @observe.Observable::node(y)
      },
    )
    yield_handle.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
    )
    let long = @swap_indexes.EuriborSwapIsdaFixA::new(
      @time.Period::new(5, Years),
      forwarding=yield_handle,
    )
    let short = @swap_indexes.EuriborSwapIsdaFixA::new(
      @time.Period::new(1, Years),
      forwarding=yield_handle,
    )
    let quote = @quotes.SimpleQuote::new(Some(0.01))
    let atm_vol = @quotes.quote_handle(quote)
    let atm : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    let sparse_tenors = [1, 5].map(n => @time.Period::new(n, Years))
    let dense_tenors = [1, 3, 5].map(n => @time.Period::new(n, Years))
    let guess_alpha = @quotes.SimpleQuote::new(Some(0.01))
    let guesses = Array::makei(4, _ => {
      [
        @quotes.quote_handle(guess_alpha),
        @quotes.make_quote_handle(0.0),
        @quotes.make_quote_handle(0.0),
        @quotes.make_quote_handle(0.0),
      ]
    })
    let spreads = Array::makei(4, _ => [@quotes.make_quote_handle(0.0)])
    let matrix = @swaption.SwaptionVolatilityMatrix::with_reference_date_quote(
      today,
      calendar,
      Following,
      sparse_tenors,
      sparse_tenors,
      Array::makei(2, _ => Array::make(2, atm_vol)),
      day_counter,
      volatility_type=Normal,
    )
    let dense_matrix = @swaption.SwaptionVolatilityMatrix::with_reference_date_quote(
      today,
      calendar,
      Following,
      dense_tenors,
      dense_tenors,
      Array::makei(3, _ => Array::make(3, atm_vol)),
      day_counter,
      volatility_type=Normal,
    )
    // A shifted-lognormal constant supplies the shift queried before the
    // discrete-type check in the two-pass calibration.
    let constant = @swaption.ConstantSwaptionVolatility::with_reference_date(
      today,
      calendar,
      Following,
      0.01,
      day_counter,
    )
    for
      (atm_calibrated, single_pass) in [
        (true, false),
        (false, true),
        (true, true),
      ] {
      atm.link_to(Some(matrix))
      let cube = @swaption_cube.SabrSwaptionVolatilityCube::new(
        atm,
        sparse_tenors,
        sparse_tenors,
        [0.0],
        spreads,
        long,
        short,
        false,
        guesses,
        [true, true, true, true],
        atm_calibrated,
        single_pass_calibration=single_pass,
      )
      let erased : &@swaption.SwaptionVolatilityStructure = cube
      assert_true(@swaption_cube.as_swaption_volatility_cube(erased) is Some(_))
      assert_true(
        @swaption_cube.as_sabr_swaption_volatility_cube(erased) is Some(_),
      )
      assert_true(
        @swaption.SwaptionVolatilityStructure::as_swaption_volatility_discrete(
          erased,
        )
        is Some(_),
      )
      assert_eq(cube.dense_sabr_parameters().rows(), 4)
      atm.link_to(Some(dense_matrix))
      assert_eq(cube.dense_sabr_parameters().rows(), 9)
      assert_eq(cube.market_vol_cube().rows(), 4)
      assert_eq(
        cube.sparse_sabr_parameters().rows(),
        if single_pass {
          9
        } else {
          4
        },
      )
      let tenor = @time.Period::new(3, Years)
      let smile = @swaption.SwaptionVolatilityStructure::smile_section_period_tenor(
        erased, tenor, tenor,
      )
      let strike = @volatility.SmileSection::atm_level(smile)
      assert_true(
        (@volatility.SmileSection::volatility(smile, strike) - 0.01).abs() <=
        1.0e-12,
      )
      atm.link_to(Some(constant))
      let rejected = Ok(cube.vol_cube_atm_calibrated()) catch {
        error => Err(error)
      }
      guard rejected is Err(Requirement(message)) else {
        fail("expected the non-discrete ATM precondition")
      }
      assert_true(
        message.contains("derived from SwaptionVolatilityDiscrete"),
        msg=message,
      )
      atm.link_to(Some(matrix))
      let swap_tenor = sparse_tenors[0]
      cube.recalibration(0.05, swap_tenor)
      assert_true(
        (cube.sparse_sabr_parameters()[(0, 3)] - 0.05).abs() <= 1.0e-12,
      )
      cube.recalibration_with_betas([0.10, 0.15], swap_tenor)
      let parameters = cube.sparse_sabr_parameters()
      assert_true((parameters[(0, 3)] - 0.10).abs() <= 1.0e-12)
      assert_true((parameters[(1, 3)] - 0.15).abs() <= 1.0e-12)
      assert_true(parameters[(2, 3)].abs() <= 1.0e-12)
      cube.recalibration_with_tenors(sparse_tenors, [0.05, 0.10], swap_tenor)
      cube.update_after_recalibration()
      let parameters = cube.sparse_sabr_parameters()
      assert_true((parameters[(0, 3)] - 0.05).abs() <= 1.0e-12)
      assert_true((parameters[(1, 3)] - 0.10).abs() <= 1.0e-12)
      guess_alpha.set_value(0.01001)
      assert_true(cube.sparse_sabr_parameters()[(0, 3)].abs() <= 1.0e-12)
      guess_alpha.set_value(0.01)
    }
  })
}

///|
fn xabr_test_settings() -> @swaption_cube.XabrFitSettings {
  {
    vega_weighted: false,
    end_criteria: None,
    optimization_method: None,
    error_accept: 1.0e-12,
    use_max_error: false,
    max_guesses: 1,
    shift: 0.0,
    volatility_type: Normal,
  }
}

///|
test "SABR factory result evaluates the updated fit through standard interpolation" {
  let model : &@swaption_cube.XabrModelTraits = @swaption_cube.SwaptionVolCubeSabrModel::new()
  let forward = 0.035
  let expiry = 2.0
  let alpha = 0.045
  let beta = 0.6
  let nu = 0.45
  let rho = -0.25
  let strikes = [0.02, 0.03, 0.04, 0.05]
  let vols = []
  for strike in strikes {
    vols.push(
      @parametric.sabr_volatility(strike, forward, expiry, alpha, beta, nu, rho),
    )
  }
  let fit = model.create_interpolation(
    strikes,
    vols,
    expiry,
    forward,
    [0.075, beta, nu, rho],
    [false, true, true, true],
    { ..xabr_test_settings(), volatility_type: ShiftedLognormal, },
  )
  let interpolation = fit.as_interpolation()
  fit.update() catch {
    error => fail(error.message())
  }
  let strike = 0.025
  let expected = @parametric.sabr_volatility(
    strike, forward, expiry, alpha, beta, nu, rho,
  )
  assert_true((interpolation.call(strike) - expected).abs() < 1.0e-8)
  assert_eq(model.extract_gamma(fit), 0.0)
}

///|
priv struct FiveParameterTestModel {}

///|
priv struct FiveParameterTestFit {
  interpolation : @interpolations.Interpolation
  gamma_to_fit : Double
  mut gamma : Double
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn update(
  self,
) raise @base.QlError {
  self.interpolation.update()
  self.gamma = self.gamma_to_fit
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn as_interpolation(
  self,
) {
  self.interpolation
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn parameters(
  self,
) {
  [0.01, 0.0, 0.0, 0.0, self.gamma]
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn weights(
  _self,
) {
  @linear_algebra.QlArray::from_iter([0.5, 0.5].iter())
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn rms_error(
  _self,
) {
  0.0
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn max_error(
  _self,
) {
  0.0
}

///|
impl @swaption_cube.XabrCubeInterpolation for FiveParameterTestFit with fn end_criteria(
  _self,
) {
  None
}

///|
impl @swaption_cube.XabrModelTraits for FiveParameterTestModel with fn n_params(
  _self,
) {
  5
}

///|
fn fitted_test_gamma(time : Double, beta_guess : Double) -> Double {
  0.001 + time * 0.0001 + beta_guess * 0.001
}

///|
impl @swaption_cube.XabrModelTraits for FiveParameterTestModel with fn create_interpolation(
  _self,
  strikes,
  vols,
  time,
  _forward,
  guesses,
  _fixed,
  _settings,
) raise @base.QlError {
  let fit : FiveParameterTestFit = {
    interpolation: @interpolations.LinearInterpolation::new(strikes, vols),
    gamma_to_fit: fitted_test_gamma(time, guesses[1]),
    gamma: guesses[4],
  }
  fit
}

///|
impl @swaption_cube.XabrModelTraits for FiveParameterTestModel with fn extract_gamma(
  _self,
  fit,
) {
  fit.parameters()[4]
}

///|
impl @swaption_cube.XabrModelTraits for FiveParameterTestModel with fn create_smile_section(
  _self,
  time,
  forward,
  parameters,
  shift,
  volatility_type,
) raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_time(
    time,
    parameters[0] + parameters[4],
    @daycounters.Actual365Fixed::new().to_day_counter(),
    atm_level=forward,
    volatility_type~,
    shift~,
  )
}

///|
test "XABR model extracts each interpolation's updated gamma" {
  let model : &@swaption_cube.XabrModelTraits = FiveParameterTestModel::{ }
  let guesses = [0.01, 0.0, 0.0, 0.0, 0.7]
  let strikes = [0.02, 0.04]
  let vols = [0.01, 0.01]
  let fixed = [true, true, true, true, false]
  let first = model.create_interpolation(
    strikes,
    vols,
    1.0,
    0.03,
    guesses,
    fixed,
    xabr_test_settings(),
  )
  let second = model.create_interpolation(
    strikes,
    vols,
    3.0,
    0.03,
    guesses,
    fixed,
    xabr_test_settings(),
  )
  assert_eq(model.extract_gamma(first), 0.7)
  first.update()
  second.update()
  assert_eq(
    first.parameters()[:4].to_owned(),
    second.parameters()[:4].to_owned(),
  )
  assert_eq(model.extract_gamma(first), fitted_test_gamma(1.0, 0.0))
  assert_eq(model.extract_gamma(second), fitted_test_gamma(3.0, 0.0))
}

///|
fn assert_test_gamma_layers(
  parameters : @linear_algebra.Matrix,
  first_beta : Double,
  last_beta : Double,
) -> Unit raise {
  assert_eq(parameters.columns(), 11)
  let first_length = parameters[(0, 0)]
  let first_time = parameters[(0, 1)]
  for row in 0..<parameters.rows() {
    let time = parameters[(row, 1)]
    let beta = if parameters[(row, 0)] == first_length {
      if time == first_time {
        first_beta
      } else {
        last_beta
      }
    } else {
      0.0
    }
    assert_true(
      (parameters[(row, 6)] - fitted_test_gamma(time, beta)).abs() < 1.0e-12,
    )
  }
}

///|
test "five-parameter XABR fits retain gamma across grid and tenor recalibration" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
        @observe.Observable::node(y)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)))
    let tenors = [1, 5].map(n => @time.Period::new(n, Years))
    let long = @swap_indexes.EuriborSwapIsdaFixA::new(
      tenors[1],
      forwarding=curve,
    )
    let short = @swap_indexes.EuriborSwapIsdaFixA::new(
      tenors[0],
      forwarding=curve,
    )
    let atm : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(v => {
        @observe.Observable::node(v)
      },
    )
    atm.link_to(
      Some(
        @swaption.SwaptionVolatilityMatrix::with_reference_date(
          today,
          calendar,
          Following,
          tenors,
          tenors,
          @linear_algebra.Matrix::new(2, 2, fill=0.01),
          day_counter,
          volatility_type=Normal,
        ),
      ),
    )
    let spreads = Array::makei(4, _ => [0.0, 0.0].map(@quotes.make_quote_handle))
    let guesses = Array::makei(4, _ => {
      [0.01, 0.0, 0.0, 0.0, 0.7].map(@quotes.make_quote_handle)
    })
    for
      (atm_calibrated, single_pass) in [
        (false, false),
        (true, false),
        (false, true),
        (true, true),
      ] {
      let cube = @swaption_cube.XabrSwaptionVolatilityCube::new(
        atm,
        tenors,
        tenors,
        [0.0, 0.005],
        spreads,
        long,
        short,
        false,
        guesses,
        [true, true, true, true, false],
        atm_calibrated,
        single_pass_calibration=single_pass,
        model=FiveParameterTestModel::{ },
      )
      let erased : &@swaption.SwaptionVolatilityStructure = cube
      assert_true(@swaption_cube.as_swaption_volatility_cube(erased) is Some(_))
      assert_true(
        @swaption_cube.as_sabr_swaption_volatility_cube(erased) is None,
      )
      assert_test_gamma_layers(cube.sparse_sabr_parameters(), 0.0, 0.0)
      let dense = atm_calibrated || single_pass
      if dense {
        assert_test_gamma_layers(cube.dense_sabr_parameters(), 0.0, 0.0)
      }
      let market = cube.fill_volatility_cube(market_spreads=true)
      let standalone = cube.sabr_calibration(market)
      let tenor = tenors[0]
      cube.recalibration(0.05, tenor)
      assert_test_gamma_layers(cube.sparse_sabr_parameters(), 0.05, 0.05)
      cube.recalibration_with_betas([0.10, 0.15], tenor)
      assert_test_gamma_layers(cube.sparse_sabr_parameters(), 0.10, 0.15)
      cube.recalibration_with_tenors(tenors, [0.15, 0.20], tenor)
      assert_test_gamma_layers(cube.sparse_sabr_parameters(), 0.15, 0.20)
      cube.sabr_calibration_section(market, standalone, tenor)
      if !(atm_calibrated && single_pass) {
        let time = cube.sparse_sabr_parameters()[(0, 1)]
        let smile = cube.smile_section_from_parameters(time, 1.0, standalone)
        let strike = @volatility.SmileSection::atm_level(smile)
        let vol = @volatility.SmileSection::volatility(smile, strike)
        assert_true(
          (vol - (0.01 + fitted_test_gamma(time, 0.15))).abs() < 1.0e-12,
        )
      }
      cube.update_after_recalibration()
      assert_test_gamma_layers(cube.sparse_sabr_parameters(), 0.15, 0.20)
      if dense {
        assert_test_gamma_layers(cube.dense_sabr_parameters(), 0.15, 0.20)
      }
    }
  })
}
