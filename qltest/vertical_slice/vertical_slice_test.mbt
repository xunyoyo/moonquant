///|
#derive(FromJson)
struct Fixture {
  quantlib_version : String
  evaluation_date : Int32
  expiry : Int32
  spot : Double
  strike : Double
  initial_rate : Double
  updated_rate : Double
  dividend_rate : Double
  volatility : Double
  initial_price : Double
  updated_price : Double
  atol : Double
  rtol : Double
}

///|
test "market update reprices only the affected branch" {
  @testkit.with_saved_settings(fn() raise {
    let fixture : Fixture = @testkit.read_golden_json(golden_fixture)
    assert_eq(fixture.quantlib_version, "1.44")
    assert_eq(fixture.atol, 0.0)
    assert_true(fixture.rtol <= 1.0e-12)
    let today = @time.Date::from_serial(fixture.evaluation_date)
    let expiry = @time.Date::from_serial(fixture.expiry)
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
    )
    let spot = @quotes.SimpleQuote::new(Some(fixture.spot))
    let rate = @quotes.SimpleQuote::new(Some(fixture.initial_rate))
    let dividend_rate = @quotes.SimpleQuote::new(Some(fixture.dividend_rate))
    let risk_free_handle = @quotes.quote_handle(rate)
    let dividend_handle = @quotes.quote_handle(dividend_rate)
    let risk_free = @yield.FlatForward::new(today, risk_free_handle)
    let dividends = @yield.FlatForward::new(today, dividend_handle)
    let engine = @vanilla_analytic.analytic_european_engine(
      spot,
      risk_free,
      dividends,
      fixture.volatility,
    )
    let option = @options.EuropeanOption::new(
      { option_type: Call, strike: fixture.strike, expiry, },
      engine,
    )

    let nodes = [
      @observe.Observable::node(spot),
      @observe.Observable::node(rate),
      @observe.Observable::node(dividend_rate),
      @observe.Observable::node(risk_free_handle),
      @observe.Observable::node(dividend_handle),
      @observe.Observable::node(risk_free),
      @observe.Observable::node(dividends),
      @observe.Observable::node(engine),
      @observe.Observable::node(option),
    ]
    let initial = option.npv()
    println(
      "Initial NPV: MoonBit \{initial}, QuantLib-Python \{fixture.initial_price}",
    )
    @testkit.assert_golden(
      initial,
      fixture.initial_price,
      atol=fixture.atol,
      rtol=fixture.rtol,
    )
    assert_eq(option.npv(), initial)
    for node in nodes {
      assert_eq(node.verification_count(), 1UL)
    }
    assert_eq(engine.calculation_count(), 1UL)
    assert_eq(risk_free.calculation_count(), 1UL)
    assert_eq(dividends.calculation_count(), 1UL)
    let dividend_changed_at = @observe.Observable::node(dividends).changed_at()

    rate.set_value(fixture.updated_rate)
    for node in nodes {
      assert_eq(node.verification_count(), 1UL)
    }
    assert_eq(engine.calculation_count(), 1UL)
    assert_eq(risk_free.calculation_count(), 1UL)
    let updated = option.npv()
    println(
      "Updated NPV: MoonBit \{updated}, QuantLib-Python \{fixture.updated_price}",
    )
    @testkit.assert_golden(
      updated,
      fixture.updated_price,
      atol=fixture.atol,
      rtol=fixture.rtol,
    )
    assert_true(updated > initial)
    assert_eq(option.npv(), updated)
    for node in nodes {
      assert_eq(node.verification_count(), 2UL)
    }
    assert_eq(engine.calculation_count(), 2UL)
    assert_eq(risk_free.calculation_count(), 2UL)
    assert_eq(dividends.calculation_count(), 1UL)
    assert_eq(
      @observe.Observable::node(dividends).changed_at(),
      dividend_changed_at,
    )

    let unrelated = @quotes.SimpleQuote::new(Some(12.0))
    unrelated.set_value(13.0)
    assert_eq(option.npv(), updated)
    for node in nodes {
      assert_eq(node.verification_count(), 3UL)
    }
    assert_eq(@observe.Observable::node(unrelated).verification_count(), 0UL)
    assert_eq(engine.calculation_count(), 2UL)
    assert_eq(risk_free.calculation_count(), 2UL)
    assert_eq(dividends.calculation_count(), 1UL)
  })
}
