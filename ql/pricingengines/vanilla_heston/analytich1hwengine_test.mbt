///|
test "AnalyticH1HWEngine exposes inherited Heston methods" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.FlatForward::with_rate(today, 0.05, day_counter)
    let term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    term_structure.link_to(Some(curve))
    let hull_white_model = @onefactormodels.HullWhite::new(
      term_structure,
      a=0.05,
      sigma=0.01,
    )
    let engine = AnalyticH1HWEngine::new(
      analytic_heston_test_model(),
      hull_white_model,
      0.0,
      integration_order=16,
    )
    let zero = @complex.Complex::new(0.0)
    assert_eq(engine.number_of_evaluations(), 0)
    assert_true((engine.chf(zero, 1.0).real() - 1.0).abs() < 1.0e-12)
    assert_true(engine.ln_chf(zero, 1.0).abs() < 1.0e-12)
    assert_true(
      AnalyticH1HWEngine::optimal_control_variate(
        1.0, 0.04, 1.5, 0.04, 0.3, -0.7,
      ) ==
      AnalyticHestonEngine::optimal_control_variate(
        1.0, 0.04, 1.5, 0.04, 0.3, -0.7,
      ),
    )

    let call = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let time_value = engine.price_vanilla_payoff(call, 1.0)
    let date_value = engine.price_vanilla_payoff_at_date(
      call,
      today.add_days(365),
    )
    assert_true(time_value > 0.0)
    assert_true(date_value > 0.0)
    assert_true(engine.operator(100.0) > 0.0)
    assert_true(engine.number_of_evaluations() > 0)
  })
}

///|
test "AnalyticH1HWEngine tolerance constructor rejects negative rho_sr" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = @yield.FlatForward::with_rate(today, 0.05, day_counter)
    let term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    term_structure.link_to(Some(curve))
    let hull_white_model = @onefactormodels.HullWhite::new(
      term_structure,
      a=0.05,
      sigma=0.01,
    )
    let result = Some(
      AnalyticH1HWEngine::with_tolerance(
        analytic_heston_test_model(),
        hull_white_model,
        -0.1,
        1.0e-6,
        100,
      ),
    ) catch {
      _ => None
    }
    assert_true(result is None)
  })
}
