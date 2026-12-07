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

///|
test "NoExceptLocalVolSurface visitor preserves local-volatility fallback" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let expected_max_date = reference_date.add_days(365)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let black_surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    [expected_max_date],
    [80.0, 120.0],
    @linear_algebra.Matrix::new(2, 1, fill=0.2),
    day_counter,
  )
  let black_structure : &@equityfx.BlackVolTermStructure = black_surface
  let black_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  black_handle.link_to(Some(black_structure))

  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.0, day_counter,
  )
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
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
  risk_free_handle.link_to(Some(risk_free_curve))
  dividend_handle.link_to(Some(dividend_curve))

  let surface = @equityfx.NoExceptLocalVolSurface::new(
    black_handle, risk_free_handle, dividend_handle, 100.0, 0.25,
  )
  let visited_dates : Array[@time.Date] = []
  let visited_local_vols : Array[Double] = []
  risk_free_handle.reset()
  let visitor = @observe.Visitor::new(fn(
    parent_surface : @equityfx.LocalVolSurface,
  ) {
    visited_dates.push(@curvebase.TermStructure::max_date(parent_surface))
    visited_local_vols.push(
      @equityfx.LocalVolTermStructure::local_vol_time(
        parent_surface, 0.5, 100.0,
      ),
    )
    visited_local_vols.push(
      @equityfx.LocalVolTermStructure::local_vol(
        parent_surface,
        reference_date.add_days(180),
        100.0,
      ),
    )
    visited_local_vols.push(
      @equityfx.LocalVolTermStructure::local_vol_impl(
        parent_surface, 0.5, 100.0,
      ),
    )
  })
  surface.accept(visitor)
  assert_eq(visited_dates, [expected_max_date])
  assert_eq(visited_local_vols, [0.25, 0.25, 0.25])
}
