///|
fn model_test_curve(
  today : @time.Date,
  rate~ : Double = 0.03,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  curve.link_to(
    Some(
      @yield.FlatForward::with_rate(
        today,
        rate,
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
  )
  curve
}

///|
fn set_model_test_arguments(
  arguments : @capfloor.CapFloorArguments,
  today : @time.Date,
  type_~ : @capfloor.CapFloorType = @capfloor.Cap,
  fixing_days~ : Int32 = 180,
  start_days~ : Int32 = 182,
  end_days~ : Int32 = 365,
) -> Unit raise @base.QlError {
  arguments.type_ = Some(type_)
  arguments.fixing_dates = [today.add_days(fixing_days)]
  arguments.start_dates = [today.add_days(start_days)]
  arguments.end_dates = [today.add_days(end_days)]
  arguments.accrual_times = [0.5]
  arguments.cap_rates = [0.02]
  arguments.floor_rates = [0.04]
  arguments.forwards = [0.03]
  arguments.gearings = [1.5]
  arguments.spreads = [0.0]
  arguments.nominals = [1000.0]
  arguments.indexes = [None]
}

///|
test "affine model curve capability dispatches through the affine trait" {
  let today = @time.Date::new(2026, 1, 1)
  let curve = model_test_curve(today)
  let models : Array[&@models.AffineModel] = [
    @onefactor.HullWhite::new(curve),
    @onefactor.ExtendedCoxIngersollRoss::new(curve),
  ]
  for model in models {
    guard @models.AffineModel::as_term_structure_consistent_model(model)
      is Some(consistent) else {
      fail("missing curve capability")
    }
    let actual = @models.TermStructureConsistentModel::term_structure(
      consistent,
    ).get()
    assert_eq(@curvebase.TermStructure::reference_date(actual), today)
    assert_eq(
      @yield.YieldTermStructure::discount_time(actual, 1.0),
      @yield.YieldTermStructure::discount_time(curve.get(), 1.0),
    )
  }
  let independent : Array[&@models.AffineModel] = [
    @onefactor.Vasicek::new(),
    @onefactor.CoxIngersollRoss::new(),
  ]
  for model in independent {
    assert_true(
      @models.AffineModel::as_term_structure_consistent_model(model) is None,
    )
  }
}

///|
test "analytic cap floor prefers model dates and falls back to explicit curve" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = model_test_curve(today)
    let misleading_curve = model_test_curve(today.add_days(500))
    let model = @onefactor.HullWhite::new(curve)
    let engine = @capfloor_models.AnalyticCapFloorEngine::new(
      model,
      term_structure=misleading_curve,
    )
    let core = @capfloor.CapFloorEngine::core(engine)
    set_model_test_arguments(
      core.get_arguments(),
      today,
      fixing_days=-2,
      start_days=0,
    )
    engine.calculate()
    let expected = @models.AffineModel::discount(model, 1.0) *
      1000.0 *
      0.5 *
      1.5 *
      (0.03 - 0.02)
    assert_true((core.get_results().value.unwrap() - expected).abs() < 1.0e-12)
    let independent = @onefactor.Vasicek::new()
    let fallback = @capfloor_models.AnalyticCapFloorEngine::new(
      independent,
      term_structure=curve,
    )
    let fallback_core = @capfloor.CapFloorEngine::core(fallback)
    set_model_test_arguments(
      fallback_core.get_arguments(),
      today,
      fixing_days=-2,
      start_days=0,
    )
    fallback.calculate()
    let expected = @models.AffineModel::discount(independent, 1.0) *
      1000.0 *
      0.5 *
      1.5 *
      (0.03 - 0.02)
    assert_true(
      (fallback_core.get_results().value.unwrap() - expected).abs() < 1.0e-12,
    )
    let missing = @capfloor_models.AnalyticCapFloorEngine::new(independent)
    assert_true(
      (Ok(missing.calculate()) catch { error => Err(error) }) is Err(_),
    )
  })
}

///|
test "analytic cap floor past and future branches preserve collar signs" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = @onefactor.HullWhite::new(model_test_curve(today))
    let engine = @capfloor_models.AnalyticCapFloorEngine::new(model)
    let core = @capfloor.CapFloorEngine::core(engine)
    for fixing_days in [-2, 180] {
      let prices : Array[Double] = []
      for type_ in [@capfloor.Cap, @capfloor.Floor, @capfloor.Collar] {
        set_model_test_arguments(
          core.get_arguments(),
          today,
          type_~,
          fixing_days~,
        )
        engine.calculate()
        let price = core.get_results().value.unwrap()
        let expected = if fixing_days < 0 {
          let payoff = match type_ {
            Cap => 0.03 - 0.02
            Floor => 0.04 - 0.03
            Collar => 0.03 - 0.02 - (0.04 - 0.03)
          }
          @models.AffineModel::discount(model, 1.0) *
          1000.0 *
          0.5 *
          1.5 *
          payoff
        } else {
          let cap_temp = 1.0 + 0.02 * 0.5
          let floor_temp = 1.0 + 0.04 * 0.5
          let cap = 1000.0 *
            1.5 *
            cap_temp *
            @models.AffineModel::discount_bond_option(
              model,
              @valuation.Put,
              1.0 / cap_temp,
              182.0 / 365.0,
              1.0,
            )
          let floor = 1000.0 *
            1.5 *
            floor_temp *
            @models.AffineModel::discount_bond_option(
              model,
              @valuation.Call,
              1.0 / floor_temp,
              182.0 / 365.0,
              1.0,
            )
          match type_ {
            Cap => cap
            Floor => floor
            Collar => cap - floor
          }
        }
        assert_true((price - expected).abs() < 1.0e-12)
        prices.push(price)
      }
      assert_true((prices[2] - (prices[0] - prices[1])).abs() < 1.0e-12)
    }
  })
}

///|
test "analytic reference date payments respect both settings and today override" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let model = @onefactor.HullWhite::new(model_test_curve(today))
    let engine = @capfloor_models.AnalyticCapFloorEngine::new(model)
    let core = @capfloor.CapFloorEngine::core(engine)
    set_model_test_arguments(
      core.get_arguments(),
      today,
      fixing_days=-182,
      start_days=-180,
      end_days=0,
    )
    for evaluation_date in [today, today.add_days(-1)] {
      for include_reference in [false, true] {
        for today_override in [None, Some(false), Some(true)] {
          @observe.Settings::set(
            evaluation_date=Some(evaluation_date),
            include_reference_date_events=include_reference,
            include_todays_cash_flows=today_override,
          )
          engine.calculate()
          let included = if evaluation_date == today {
            today_override.unwrap_or(include_reference)
          } else {
            include_reference
          }
          let expected = if included {
            1000.0 * 0.5 * 1.5 * (0.03 - 0.02)
          } else {
            0.0
          }
          assert_true(
            (core.get_results().value.unwrap() - expected).abs() < 1.0e-12,
          )
        }
      }
    }
  })
}

///|
test "cap instrument binds analytic and Monte Carlo engines" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = model_test_curve(today)
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let coupon = @coupons_swaps.IborCouponBase::new(
      today.add_days(365),
      1000.0,
      today.add_days(182),
      today.add_days(365),
      2,
      index,
    )
    @coupons_swaps.FloatingRateCoupon::setPricer(
      coupon,
      @coupons_swaps.BlackIborCouponPricer::new(),
    )
    let cap = @capfloor.Cap::new([coupon], [0.02])
    let model = @onefactor.HullWhite::new(curve)
    cap.set_pricing_engine(@capfloor_models.AnalyticCapFloorEngine::new(model))
    assert_true(@valuation.Instrument::npv(cap) > 0.0)
    let mc = @capfloor_models.MakeMCHullWhiteCapFloorEngine::new(model)
      .withSeed(42UL)
      .withSamples(32)
      .build()
    cap.set_pricing_engine(mc)
    assert_true(@valuation.Instrument::npv(cap) > 0.0)
    assert_true(@valuation.Instrument::error_estimate(cap) > 0.0)
  })
}
