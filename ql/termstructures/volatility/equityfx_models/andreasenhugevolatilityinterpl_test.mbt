///|
fn andreasen_huge_flat_curve(
  reference_date : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date,
    rate,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn andreasen_huge_vanilla(
  expiry : @time.Date,
  strike : Double,
) -> @options.VanillaOption raise {
  @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
    @valuation.EuropeanExercise::new(expiry),
  )
}

///|
test "Andreasen-Huge calibrates sparse smiles and prices both option types" {
  let reference = @time.Date::new(2025, 1, 1)
  let first_expiry = reference.add_days(365)
  let final_expiry = reference.add_days(730)
  let risk_free = andreasen_huge_flat_curve(reference, 0.03)
  let dividend = andreasen_huge_flat_curve(reference, 0.01)
  let calibration_set : @equityfx_models.CalibrationSet = []
  // The later expiry has only one strike. The first tests all interpolation modes.
  for
    (expiry, strike, vol) in [
      (final_expiry, 100.0, 0.23),
      (first_expiry, 110.0, 0.21),
      (first_expiry, 90.0, 0.24),
      (first_expiry, 100.0, 0.22),
    ] {
    calibration_set.push(
      (
        andreasen_huge_vanilla(expiry, strike),
        @quotes.SimpleQuote::new(Some(vol)),
      ),
    )
  }
  let calibration_types : Array[@equityfx_models.CalibrationType] = [
    Call,
    Put,
    CallPut,
  ]
  let interpolation_types : Array[@equityfx_models.InterpolationType] = [
    PiecewiseConstant,
    Linear,
    CubicSpline,
  ]
  for calibration_type in calibration_types {
    for interpolation_type in interpolation_types {
      let surface = @equityfx_models.AndreasenHugeVolatilityInterpl::new(
        calibration_set,
        @quotes.make_quote_handle(100.0),
        risk_free,
        dividend,
        calibration_type~,
        interpolation_type~,
        n_grid_points=161,
      )
      assert_eq(surface.max_date(), final_expiry)
      assert_eq(surface.min_strike(), 11.25)
      assert_eq(surface.max_strike(), 880.0)
      assert_true(physical_equal(surface.risk_free_rate(), risk_free))
      let (minimum, maximum, average) = surface.calibration_error()
      assert_true(minimum >= 0.0 && minimum <= average && average <= maximum)
      assert_true(maximum < 1.0e-3)
      for
        (time, strike, vol) in [
          (1.0, 90.0, 0.24),
          (1.0, 100.0, 0.22),
          (1.0, 110.0, 0.21),
          (2.0, 100.0, 0.23),
        ] {
        let forward = 100.0 * @core_math.exp(0.02 * time)
        let discount = @core_math.exp(-0.03 * time)
        @testkit.assert_golden(
          surface.fwd(time),
          forward,
          atol=1.0e-12,
          rtol=0.0,
        )
        let expected = @formulas.black_formula(
          @valuation.Call,
          strike,
          forward,
          vol * time.sqrt(),
          discount~,
        )
        let call = surface.option_price(time, strike, @valuation.Call)
        let put = surface.option_price(time, strike, @valuation.Put)
        @testkit.assert_golden(call, expected, atol=0.02, rtol=0.0)
        @testkit.assert_golden(
          call - put,
          discount * (forward - strike),
          atol=1.0e-12,
          rtol=0.0,
        )
      }
      for time in [0.5, 1.0, 1.5, 2.5] {
        for strike in [90.0, 110.0] {
          let local_vol = surface.local_vol(time, strike)
          assert_true(local_vol > 0.0 && local_vol.is_finite())
        }
      }
    }
  }
}

///|
test "Andreasen-Huge rebuilds cached slices after a volatility quote changes" {
  let reference = @time.Date::new(2025, 1, 1)
  let option = andreasen_huge_vanilla(reference.add_days(365), 100.0)
  let overwritten : &@quotes.Quote = @quotes.SimpleQuote::new(None)
  let quote = @quotes.SimpleQuote::new(Some(0.20))
  let curve = andreasen_huge_flat_curve(reference, 0.0)
  let surface = @equityfx_models.AndreasenHugeVolatilityInterpl::new(
    [(option, overwritten), (option, quote)],
    @quotes.make_quote_handle(100.0),
    curve,
    curve,
    n_grid_points=101,
    min_strike=50.0,
    max_strike=200.0,
  )
  assert_eq(surface.min_strike(), 50.0)
  assert_eq(surface.max_strike(), 200.0)
  let price = surface.option_price(1.0, 100.0, @valuation.Call)
  let local_vol = surface.local_vol(1.0, 100.0)
  quote.set_value(0.35)
  assert_false(@observe.LazyObjectBehavior::is_calculated(surface))
  let updated_price = surface.option_price(1.0, 100.0, @valuation.Call)
  let updated_local_vol = surface.local_vol(1.0, 100.0)
  assert_true(updated_price > price + 1.0)
  assert_true(updated_local_vol > local_vol + 0.05)
  let expected = @formulas.black_formula(@valuation.Call, 100.0, 100.0, 0.35)
  @testkit.assert_golden(updated_price, expected, atol=0.02, rtol=0.0)
  let (minimum, maximum, average) = surface.calibration_error()
  assert_eq(minimum, maximum)
  assert_eq(average, minimum / 2.0)
  assert_true(surface.option_price(0.99, 100.0, @valuation.Call) > price + 1.0)
}

///|
priv enum AndreasenHugeQuery {
  CallPrice
  PutPrice
  LocalVol
  CalibrationError
  Recalculate
  UncachedTime
}

///|
fn andreasen_huge_cached_values(
  surface : @equityfx_models.AndreasenHugeVolatilityInterpl,
) -> (Double, Double, Double) raise {
  (
    surface.option_price(1.0, 100.0, @valuation.Call),
    surface.option_price(1.0, 100.0, @valuation.Put),
    surface.local_vol(1.0, 100.0),
  )
}

///|
test "Andreasen-Huge cached queries follow market updates and relinks" {
  let reference = @time.Date::new(2025, 1, 1)
  let expiry = reference.add_days(365)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let option = andreasen_huge_vanilla(expiry, 100.0)
  let calibration_types : Array[@equityfx_models.CalibrationType] = [
    Call,
    Put,
    CallPut,
  ]
  let queries : Array[AndreasenHugeQuery] = [
    CallPrice,
    PutPrice,
    LocalVol,
    CalibrationError,
    Recalculate,
    UncachedTime,
  ]
  for calibration_type in calibration_types {
    let vol_quote = @quotes.SimpleQuote::new(Some(0.20))
    let spot_quote = @quotes.SimpleQuote::new(Some(100.0))
    let risk_free_quote = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_quote = @quotes.SimpleQuote::new(Some(0.0))
    let spot = @quotes.quote_handle(spot_quote)
    let risk_free = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    let dividend = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      reference,
      @quotes.quote_handle(risk_free_quote),
      day_counter~,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
      reference,
      @quotes.quote_handle(dividend_quote),
      day_counter~,
    )
    risk_free.link_to(Some(risk_free_curve))
    dividend.link_to(Some(dividend_curve))
    let make_surface = () => {
      @equityfx_models.AndreasenHugeVolatilityInterpl::new(
        [(option, vol_quote)],
        spot,
        risk_free,
        dividend,
        calibration_type~,
        n_grid_points=101,
        min_strike=50.0,
        max_strike=200.0,
      )
    }
    let surfaces = queries.map(query => {
      let surface = make_surface()
      ignore(andreasen_huge_cached_values(surface))
      (query, surface)
    })
    let market_changes : Array[() -> Unit raise @base.QlError] = [
      () => vol_quote.set_value(0.35),
      () => spot_quote.set_value(105.0),
      () => risk_free_quote.set_value(0.04),
      () => dividend_quote.set_value(0.03),
      () => {
        let replacement : &@quotes.Quote = @quotes.SimpleQuote::new(Some(95.0))
        spot.link_to(Some(replacement))
      },
      () => {
        risk_free.link_to(
          Some(andreasen_huge_flat_curve(reference, 0.06).get()),
        )
      },
      () => {
        dividend.link_to(Some(andreasen_huge_flat_curve(reference, 0.05).get()))
      },
    ]
    let mut previous = andreasen_huge_cached_values(make_surface())
    for index, change in market_changes {
      change()
      let (call, put, local_vol) = andreasen_huge_cached_values(make_surface())
      assert_true((call - previous.0).abs() > 1.0e-4)
      assert_true((put - previous.1).abs() > 1.0e-4)
      assert_true((local_vol - previous.2).abs() > 1.0e-6)
      previous = (call, put, local_vol)
      for (query, surface) in surfaces {
        match query {
          CallPrice =>
            assert_eq(surface.option_price(1.0, 100.0, @valuation.Call), call)
          PutPrice =>
            assert_eq(surface.option_price(1.0, 100.0, @valuation.Put), put)
          LocalVol => assert_eq(surface.local_vol(1.0, 100.0), local_vol)
          CalibrationError => ignore(surface.calibration_error())
          Recalculate => @observe.LazyObjectBehavior::recalculate(surface)
          UncachedTime =>
            ignore(
              surface.option_price(
                0.95 - 0.01 * index.to_double(),
                100.0,
                @valuation.Call,
              ),
            )
        }
        assert_eq(andreasen_huge_cached_values(surface), (call, put, local_vol))
      }
    }
  }
}

///|
test "Andreasen-Huge validates instruments and defers strike-bound validation" {
  let reference = @time.Date::new(2025, 1, 1)
  let expiry = reference.add_days(365)
  let curve = andreasen_huge_flat_curve(reference, 0.0)
  let spot = @quotes.make_quote_handle(100.0)
  let quote : &@quotes.Quote = @quotes.SimpleQuote::new(Some(0.2))
  let american = @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
    @valuation.AmericanExercise::new(reference, expiry),
  )
  let digital = @options.VanillaOption::new(
    @instruments.CashOrNothingPayoff::new(@valuation.Call, 100.0, 1.0),
    @valuation.EuropeanExercise::new(expiry),
  )
  let no_quotes = Ok(
    @equityfx_models.AndreasenHugeVolatilityInterpl::new([], spot, curve, curve),
  ) catch {
    error => Err(error)
  }
  assert_true(
    no_quotes is Err(@base.Requirement("undefined grid or calibration set")),
  )
  let wrong_exercise = Ok(
    @equityfx_models.AndreasenHugeVolatilityInterpl::new(
      [(american, quote)],
      spot,
      curve,
      curve,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    wrong_exercise is Err(@base.Requirement("European option required")),
  )
  let wrong_payoff = Ok(
    @equityfx_models.AndreasenHugeVolatilityInterpl::new(
      [(digital, quote)],
      spot,
      curve,
      curve,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    wrong_payoff is Err(@base.Requirement("plain vanilla payoff required")),
  )
  let surface = @equityfx_models.AndreasenHugeVolatilityInterpl::new(
    [(andreasen_huge_vanilla(expiry, 100.0), quote)],
    spot,
    curve,
    curve,
    min_strike=150.0,
    max_strike=50.0,
  )
  let invalid_bounds = Ok(surface.calibration_error()) catch {
    error => Err(error)
  }
  assert_true(
    invalid_bounds
    is Err(@base.Requirement("max strike must be greater than min strike")),
  )
}

///|
priv struct AndreasenHugeResidualProbe {
  mut residuals : Array[Double]
}

///|
impl @optimization.OptimizationMethod for AndreasenHugeResidualProbe with fn minimize(
  self,
  problem,
  _end_criteria,
) raise {
  self.residuals = Array::from_iter(
    problem.values(problem.current_value()).iter(),
  )
  @optimization.StationaryPoint
}

///|
test "Andreasen-Huge v1.44 selects joint vega errors using finite-difference grid indices" {
  let reference = @time.Date::new(2025, 1, 1)
  let expiry = reference.add_days(365)
  let curve = andreasen_huge_flat_curve(reference, 0.0)
  let strikes = [90.0, 100.0, 110.0]
  let calibration_set : @equityfx_models.CalibrationSet = []
  for strike in strikes {
    calibration_set.push(
      (
        andreasen_huge_vanilla(expiry, strike),
        @quotes.SimpleQuote::new(Some(0.2)),
      ),
    )
  }
  let probe : AndreasenHugeResidualProbe = { residuals: [], }
  let surface = @equityfx_models.AndreasenHugeVolatilityInterpl::new(
    calibration_set,
    @quotes.make_quote_handle(100.0),
    curve,
    curve,
    calibration_type=CallPut,
    optimization_method=probe,
    n_grid_points=21,
    min_strike=50.0,
    max_strike=200.0,
  )
  let (_, _, average) = surface.calibration_error()
  assert_eq(probe.residuals.length(), 6)
  // The first three mesh nodes are all below the forward. The third quote is
  // above it, so choosing by quote moneyness instead would select a call error.
  let mut put_error_sum = 0.0
  for i, strike in strikes {
    let vega = @formulas.black_formula_vol_derivative(strike, 100.0, 0.2, 1.0) /
      100.0
    put_error_sum += (probe.residuals[i] / vega).abs()
  }
  assert_true(
    (probe.residuals[2].abs() - probe.residuals[5].abs()).abs() > 1.0e-8,
  )
  @testkit.assert_golden(average, put_error_sum / 3.0, atol=1.0e-13, rtol=0.0)
}
