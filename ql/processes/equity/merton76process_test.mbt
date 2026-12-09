///|
test "Merton76Process unsupported operations raise QuantLib errors" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let state_variable = @quotes.make_quote_handle(100.0)
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.02, day_counter,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.05, day_counter,
  )
  let dividend_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let risk_free_rate : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_yield.link_to(Some(dividend_curve))
  risk_free_rate.link_to(Some(risk_free_curve))
  let black_volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    reference_date,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let black_volatility_handle : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ] = @observe.Handle::new(structure => @observe.Observable::node(structure))
  black_volatility_handle.link_to(Some(black_volatility))
  let process = Merton76Process::new(
    state_variable,
    dividend_yield,
    risk_free_rate,
    black_volatility_handle,
    @quotes.make_quote_handle(0.1),
    @quotes.make_quote_handle(-0.1),
    @quotes.make_quote_handle(0.2),
  )

  let drift_result : Result[Double, @base.QlError] = Ok(
    @processes.StochasticProcess1D::drift(process, 0.0, 100.0),
  ) catch {
    error => Err(error)
  }
  let diffusion_result : Result[Double, @base.QlError] = Ok(
    @processes.StochasticProcess1D::diffusion(process, 0.0, 100.0),
  ) catch {
    error => Err(error)
  }
  let apply_result : Result[Double, @base.QlError] = Ok(
    @processes.StochasticProcess1D::apply(process, 100.0, 1.0),
  ) catch {
    error => Err(error)
  }

  assert_merton_failure(
    drift_result, "Merton76Process does not implement drift",
  )
  assert_merton_failure(
    diffusion_result, "Merton76Process does not implement diffusion",
  )
  assert_merton_failure(
    apply_result, "Merton76Process does not implement apply",
  )
}

///|
fn assert_merton_failure(
  result : Result[Double, @base.QlError],
  expected_message : String,
) -> Unit raise @base.QlError {
  match result {
    Err(error) =>
      @base.ql_assert(
        error.message() == expected_message,
        "unexpected Merton76Process error message",
      )
    Ok(_) => @base.ql_fail("expected Merton76Process to fail")
  }
}
