///|
fn make_black_scholes_wb_process(
  spot : @observe.Handle[&@quotes.Quote],
  dividend : @observe.Handle[&@yield.YieldTermStructure],
  risk_free : @observe.Handle[&@yield.YieldTermStructure],
  volatility : @observe.Handle[&@equityfx.BlackVolTermStructure],
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  GeneralizedBlackScholesProcess::new(spot, dividend, risk_free, volatility)
}

///|
fn make_standard_black_scholes_wb_process(
  volatility : &@equityfx.BlackVolTermStructure,
) -> GeneralizedBlackScholesProcess raise @base.QlError {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.05, day_counter,
  )
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.02, day_counter,
  )
  make_black_scholes_wb_process(
    @quotes.make_quote_handle(100.0),
    make_yield_wb_handle(dividend_curve),
    make_yield_wb_handle(risk_free_curve),
    make_black_volatility_wb_handle(volatility),
  )
}

///|
fn make_black_volatility_wb_handle(
  volatility : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  handle.link_to(Some(volatility))
  handle
}

///|
fn make_yield_wb_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn assert_local_volatility_refresh(
  process : GeneralizedBlackScholesProcess,
  change : () -> Unit raise,
) -> Unit raise {
  let volatility_handle = process.local_volatility()
  let node = @observe.Observable::node(volatility_handle)
  let revision = node.verify()
  change()
  ignore(process.local_volatility())
  assert_true(node.verify() > revision)
}

///|
test "Black-Scholes local volatility follows market revisions and reselects branches" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot_quote = @quotes.SimpleQuote::new(Some(100.0))
  let spot_handle = @quotes.quote_handle(spot_quote)
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.05, day_counter,
  )
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.02, day_counter,
  )
  let risk_free = make_yield_wb_handle(risk_free_curve)
  let dividend = make_yield_wb_handle(dividend_curve)
  let vol_quote = @quotes.SimpleQuote::new(Some(0.2))
  let constant = @equityfx.BlackConstantVol::with_reference_date_quote(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(vol_quote),
    day_counter,
  )
  let constant_structure : &@equityfx.BlackVolTermStructure = constant
  let black_volatility = make_black_volatility_wb_handle(constant_structure)
  let process = make_black_scholes_wb_process(
    spot_handle, dividend, risk_free, black_volatility,
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::diffusion(process, 0.25, 100.0),
      0.2,
    ),
  )
  assert_local_volatility_refresh(process, fn() { vol_quote.set_value(0.3) })
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::diffusion(process, 0.25, 100.0),
      0.3,
    ),
  )
  assert_local_volatility_refresh(process, fn() { spot_quote.set_value(110.0) })
  assert_local_volatility_refresh(process, fn() raise {
    let updated : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.06, day_counter,
    )
    risk_free.link_to(Some(updated))
  })
  assert_local_volatility_refresh(process, fn() raise {
    let updated : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.01, day_counter,
    )
    dividend.link_to(Some(updated))
  })
  let surface = @equityfx.BlackVarianceSurface::new(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    [reference_date.add_days(365)],
    [80.0, 120.0],
    @linear_algebra.Matrix::new(2, 1, fill=0.25),
    day_counter,
  )
  let surface_structure : &@equityfx.BlackVolTermStructure = surface
  assert_local_volatility_refresh(process, fn() raise {
    black_volatility.link_to(Some(surface_structure))
  })
  let surface_expectation = Ok(
    @processes.StochasticProcess1D::expectation(process, 0.0, 100.0, 0.25),
  ) catch {
    _ => Err(())
  }
  assert_true(surface_expectation is Err(_))
  assert_local_volatility_refresh(process, fn() raise {
    black_volatility.link_to(Some(constant_structure))
  })
  assert_true(
    @processes.StochasticProcess1D::expectation(process, 0.0, 100.0, 0.25) > 0.0,
  )
}

///|
test "Black-Scholes local constant volatility refreshes its quote snapshot" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let quote = @quotes.SimpleQuote::new(Some(0.2))
  let volatility = @equityfx.BlackConstantVol::with_reference_date_quote(
    reference_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(quote),
    day_counter,
  )
  let structure : &@equityfx.BlackVolTermStructure = volatility
  let process = make_standard_black_scholes_wb_process(structure)
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::diffusion(process, 0.25, 100.0),
      0.2,
    ),
  )
  quote.set_value(0.3)
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::diffusion(process, 0.25, 100.0),
      0.3,
    ),
  )
}

///|
test "Black-Scholes variance curve path does not require a spot quote value" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let empty_spot = @quotes.quote_handle(@quotes.SimpleQuote::new(None))
  let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.05, day_counter,
  )
  let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, 0.02, day_counter,
  )
  let curve = @equityfx.BlackVarianceCurve::new(
    reference_date,
    [reference_date.add_days(365)],
    [0.2],
    day_counter,
  )
  let structure : &@equityfx.BlackVolTermStructure = curve
  let process = make_black_scholes_wb_process(
    empty_spot,
    make_yield_wb_handle(dividend_curve),
    make_yield_wb_handle(risk_free_curve),
    make_black_volatility_wb_handle(structure),
  )
  assert_true(
    @math.close(
      @processes.StochasticProcess1D::variance(process, 0.0, 100.0, 0.25),
      0.01,
    ),
  )
}

///|
test "Black-Scholes exact variance operations preserve volatility range errors" {
  let reference_date = @time.Date::new(2025, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @equityfx.BlackVarianceCurve::new(
    reference_date,
    [reference_date.add_days(365)],
    [0.2],
    day_counter,
  )
  let structure : &@equityfx.BlackVolTermStructure = curve
  let process = make_standard_black_scholes_wb_process(structure)
  let variance = Ok(
    @processes.StochasticProcess1D::variance(process, 0.0, 100.0, 2.0),
  ) catch {
    _ => Err(())
  }
  let deviation = Ok(
    @processes.StochasticProcess1D::std_deviation(process, 0.0, 100.0, 2.0),
  ) catch {
    _ => Err(())
  }
  let evolution = Ok(
    @processes.StochasticProcess1D::evolve(process, 0.0, 100.0, 2.0, 0.5),
  ) catch {
    _ => Err(())
  }
  assert_true(variance is Err(_))
  assert_true(deviation is Err(_))
  assert_true(evolution is Err(_))
}

///|
test "Black-Scholes zero dividend curve follows the evaluation date" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.05, day_counter,
    )
    let volatility = @equityfx.BlackConstantVol::new(
      reference_date,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.2,
      day_counter,
    )
    let structure : &@equityfx.BlackVolTermStructure = volatility
    let process = BlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      make_yield_wb_handle(risk_free_curve),
      make_black_volatility_wb_handle(structure),
    )
    assert_eq(
      @curvebase.TermStructure::reference_date(process.dividend_yield().get()),
      reference_date,
    )
    let next_date = reference_date.add_days(1)
    @observe.Settings::set(evaluation_date=Some(next_date))
    assert_eq(
      @curvebase.TermStructure::reference_date(process.dividend_yield().get()),
      next_date,
    )
    let dividends = process.dividend_yield()
    let curve = dividends.get()
    let calendar = @curvebase.TermStructure::calendar(curve)
    assert_eq(calendar.name(), "Null")
    assert_eq(@curvebase.TermStructure::settlement_days(curve), 0)
    assert_true(@curvebase.TermStructure::day_counter(curve).equal(day_counter))
    let holiday = next_date.add_days(1)
    let following = holiday.add_days(1)
    let revision = @observe.Observable::node(process).verify()
    calendar.add_holiday(holiday)
    @observe.Settings::set(evaluation_date=Some(holiday))
    assert_eq(@curvebase.TermStructure::reference_date(curve), following)
    assert_eq(
      @curvebase.TermStructure::time_from_reference(dividends.get(), following),
      0.0,
    )
    assert_true(@observe.Observable::node(process).verify() > revision)
    assert_eq(
      @curvebase.TermStructure::reference_date(process.dividend_yield().get()),
      following,
    )
    calendar.remove_holiday(holiday)
    assert_eq(@curvebase.TermStructure::reference_date(curve), following)
    @yield.YieldTermStructure::update(curve)
    assert_eq(
      @curvebase.TermStructure::reference_date(dividends.get()),
      holiday,
    )
    calendar.add_holiday(holiday)
    @curvebase.TermStructure::update(curve)
    calendar.remove_holiday(holiday)
    assert_eq(
      @curvebase.TermStructure::reference_date(process.dividend_yield().get()),
      following,
    )
  })
}

///|
test "unanchored zero dividend curves cache the construction date across midnight" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    let day = @time.Date::new(2025, 1, 1)
    let clock = Ref(day)
    let first = ZeroDividendYield::new(today=fn() { clock.val })
    let revision = @observe.Observable::node(first).verify()
    let tomorrow = day.add_days(1)
    clock.val = tomorrow
    // The first public read occurs after midnight.
    let second = ZeroDividendYield::new(today=fn() { clock.val })
    assert_eq(@curvebase.TermStructure::reference_date(first), day)
    assert_eq(@curvebase.TermStructure::reference_date(second), tomorrow)
    assert_eq(@observe.Observable::node(first).verify(), revision)
    let anchored = tomorrow.add_days(7)
    @observe.Settings::set(evaluation_date=Some(anchored))
    assert_eq(@curvebase.TermStructure::reference_date(first), anchored)
    assert_eq(@curvebase.TermStructure::reference_date(second), anchored)
    @observe.Settings::reset_evaluation_date()
    assert_eq(@curvebase.TermStructure::reference_date(first), tomorrow)
    assert_eq(@curvebase.TermStructure::reference_date(second), tomorrow)
  })
}

///|
test "Black-Scholes construction leaves an unanchored evaluation date floating" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    let reference_date = @time.Date::todays_date()
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.05, day_counter,
    )
    let volatility = @equityfx.BlackConstantVol::new(
      reference_date,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.2,
      day_counter,
    )
    let structure : &@equityfx.BlackVolTermStructure = volatility
    let first_process = BlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      make_yield_wb_handle(risk_free_curve),
      make_black_volatility_wb_handle(structure),
    )
    assert_true(@observe.Settings::current().evaluation_date() is None)
    assert_eq(
      @curvebase.TermStructure::reference_date(
        first_process.dividend_yield().get(),
      ),
      reference_date,
    )

    let second_process = BlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      make_yield_wb_handle(risk_free_curve),
      make_black_volatility_wb_handle(structure),
    )
    assert_true(@observe.Settings::current().evaluation_date() is None)
    assert_eq(
      @curvebase.TermStructure::reference_date(
        second_process.dividend_yield().get(),
      ),
      @time.Date::todays_date(),
    )
  })
}
