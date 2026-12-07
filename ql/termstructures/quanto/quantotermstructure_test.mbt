///|
test "QuantoTermStructure checked metadata propagates empty handle errors" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let max_date = reference_date.add_days(365)

  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.01, day_counter,
  )
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.02, day_counter,
  )
  let foreign_risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.03, day_counter,
  )

  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let foreign_risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividend_curve))
  risk_free_handle.link_to(Some(risk_free_curve))
  foreign_risk_free_handle.link_to(Some(foreign_risk_free_curve))

  let volatility_surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    @time.Calendar::new(),
    [max_date],
    [80.0, 120.0],
    @linear_algebra.Matrix::new(2, 1, fill=0.2),
    day_counter,
  )
  let volatility_structure : &@equityfx.BlackVolTermStructure = volatility_surface
  let underlying_volatility_handle : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ] = @observe.Handle::new(structure => @observe.Observable::node(structure))
  let exchange_volatility_handle : @observe.Handle[
    &@equityfx.BlackVolTermStructure,
  ] = @observe.Handle::new(structure => @observe.Observable::node(structure))
  underlying_volatility_handle.link_to(Some(volatility_structure))
  exchange_volatility_handle.link_to(Some(volatility_structure))

  let quanto = QuantoTermStructure::new(
    dividend_handle, risk_free_handle, foreign_risk_free_handle, underlying_volatility_handle,
    100.0, exchange_volatility_handle, 1.0, 0.5,
  )

  dividend_handle.reset()
  let day_counter_result = Ok(quanto.day_counter_checked()) catch {
    error => Err(error)
  }
  let calendar_result = Ok(quanto.calendar_checked()) catch {
    error => Err(error)
  }
  let dividend_max_date_result = Ok(quanto.max_date_checked()) catch {
    error => Err(error)
  }
  assert_true(day_counter_result is Err(_))
  assert_true(calendar_result is Err(_))
  assert_true(dividend_max_date_result is Err(_))
  dividend_handle.link_to(Some(dividend_curve))

  risk_free_handle.reset()
  let risk_free_max_date_result = Ok(quanto.max_date_checked()) catch {
    error => Err(error)
  }
  assert_true(risk_free_max_date_result is Err(_))
  risk_free_handle.link_to(Some(risk_free_curve))

  foreign_risk_free_handle.reset()
  let foreign_max_date_result = Ok(quanto.max_date_checked()) catch {
    error => Err(error)
  }
  assert_true(foreign_max_date_result is Err(_))
  foreign_risk_free_handle.link_to(Some(foreign_risk_free_curve))

  underlying_volatility_handle.reset()
  let underlying_volatility_max_date_result = Ok(quanto.max_date_checked()) catch {
    error => Err(error)
  }
  assert_true(underlying_volatility_max_date_result is Err(_))
  underlying_volatility_handle.link_to(Some(volatility_structure))

  exchange_volatility_handle.reset()
  let max_date_result = Ok(quanto.max_date_checked()) catch {
    error => Err(error)
  }
  assert_true(max_date_result is Err(_))
}
