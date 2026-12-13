// Ported from QuantLib v1.44 test-suite/cms.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2006 Giorgio Facchinetti
// Copyright (C) 2006 Mario Pucci
// Copyright (C) 2014 Peter Caspers

///|
priv struct CmsFixture {
  curve : @observe.Handle[&@yield.YieldTermStructure]
  ibor : @indexes.IborIndex
  atm : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  sabr_cube : @swaption_cube.SabrSwaptionVolatilityCube
  sabr : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  interpolated : @observe.Handle[&@swaption.SwaptionVolatilityStructure]
  numerical : Array[&@coupons.CmsCouponPricer]
  analytical : Array[&@coupons.CmsCouponPricer]
}

///|
fn cms_vol_handle(
  vol : &@swaption.SwaptionVolatilityStructure,
) -> @observe.Handle[&@swaption.SwaptionVolatilityStructure] raise @base.QlError {
  let handle = @observe.Handle::new(v => @observe.Observable::node(v))
  handle.link_to(Some(vol))
  handle
}

///|
fn cms_years(years : Int32) -> @time.Period {
  @time.Period::new(years, Years)
}

///|
fn cms_fixture(
  model? : &@swaption_cube.XabrModelTraits,
) -> CmsFixture raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let today = calendar.adjust(@time.Date::todays_date())
  @observe.Settings::set(evaluation_date=Some(today))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)))
  let atm_values = @linear_algebra.Matrix::from_rows(
    [
      [0.1300, 0.1560, 0.1390, 0.1220],
      [0.1440, 0.1580, 0.1460, 0.1260],
      [0.1600, 0.1590, 0.1470, 0.1290],
      [0.1640, 0.1470, 0.1370, 0.1220],
      [0.1400, 0.1300, 0.1250, 0.1100],
      [0.1130, 0.1090, 0.1070, 0.0930],
    ][:],
  )
  let atm = cms_vol_handle(
    @swaption.SwaptionVolatilityMatrix::with_settlement_days(
      calendar,
      Following,
      [
        @time.Period::new(1, Months),
        @time.Period::new(6, Months),
        cms_years(1),
        cms_years(5),
        cms_years(10),
        cms_years(30),
      ],
      [1, 5, 10, 30].map(cms_years),
      atm_values,
      day_counter,
    ),
  )
  let option_tenors = [1, 10, 30].map(cms_years)
  let swap_tenors = [2, 10, 30].map(cms_years)
  let strikes = [-0.020, -0.005, 0.000, 0.005, 0.020]
  let spreads = [
    [0.0599, 0.0049, 0.0000, -0.0001, 0.0127],
    [0.0729, 0.0086, 0.0000, -0.0024, 0.0098],
    [0.0738, 0.0102, 0.0000, -0.0039, 0.0065],
    [0.0465, 0.0063, 0.0000, -0.0032, -0.0010],
    [0.0558, 0.0084, 0.0000, -0.0050, -0.0057],
    [0.0576, 0.0083, 0.0000, -0.0043, -0.0014],
    [0.0437, 0.0059, 0.0000, -0.0030, -0.0006],
    [0.0533, 0.0078, 0.0000, -0.0045, -0.0046],
    [0.0545, 0.0079, 0.0000, -0.0042, -0.0020],
  ].map(row => row.map(@quotes.make_quote_handle))
  let ibor = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
  let long = @swap_indexes.EuriborSwapIsdaFixA::new(
    cms_years(10),
    forwarding=curve,
  )
  let short = @swap_indexes.EuriborSwapIsdaFixA::new(
    cms_years(2),
    forwarding=curve,
  )
  let interpolated_cube = @swaption_cube.InterpolatedSwaptionVolatilityCube::new(
    atm, option_tenors, swap_tenors, strikes, spreads, long, short, false,
  )
  @curvebase.TermStructure::enable_extrapolation(interpolated_cube)
  let guess = Array::makei(9, _ => {
    [0.2, 0.5, 0.4, 0.0].map(@quotes.make_quote_handle)
  })
  let sabr_cube = @swaption_cube.SabrSwaptionVolatilityCube::new(
    atm,
    option_tenors,
    swap_tenors,
    strikes,
    spreads,
    long,
    short,
    false,
    guess,
    [false, true, false, false],
    false,
    model?,
  )
  @curvebase.TermStructure::enable_extrapolation(sabr_cube)
  let models : Array[@cms_pricers.YieldCurveModel] = [
    Standard,
    ExactYield,
    ParallelShifts,
    NonParallelShifts,
    NonParallelShifts,
  ]
  let zero = @quotes.make_quote_handle(0.0)
  let numerical : Array[&@coupons.CmsCouponPricer] = []
  let analytical : Array[&@coupons.CmsCouponPricer] = []
  for i, model in models {
    if i == models.length() - 1 {
      numerical.push(@cms_pricers.LinearTsrPricer::new(atm, zero))
    } else {
      numerical.push(@cms_pricers.NumericHaganPricer::new(atm, model, zero))
    }
    analytical.push(@cms_pricers.AnalyticHaganPricer::new(atm, model, zero))
  }
  {
    curve,
    ibor,
    atm,
    sabr_cube,
    sabr: cms_vol_handle(sabr_cube),
    interpolated: cms_vol_handle(interpolated_cube),
    numerical,
    analytical,
  }
}

///|
fn CmsFixture::unadjusted_index(
  self : Self,
) -> @coupons.SwapIndexBase raise @base.QlError {
  @coupons.SwapIndexBase::new(
    "EuriborSwapIsdaFixA",
    cms_years(10),
    @indexes.InterestRateIndex::fixing_days(self.ibor),
    @indexes.InterestRateIndex::currency(self.ibor),
    @indexes.InterestRateIndex::fixing_calendar(self.ibor),
    cms_years(1),
    Unadjusted,
    @indexes.InterestRateIndex::day_counter(self.ibor),
    self.ibor,
  )
}

///|
fn CmsFixture::coupon(
  self : Self,
  index : &@coupons.SwapIndex,
  start : @time.Date,
  payment : @time.Date,
  cap? : Double,
  floor? : Double,
) -> @coupons.CappedFlooredCouponBase raise @base.QlError {
  let underlying = @coupons.CmsCouponBase::new(
    payment,
    1.0,
    start,
    payment,
    @indexes.InterestRateIndex::fixing_days(index),
    index,
    gearing=1.0,
    spread=0.0,
    reference_period_start=start,
    reference_period_end=payment,
    day_counter=@indexes.InterestRateIndex::day_counter(self.ibor),
  )
  @coupons.CappedFlooredCouponBase::new(underlying, cap?, floor?)
}

///|
test "cms.cpp::testFairRate" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let start = @curvebase.TermStructure::reference_date(fixture.curve.get()).add_period(
      cms_years(20),
    )
    let payment = start.add_period(cms_years(1))
    let coupon = fixture.coupon(fixture.unadjusted_index(), start, payment)
    for i, numerical in fixture.numerical {
      numerical.setSwaptionVolatility(fixture.atm)
      @coupons.FloatingRateCoupon::setPricer(coupon, numerical)
      let rate_num = @coupons.FloatingRateCoupon::rate(coupon)
      let analytical = fixture.analytical[i]
      analytical.setSwaptionVolatility(fixture.atm)
      @coupons.FloatingRateCoupon::setPricer(coupon, analytical)
      let rate_an = @coupons.FloatingRateCoupon::rate(coupon)
      @testkit.assert_golden(rate_an, rate_num, atol=2.0e-4, rtol=0.0)
    }
  })
}

///|
test "cms.cpp::testCmsSwap" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let index = fixture.unadjusted_index()
    let swaps = [1, 5, 6, 10].map(years => {
      @builders.MakeCms::new(cms_years(years), index, ibor_index=fixture.ibor)
      .with_ibor_spread(0.0)
      .with_forward_start(@time.Period::new(10, Days))
      .build()
    })
    for i, numerical in fixture.numerical {
      let analytical = fixture.analytical[i]
      numerical.setSwaptionVolatility(fixture.atm)
      analytical.setSwaptionVolatility(fixture.atm)
      for swap in swaps {
        let leg = @swapbase.Swap::leg(swap, 0)
        @coupons.setCouponPricer(leg, numerical)
        let price_num = @valuation.Instrument::npv(swap)
        @coupons.setCouponPricer(leg, analytical)
        let price_an = @valuation.Instrument::npv(swap)
        @testkit.assert_golden(price_num, price_an, atol=2.0e-4, rtol=0.0)
      }
    }
  })
}

///|
test "cms.cpp::testParity" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let index = @swap_indexes.EuriborSwapIsdaFixA::new(
      cms_years(10),
      forwarding=fixture.curve,
    )
    let curve = fixture.curve.get()
    let start = @curvebase.TermStructure::reference_date(curve).add_period(
      cms_years(20),
    )
    let payment = start.add_period(cms_years(1))
    let discount = curve.discount(payment)
    let swaplet = fixture.coupon(index, start, payment)
    for strike = 0.02; strike < 0.12; strike = strike + 0.05 {
      let caplet = fixture.coupon(index, start, payment, cap=strike)
      let floorlet = fixture.coupon(index, start, payment, floor=strike)
      for vol in [fixture.atm, fixture.sabr, fixture.interpolated] {
        for j, numerical in fixture.numerical {
          let analytical = fixture.analytical[j]
          numerical.setSwaptionVolatility(vol)
          analytical.setSwaptionVolatility(vol)
          for k, pricer in [numerical, analytical] {
            @coupons.FloatingRateCoupon::setPricer(swaplet, pricer)
            @coupons.FloatingRateCoupon::setPricer(caplet, pricer)
            @coupons.FloatingRateCoupon::setPricer(floorlet, pricer)
            let swaplet_price = @coupons.FloatingRateCoupon::price(
                swaplet,
                fixture.curve,
              ) +
              1.0 * @core.Coupon::accrual_period(swaplet) * strike * discount
            let caplet_price = @coupons.FloatingRateCoupon::price(
              caplet,
              fixture.curve,
            )
            let floorlet_price = @coupons.FloatingRateCoupon::price(
              floorlet,
              fixture.curve,
            )
            let tolerance = if k == 0 && j == fixture.numerical.length() - 1 {
              1.0e-7
            } else {
              2.0e-5
            }
            @testkit.assert_golden(
              caplet_price + floorlet_price,
              swaplet_price,
              atol=tolerance,
              rtol=0.0,
            )
          }
        }
      }
    }
  })
}

///|
fn CmsFixture::market(
  self : Self,
) -> @swaption_calibration.CmsMarket raise @base.QlError {
  let tenor = @swaption.SwaptionVolatilityDiscrete::swap_tenors(self.sabr_cube)[0]
  @swaption_calibration.CmsMarket::new(
    [1, 5, 10, 20].map(cms_years),
    [@swap_indexes.EuriborSwapIsdaFixA::new(tenor, forwarding=self.curve)],
    self.ibor,
    [[0.01, 0.011], [0.012, 0.013], [0.014, 0.015], [0.016, 0.017]].map(row => {
      row.map(@quotes.make_quote_handle)
    }),
    [self.analytical[0]],
    self.curve,
  )
}

///|
test "cms.cpp::testCmsMarketCalibration" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let market = fixture.market()
    let weights = @linear_algebra.Matrix::new(4, 1, fill=1.0)
    let end = @optimization.EndCriteria::new(20, 10, 1.0e-6, 1.0e-6, 1.0e-6)
    let lm = @optimization.LevenbergMarquardt::new(
      epsfcn=1.0e-8,
      xtol=1.0e-8,
      gtol=1.0e-8,
    )
    let simplex = @optimization.Simplex::new(0.1)
    @testkit.assert_close_percent(
      @swaption_calibration.CmsMarketCalibration::betaTransformDirect(
        @swaption_calibration.CmsMarketCalibration::betaTransformInverse(0.5),
      ),
      0.5,
      1.0e-12,
    )
    assert_eq(
      @swaption_calibration.CmsMarketCalibration::betaTransformDirect(20.0),
      0.000001,
    )
    assert_eq(
      @swaption_calibration.CmsMarketCalibration::betaTransformDirect(-20.0),
      0.000001,
    )
    @testkit.assert_close_percent(
      @swaption_calibration.CmsMarketCalibration::reversionTransformDirect(
        @swaption_calibration.CmsMarketCalibration::reversionTransformInverse(
          0.01,
        ),
      ),
      0.01,
      1.0e-12,
    )
    let guess = @linear_algebra.QlArray::from_iter([0.5, 0.01].iter())
    for
      calibration_type in [
        @swaption_calibration.OnSpread,
        OnPrice,
        OnForwardCmsPrice,
      ] {
      let calibration = @swaption_calibration.CmsMarketCalibration::new(
        fixture.sabr,
        market,
        weights,
        calibration_type,
      )
      let result = calibration.compute(end, lm, guess, false)
      assert_eq(result.length(), 2)
      assert_true(result[0] > 0.0 && result[0] < 1.0)
      assert_true(result[1] >= 0.0)
      assert_true(calibration.error().is_finite())
      assert_true(calibration.error() < 1.0)
    }
    let fixed = @swaption_calibration.CmsMarketCalibration::new(
      fixture.sabr,
      market,
      weights,
      OnSpread,
    )
    let fixed_result = fixed.compute(end, lm, guess, true)
    assert_eq(fixed_result.length(), 2)
    assert_eq(fixed_result[1], guess[1])
    let matrix_guess = @linear_algebra.Matrix::new(4, 1, fill=0.5)
    let matrix = fixed.compute_matrix(
      end,
      lm,
      matrix_guess,
      true,
      mean_reversion_guess=0.01,
    )
    assert_eq(matrix.rows(), 4)
    assert_eq(matrix.columns(), 2)
    assert_eq(matrix[(0, 1)], 0.01)
    let free_matrix = fixed.compute_matrix(
      end,
      simplex,
      matrix_guess,
      false,
      mean_reversion_guess=0.01,
    )
    assert_eq(free_matrix.rows(), 4)
    assert_eq(free_matrix.columns(), 2)
    let parametric_guess = @linear_algebra.Matrix::new(3, 1, fill=0.5)
    parametric_guess[(2, 0)] = 0.1
    let parametric = fixed.computeParametric(
      end,
      lm,
      parametric_guess,
      true,
      mean_reversion_guess=0.01,
    )
    assert_eq(parametric.rows(), 3)
    assert_eq(parametric.columns(), 2)
    assert_eq(parametric[(0, 1)], 0.01)
    let free_parametric = fixed.computeParametric(
      end,
      lm,
      parametric_guess,
      false,
      mean_reversion_guess=0.01,
    )
    assert_eq(free_parametric.rows(), 3)
    assert_eq(free_parametric.columns(), 2)
    assert_true(free_parametric[(0, 1)] >= 0.0)
    let bad_rows = @linear_algebra.Matrix::new(2, 1, fill=1.0)
    let bad_columns = @linear_algebra.Matrix::new(1, 2, fill=1.0)
    let bad_weights_rows = Ok(
      @swaption_calibration.CmsMarketCalibration::new(
        fixture.sabr,
        market,
        bad_rows,
        OnSpread,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(bad_weights_rows is Err(@base.QlError::Requirement(_)))
    let bad_weights_columns = Ok(
      @swaption_calibration.CmsMarketCalibration::new(
        fixture.sabr,
        market,
        bad_columns,
        OnSpread,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(bad_weights_columns is Err(@base.QlError::Requirement(_)))
    let short_guess = @linear_algebra.QlArray::new(1, fill=0.5)
    let bad_vector = Ok(fixed.compute(end, lm, short_guess, false)) catch {
      error => Err(error)
    }
    assert_true(bad_vector is Err(@base.QlError::Requirement(_)))
    let long_guess = @linear_algebra.Matrix::new(5, 1, fill=0.5)
    let bad_matrix = Ok(
      fixed.compute_matrix(end, lm, long_guess, true, mean_reversion_guess=0.01),
    ) catch {
      error => Err(error)
    }
    assert_true(bad_matrix is Err(@base.QlError::Requirement(_)))
    let short_matrix = @linear_algebra.Matrix::new(2, 1, fill=0.5)
    let bad_parametric = Ok(
      fixed.computeParametric(
        end,
        lm,
        short_matrix,
        true,
        mean_reversion_guess=0.01,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(bad_parametric is Err(@base.QlError::Requirement(_)))
  })
}

///|
test "cms.cpp::testSabrCubeRecalibrationInitializesLazily" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let cube = @swaption_cube.as_sabr_swaption_volatility_cube(
      fixture.sabr.get(),
    ).unwrap()
    let options = @swaption.SwaptionVolatilityDiscrete::option_tenors(cube)
    let tenor = @swaption.SwaptionVolatilityDiscrete::swap_tenors(cube)[0]
    cube.recalibration_with_betas(Array::make(options.length(), 0.5), tenor)
  })
}

///|
test "SABR conversion follows the volatility handle" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let other = cms_fixture(
      model=@swaption_cube.SwaptionVolCubeSabrModel::new(),
    )
    let custom = cms_fixture(model=CustomXabrModel(()))
    let sabr = fixture.sabr.get()
    let cube = @swaption_cube.as_sabr_swaption_volatility_cube(sabr).unwrap()
    assert_true(physical_equal(cube, fixture.sabr_cube))
    assert_true(
      @swaption_cube.as_sabr_swaption_volatility_cube(fixture.atm.get()) is None,
    )
    fixture.sabr.link_to(Some(fixture.interpolated.get()))
    assert_true(
      @swaption_cube.as_sabr_swaption_volatility_cube(fixture.sabr.get())
      is None,
    )
    fixture.sabr.link_to(Some(other.sabr.get()))
    let second = @swaption_cube.as_sabr_swaption_volatility_cube(
      fixture.sabr.get(),
    ).unwrap()
    assert_true(physical_equal(second, other.sabr_cube))
    assert_false(physical_equal(cube, second))
    fixture.sabr.link_to(Some(custom.sabr.get()))
    assert_true(
      @swaption_cube.as_sabr_swaption_volatility_cube(fixture.sabr.get())
      is None,
    )
    fixture.sabr.link_to(Some(sabr))
    let recovered = @swaption_cube.as_sabr_swaption_volatility_cube(
      fixture.sabr.get(),
    ).unwrap()
    assert_true(physical_equal(cube, recovered))
  })
}

///|
// Delegate pricing so that this distinct four-parameter model can be calibrated.
priv struct CustomXabrModel(Unit)

///|
impl @swaption_cube.XabrModelTraits for CustomXabrModel with fn create_interpolation(
  _,
  strikes,
  vols,
  time,
  forward,
  parameters,
  fixed,
  settings,
) raise @base.QlError {
  @swaption_cube.XabrModelTraits::create_interpolation(
    @swaption_cube.SwaptionVolCubeSabrModel::new(),
    strikes,
    vols,
    time,
    forward,
    parameters,
    fixed,
    settings,
  )
}

///|
impl @swaption_cube.XabrModelTraits for CustomXabrModel with fn create_smile_section(
  _,
  time,
  forward,
  parameters,
  shift,
  volatility_type,
) raise @base.QlError {
  @swaption_cube.XabrModelTraits::create_smile_section(
    @swaption_cube.SwaptionVolCubeSabrModel::new(),
    time,
    forward,
    parameters,
    shift,
    volatility_type,
  )
}

///|
priv struct RelinkingCmsOptimizer(() -> Unit)

///|
impl @optimization.OptimizationMethod for RelinkingCmsOptimizer with fn minimize(
  self,
  problem,
  _,
) raise {
  let _ = problem.value(problem.current_value())
  (self.0)()
  StationaryPoint
}

///|
test "CMS calibration rejects a custom XABR model during repricing and result collection" {
  @observe.with_saved_settings(() => {
    let fixture = cms_fixture()
    let custom = cms_fixture(model=CustomXabrModel(()))
    let market = fixture.market()
    let weights = @linear_algebra.Matrix::new(4, 1, fill=1.0)
    let end = @optimization.EndCriteria::new(20, 10, 1.0e-6, 1.0e-6, 1.0e-6)
    let vector_guess = @linear_algebra.QlArray::from_iter([0.5, 0.01].iter())
    let matrix_guess = @linear_algebra.Matrix::new(4, 1, fill=0.5)
    let parametric_guess = @linear_algebra.Matrix::new(3, 1, fill=0.5)
    parametric_guess[(2, 0)] = 0.1
    for relink_after_evaluation in [false, true] {
      for entry_point in ["compute", "compute_matrix", "computeParametric"] {
        let input = if relink_after_evaluation {
          fixture.sabr
        } else {
          custom.sabr
        }
        let calibration = @swaption_calibration.CmsMarketCalibration::new(
          input,
          market,
          weights,
          OnSpread,
        )
        let evaluated = Ref(false)
        let optimizer = RelinkingCmsOptimizer(() => {
          evaluated.val = true
          if relink_after_evaluation {
            // The objective retains the original handle. Result collection uses this replacement.
            calibration.vol_cube_ = custom.sabr
          }
        })
        let result = Ok(
          match entry_point {
            "compute" => {
              let _ = calibration.compute(end, optimizer, vector_guess, true)
            }
            "compute_matrix" => {
              let _ = calibration.compute_matrix(
                end,
                optimizer,
                matrix_guess,
                true,
                mean_reversion_guess=0.01,
              )
            }
            _ => {
              let _ = calibration.computeParametric(
                end,
                optimizer,
                parametric_guess,
                true,
                mean_reversion_guess=0.01,
              )
            }
          },
        ) catch {
          error => Err(error)
        }
        assert_true(
          result
          is Err(
            @base.QlError::Failure(
              "CMS calibration requires a SABR swaption volatility cube",
            ),
          ),
          msg=entry_point,
        )
        assert_eq(evaluated.val, relink_after_evaluation, msg=entry_point)
        assert_eq(
          calibration.error().is_finite() && !@base.is_null(calibration.error()),
          relink_after_evaluation,
          msg=entry_point,
        )
        assert_true(
          calibration.sparse_sabr_parameters_.is_empty(),
          msg=entry_point,
        )
      }
    }
  })
}
