///|
fn discrete_asian_heston_test_engine(
  today : @time.Date,
) -> @asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine raise @base.QlError {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free_curve = @yield.FlatForward::with_rate(today, 0.05, dc)
  let dividend_curve = @yield.FlatForward::with_rate(today, 0.02, dc)
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(risk_free_curve))
  dividend.link_to(Some(dividend_curve))
  let process = @heston.HestonProcess::new(
    risk_free,
    dividend,
    @quotes.make_quote_handle(100.0),
    0.04,
    1.5,
    0.04,
    0.3,
    -0.7,
  )
  @asian.AnalyticDiscreteGeometricAveragePriceAsianHestonEngine::new(process)
}

///|
test "one fixing at expiry gives European put-call parity under Heston" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(365)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let engine = discrete_asian_heston_test_engine(today)
    let price = fn(option_type) raise {
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, 100.0)
      let option = @options.DiscreteAveragingAsianOption::new(
        @instruments.Geometric,
        1.0,
        0,
        [expiry],
        payoff,
        exercise,
      )
      option.set_pricing_engine(engine)
      @valuation.Instrument::npv(option)
    }
    let call = price(@valuation.Call)
    let put = price(@valuation.Put)
    assert_true(call > 0.0 && put > 0.0)
    let parity = 100.0 * (@math.exp(-0.02) - @math.exp(-0.05))
    assert_true((call - put - parity).abs() < 1.0e-10)
  })
}

///|
test "seasoned Heston Asian includes past fixings only for geometric averaging" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(365)
    let engine = discrete_asian_heston_test_engine(today)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 105.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let fixing_dates = [expiry, today.add_days(146)]
    let price = fn(average_type, running_accumulator, past_fixings) raise {
      let option = @options.DiscreteAveragingAsianOption::new(
        average_type, running_accumulator, past_fixings, fixing_dates, payoff, exercise,
      )
      option.set_pricing_engine(engine)
      ignore(@valuation.Instrument::npv(option))
      option
    }
    let seasoned = price(@instruments.Geometric, 125.0, 1)
    guard @valuation.Instrument::result(seasoned, "fixingTimes")
      is @valuation.Vector(times) &&
      @valuation.Instrument::result(seasoned, "tauK")
      is @valuation.Vector(tau_k) &&
      @valuation.Instrument::result(seasoned, "prefactor")
      is @valuation.Real(prefactor) &&
      @valuation.Instrument::result(seasoned, "adjustedStrike")
      is @valuation.Real(adjusted) else {
      fail("missing seasoned Asian results")
    }
    assert_eq(times, [-1.0, 0.4, 1.0])
    assert_eq(tau_k, [-1.0, 0.0, 0.4, 1.0, 1.0])
    assert_true((prefactor - 5.0).abs() < 1.0e-12)
    assert_true((adjusted - 21.0).abs() < 1.0e-12)
    // Phi(0, 1) is the expected terminal spot even with a seasoned schedule.
    let terminal_moment = engine.phi(
      @complex.Complex::new(0.0),
      @complex.Complex::new(1.0),
      0.0,
      1.0,
      1,
      times[:],
      tau_k[:],
    )
    assert_true(
      (terminal_moment.real() - 100.0 * @math.exp(0.03)).abs() < 1.0e-10,
    )
    assert_eq(terminal_moment.imag(), 0.0)
    let unseasoned = price(@instruments.Geometric, 1.0, 0)
    let control = price(@instruments.Arithmetic, 125.0, 1)
    assert_eq(
      @valuation.Instrument::npv(control),
      @valuation.Instrument::npv(unseasoned),
    )
    guard @valuation.Instrument::result(control, "kStar")
      is @valuation.Real(k_star) else {
      fail("missing control variate fixing count")
    }
    assert_eq(k_star, 0.0)
  })
}
