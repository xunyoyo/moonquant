// Ported from QuantLib v1.44 test-suite/shortratemodels.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2006 Chiara Fornarola
// Copyright (C) 2005 StatPro Italia srl
// Copyright (C) 2013 Peter Caspers

///|
fn model_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
test "swaption helper model value binds a G2 engine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 6, 16)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = model_curve_handle(
      @yield.FlatForward::with_rate(today, 0.03, day_counter),
    )
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let helper = @calibrationhelpers.SwaptionHelper::new(
      @time.Period::new(1, @time.Years),
      @time.Period::new(5, @time.Years),
      @quotes.make_quote_handle(0.20),
      index,
      @time.Period::new(1, @time.Years),
      day_counter,
      @daycounters.Actual360::new().to_day_counter(),
      curve,
    )
    let model = @twofactormodels.G2::new(curve)
    let engine = @swaption_models.G2SwaptionEngine::new(model, 5.0, 32)
    let swaption = helper.swaption()
    let reference = @rates_options.Swaption::new(
      swaption.underlying(),
      swaption.exercise(),
    )
    reference.set_pricing_engine(engine)
    let expected = @valuation.Instrument::npv(reference)
    assert_true(expected > 0.0)
    @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
    assert_eq(helper.model_value(), expected)
  })
}

///|
fn check_cached_hull_white(
  at_par : (Double, Double),
  indexed : (Double, Double),
  tolerance : Double,
  zero_fixing_days~ : Bool = false,
  fixed_reversion~ : Bool = false,
) -> Unit raise {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2002, 2, 15)
    let settlement = @time.Date::new(2002, 2, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = model_curve_handle(
      @yield.FlatForward::with_rate(
        settlement,
        0.04875825,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    )
    let euribor = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let index = if zero_fixing_days {
      @indexes.IborIndex::new(
        @indexes.InterestRateIndex::family_name(euribor),
        @indexes.InterestRateIndex::tenor(euribor),
        0,
        @indexes.InterestRateIndex::currency(euribor),
        @indexes.InterestRateIndex::fixing_calendar(euribor),
        euribor.business_day_convention(),
        euribor.end_of_month(),
        @indexes.InterestRateIndex::day_counter(euribor),
        forwarding=curve,
      )
    } else {
      euribor
    }
    let saved_at_par = @coupons.usingAtParCoupons()
    defer (if saved_at_par {
      @coupons.createAtParCoupons()
    } else {
      @coupons.createIndexedCoupons()
    })
    for use_at_par in [true, false] {
      let (cached_a, cached_sigma) = if use_at_par {
        @coupons.createAtParCoupons()
        at_par
      } else {
        @coupons.createIndexedCoupons()
        indexed
      }
      let model = if fixed_reversion {
        @onefactor.HullWhite::new(curve, a=0.05, sigma=0.01)
      } else {
        @onefactor.HullWhite::new(curve)
      }
      let engine = @swaption_models.JamshidianSwaptionEngine::new(model)
      let helpers : Array[&@models.CalibrationHelper] = []
      for
        row in [
          (1, 5, 0.1148),
          (2, 4, 0.1108),
          (3, 3, 0.1070),
          (4, 2, 0.1021),
          (5, 1, 0.1000),
        ] {
        let (start, length, volatility) = row
        let helper = @calibrationhelpers.SwaptionHelper::new(
          @time.Period::new(start, @time.Years),
          @time.Period::new(length, @time.Years),
          @quotes.make_quote_handle(volatility),
          index,
          @time.Period::new(1, @time.Years),
          @daycounters.Thirty360::new(
            @daycounters.Thirty360Convention::BondBasis,
          ).to_day_counter(),
          @daycounters.Actual360::new().to_day_counter(),
          curve,
        )
        @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
        helpers.push(helper)
      }
      let calibrated : &@models.CalibratedModel = model
      if fixed_reversion {
        calibrated.calibrate(
          helpers,
          @optimization.LevenbergMarquardt::new(),
          @optimization.EndCriteria::new(1000, 500, 1.0e-8, 1.0e-8, 1.0e-8),
          fix_parameters=@onefactor.HullWhite::fixed_reversion(),
        )
      } else {
        calibrated.calibrate(
          helpers,
          @optimization.LevenbergMarquardt::new(
            epsfcn=1.0e-8,
            xtol=1.0e-8,
            gtol=1.0e-8,
          ),
          @optimization.EndCriteria::new(10000, 100, 1.0e-6, 1.0e-8, 1.0e-8),
        )
      }
      let end_criteria = calibrated.end_criteria()
      let params = calibrated.params()
      let objective = calibrated.value(params, helpers)
      let expected_objective = calibrated.value(
        @linear_algebra.QlArray::from_buffer([cached_a, cached_sigma]),
        helpers,
      )
      try {
        @testkit.assert_golden(params[0], cached_a, atol=tolerance, rtol=0.0)
        @testkit.assert_golden(
          params[1],
          cached_sigma,
          atol=tolerance,
          rtol=0.0,
        )
      } catch {
        error =>
          fail(
            "at-par=\{use_at_par}, a=\{params[0]}, sigma=\{params[1]}, f=\{objective}, cached f=\{expected_objective}, end criteria=\{end_criteria}: \{error}",
          )
      }
    }
  })
}

///|
test "shortratemodels.cpp::testCachedHullWhite" {
  check_cached_hull_white(
    (0.0464041, 0.00579912),
    (0.0463679, 0.00579831),
    1.3e-5,
  )
}

///|
test "shortratemodels.cpp::testCachedHullWhiteFixedReversion" {
  check_cached_hull_white(
    (0.05, 0.00585858),
    (0.05, 0.00585835),
    1.0e-5,
    fixed_reversion=true,
  )
}

///|
test "shortratemodels.cpp::testCachedHullWhite2" {
  check_cached_hull_white(
    (0.0482063, 0.00582687),
    (0.0481608, 0.00582493),
    1.0e-5,
    zero_fixing_days=true,
  )
}
