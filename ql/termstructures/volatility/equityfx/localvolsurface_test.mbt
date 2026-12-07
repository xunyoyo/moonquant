///|
test "LocalVolSurface checked metadata reports an empty Black handle" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let black_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  let black_surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    [reference_date.add_days(365)],
    [80.0, 120.0],
    @linear_algebra.Matrix::new(2, 1, fill=0.2),
    day_counter,
  )
  let black_structure : &@equityfx.BlackVolTermStructure = black_surface
  black_handle.link_to(Some(black_structure))

  let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.01, day_counter,
  )
  let dividend : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.0, day_counter,
  )
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free))
  dividend_handle.link_to(Some(dividend))

  let local_surface = @equityfx.LocalVolSurface::new(
    black_handle, risk_free_handle, dividend_handle, 100.0,
  )
  assert_eq(local_surface.max_strike_checked(), 120.0)
  black_handle.reset()

  let day_counter_result = Ok(local_surface.day_counter_checked()) catch {
    error => Err(error)
  }
  let max_date_result = Ok(local_surface.max_date_checked()) catch {
    error => Err(error)
  }
  let min_strike_result = Ok(local_surface.min_strike_checked()) catch {
    error => Err(error)
  }
  let max_strike_result = Ok(local_surface.max_strike_checked()) catch {
    error => Err(error)
  }
  let message = "black volatility term structure handle is empty"
  assert_true(
    day_counter_result is Err(@base.QlError::Failure(text)) && text == message,
  )
  assert_true(
    max_date_result is Err(@base.QlError::Failure(text)) && text == message,
  )
  assert_true(
    min_strike_result is Err(@base.QlError::Failure(text)) && text == message,
  )
  assert_true(
    max_strike_result is Err(@base.QlError::Failure(text)) && text == message,
  )
}
