///|
test "ImpliedVolTermStructure returns forward variance from its implied date" {
  let original_reference_date = @time.Date::new(2025, 1, 1)
  let implied_reference_date = original_reference_date.add_days(365)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(fn(
      structure,
    ) {
      @observe.Observable::node(structure)
    },
  )
  let implied = @equityfx.ImpliedVolTermStructure::new(
    handle, implied_reference_date,
  )
  let original_curve = @equityfx.BlackVarianceCurve::new(
    original_reference_date,
    [implied_reference_date],
    [0.2],
    day_counter,
  )
  let original_structure : &@equityfx.BlackVolTermStructure = original_curve
  handle.link_to(Some(original_structure))
  let variance_structure : &@equityfx.BlackVolTermStructure = implied

  assert_true(
    @math.close(
      original_structure.black_forward_variance_time(
        1.0,
        2.0,
        100.0,
        extrapolate=true,
      ),
      0.04,
    ),
  )
  assert_true(
    @math.close(
      variance_structure.black_variance_time(1.0, 100.0, extrapolate=true),
      0.04,
    ),
  )
  assert_eq(
    @curvebase.TermStructure::max_date(implied),
    original_reference_date.add_days(365),
  )

  let relinked_curve = @equityfx.BlackVarianceCurve::new(
    implied_reference_date,
    [implied_reference_date.add_days(365), implied_reference_date.add_days(730)],
    [0.2, 0.3],
    day_counter,
  )
  let relinked_structure : &@equityfx.BlackVolTermStructure = relinked_curve
  handle.link_to(Some(relinked_structure))
  assert_true(
    @math.close(
      variance_structure.black_variance_time(1.0, 100.0, extrapolate=true),
      0.04,
    ),
  )
  assert_eq(
    @curvebase.TermStructure::max_date(implied),
    implied_reference_date.add_days(730),
  )
}

///|
test "ImpliedVolTermStructure converts date queries with the linked curve day counter" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counters = [
    @daycounters.Actual360::new().to_day_counter(),
    @daycounters.Actual365Fixed::new().to_day_counter(),
  ]
  for day_counter in day_counters {
    let curve = @equityfx.BlackVarianceCurve::new(
      reference_date,
      [reference_date.add_days(365)],
      [0.2],
      day_counter,
    )
    let structure : &@equityfx.BlackVolTermStructure = curve
    let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(fn(
        value,
      ) {
        @observe.Observable::node(value)
      },
    )
    let implied = @equityfx.ImpliedVolTermStructure::new(handle, reference_date)
    handle.link_to(Some(structure))
    let result = @equityfx.BlackVolTermStructure::black_variance(
      implied,
      reference_date.add_days(360),
      100.0,
    )
    let expected_time = day_counter.year_fraction(
      reference_date,
      reference_date.add_days(360),
    )
    assert_true(@math.close(result, 0.04 * expected_time))
  }
}

///|
test "ImpliedVolTermStructure checked metadata tracks the linked surface" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let max_date = reference_date.add_days(365)
  let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  let implied = @equityfx.ImpliedVolTermStructure::new(handle, reference_date)
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    @time.Calendar::new(),
    [max_date],
    [80.0, 120.0],
    @linear_algebra.Matrix::new(2, 1, fill=0.2),
    day_counter,
  )
  let original : &@equityfx.BlackVolTermStructure = surface
  handle.link_to(Some(original))

  assert_eq(@curvebase.TermStructure::max_date(implied), max_date)
  assert_eq(implied.max_date_checked(), max_date)
  assert_true(implied.day_counter().equal(day_counter))
  assert_true(implied.day_counter_checked().equal(day_counter))
  assert_eq(@volatility.VolatilityTermStructure::min_strike(implied), 80.0)
  assert_eq(implied.min_strike_checked(), 80.0)
  assert_eq(@volatility.VolatilityTermStructure::max_strike(implied), 120.0)
  assert_eq(implied.max_strike_checked(), 120.0)
}

///|
test "ImpliedVolTermStructure reports an empty original handle through checked metadata" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  let implied = @equityfx.ImpliedVolTermStructure::new(handle, reference_date)
  let base = @curvebase.TermStructure::base(implied)
  assert_eq(@curvebase.TermStructure::max_date(implied), @time.Date::max_date())
  assert_true(
    @curvebase.TermStructure::day_counter(implied).equal(base.day_counter()),
  )
  assert_eq(
    @volatility.VolatilityTermStructure::min_strike(implied),
    @base.QL_MIN_REAL,
  )
  assert_eq(
    @volatility.VolatilityTermStructure::max_strike(implied),
    @base.QL_MAX_REAL,
  )

  let date = Ok(implied.max_date_checked()) catch { error => Err(error) }
  let day_counter = Ok(implied.day_counter_checked()) catch {
    error => Err(error)
  }
  let min_strike = Ok(implied.min_strike_checked()) catch {
    error => Err(error)
  }
  let max_strike = Ok(implied.max_strike_checked()) catch {
    error => Err(error)
  }
  let message = "original volatility term structure handle is empty"
  assert_true(date is Err(@base.QlError::Failure(text)) && text == message)
  assert_true(
    day_counter is Err(@base.QlError::Failure(text)) && text == message,
  )
  assert_true(
    min_strike is Err(@base.QlError::Failure(text)) && text == message,
  )
  assert_true(
    max_strike is Err(@base.QlError::Failure(text)) && text == message,
  )
}
