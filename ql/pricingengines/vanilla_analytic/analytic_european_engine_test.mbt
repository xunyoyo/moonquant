///|
test "put-call parity and deterministic payoff" {
  let today = @time.Date::new(2026, 1, 1)
  let expiry = today.add_days(365)
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let risk_free = @yield.FlatForward::new(
    today,
    @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.03))),
  )
  let dividends = @yield.FlatForward::new(
    today,
    @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.01))),
  )
  let engine = @vanilla_analytic.analytic_european_engine(
    spot, risk_free, dividends, 0.2,
  )
  let call = engine.calculate({ option_type: Call, strike: 100.0, expiry, })
  let put = engine.calculate({ option_type: Put, strike: 100.0, expiry, })
  let discounted_forward = 100.0 * dividends.discount(expiry) -
    100.0 * risk_free.discount(expiry)
  @testkit.assert_golden(call - put, discounted_forward, atol=0.0, rtol=1.0e-12)
  let deterministic = @vanilla_analytic.analytic_european_engine(
    spot, risk_free, dividends, 0.0,
  )
  let value = deterministic.calculate({
    option_type: Call,
    strike: 100.0,
    expiry,
  })
  @testkit.assert_golden(value, discounted_forward, atol=0.0, rtol=1.0e-12)
}

///|
test "zero strike call and put through the option and analytic engine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let risk_free = @yield.FlatForward::new(
      today,
      @quotes.quote_handle(@quotes.SimpleQuote::new(Some(0.0))),
    )
    let dividend_rate = @quotes.SimpleQuote::new(Some(0.0))
    let dividends = @yield.FlatForward::new(
      today,
      @quotes.quote_handle(dividend_rate),
    )
    let engine = @vanilla_analytic.analytic_european_engine(
      spot, risk_free, dividends, 0.2,
    )
    let call_args : @options.EuropeanOptionArguments = {
      option_type: Call,
      strike: 0.0,
      expiry,
    }
    let put_args : @options.EuropeanOptionArguments = {
      option_type: Put,
      strike: 0.0,
      expiry,
    }
    let call = @options.EuropeanOption::new(call_args, engine)
    let put = @options.EuropeanOption::new(put_args, engine)
    assert_eq(engine.calculate(call_args), 100.0)
    assert_eq(engine.calculate(put_args), 0.0)
    assert_eq(call.npv(), 100.0)
    assert_eq(put.npv(), 0.0)
    dividend_rate.set_value(0.02)
    assert_eq(call.npv(), 100.0 * dividends.discount(expiry))
    assert_eq(put.npv(), 0.0)
  })
}
