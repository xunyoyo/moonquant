///|
fn asian_test_market(
  today : @time.Date,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend.link_to(Some(@yield.FlatForward::with_rate(today, 0.02, dc)))
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  volatility.link_to(
    Some(@equityfx.BlackConstantVol::new(today, @time.Calendar::new(), 0.2, dc)),
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.make_quote_handle(100.0),
    dividend,
    risk_free,
    volatility,
  )
}

///|
test "continuous Asian engines price via their option bindings" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let geometric = @options.ContinuousAveragingAsianOption::new(
      @instruments.Geometric,
      payoff,
      exercise,
    )
    geometric.set_pricing_engine(
      @asian.AnalyticContinuousGeometricAveragePriceAsianEngine::new(process),
    )
    let geo_price = @valuation.Instrument::npv(geometric)
    assert_true(geo_price > 0.0)
    let arithmetic = @options.ContinuousAveragingAsianOption::new_with_start_date(
      @instruments.Arithmetic,
      today,
      payoff,
      exercise,
    )
    let levy = @asian.ContinuousArithmeticAsianLevyEngine::new(
      process,
      @observe.Handle::new(quote => @observe.Observable::node(quote)),
    )
    arithmetic.set_pricing_engine(levy)
    assert_true(@valuation.Instrument::npv(arithmetic) > geo_price)
    let seasoned = @options.ContinuousAveragingAsianOption::new_with_start_date(
      @instruments.Arithmetic,
      today.sub_days(30),
      payoff,
      exercise,
    )
    seasoned.set_pricing_engine(levy)
    let result = Ok(@valuation.Instrument::npv(seasoned)) catch {
      error => Err(error)
    }
    guard result is Err(@base.QlError::Requirement(message)) else {
      fail("expected a missing current average error")
    }
    assert_eq(message, "current average required for seasoned option")
  })
}

///|
test "discrete geometric price discounts a fully fixed payoff" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let expiry = today.add_days(365)
    let option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Geometric,
      12100.0,
      2,
      [],
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(
      @asian.AnalyticDiscreteGeometricAveragePriceAsianEngine::new(process),
    )
    let discount = process.risk_free_rate().get().discount(expiry)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      10.0 * discount,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_eq(option.option.delta(), 0.0)
  })
}

///|
test "discrete geometric strike satisfies call put parity for one fixing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let expiry = today.add_days(365)
    let first_fixing = today.add_days(180)
    let price = fn(option_type) raise {
      let option = @options.DiscreteAveragingAsianOption::new(
        @instruments.Geometric,
        1.0,
        0,
        [first_fixing],
        @instruments.PlainVanillaPayoff::new(option_type, 100.0),
        @valuation.EuropeanExercise::new(expiry),
      )
      option.set_pricing_engine(
        @asian.AnalyticDiscreteGeometricAverageStrikeAsianEngine::new(process),
      )
      @valuation.Instrument::npv(option)
    }
    let residual = 185.0 / 365.0
    let parity = 100.0 *
      (@math.exp(-0.02 * residual) - @math.exp(-0.05 * residual))
    @testkit.assert_golden(
      price(@valuation.Call) - price(@valuation.Put),
      parity,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "Turnbull Wakeman uses the guaranteed exercise branch for a fully accrued call" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let expiry = today.add_days(365)
    let option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      220.0,
      2,
      [],
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(@asian.TurnbullWakemanAsianEngine::new(process))
    let discount = process.risk_free_rate().get().discount(expiry)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      10.0 * discount,
      atol=1.0e-12,
      rtol=0.0,
    )
    assert_eq(option.option.gamma(), 0.0)
    guard @valuation.Instrument::result(option, "effective_strike")
      is @valuation.Real(-10.0) else {
      fail("incorrect effective strike")
    }
  })
}

///|
test "finite differences with one expiry fixing recover the vanilla price" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = asian_test_market(today)
    let expiry = today.add_days(365)
    let option = @options.DiscreteAveragingAsianOption::new(
      @instruments.Arithmetic,
      0.0,
      0,
      [expiry],
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(@asian.FdBlackScholesAsianEngine::new(process))
    let discount = process.risk_free_rate().get().discount(expiry)
    let forward = 100.0 *
      process.dividend_yield().get().discount(expiry) /
      discount
    let vanilla = @formulas.black_formula(
      @valuation.Call,
      100.0,
      forward,
      0.2,
      discount~,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      vanilla,
      atol=0.1,
      rtol=0.0,
    )
  })
}
