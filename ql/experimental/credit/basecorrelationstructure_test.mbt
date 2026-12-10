///|
test "Base correlation supports bilinear and bicubic interpolation choices" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let one_year = @time.Period::new(1, @time.Years)
    let two_years = @time.Period::new(2, @time.Years)
    let three_years = @time.Period::new(3, @time.Years)
    let levels = [0.03, 0.06, 0.09]
    let inputs = [
      [
        @quotes.make_quote_handle(0.1),
        @quotes.make_quote_handle(0.2),
        @quotes.make_quote_handle(0.3),
      ],
      [
        @quotes.make_quote_handle(0.3),
        @quotes.make_quote_handle(0.4),
        @quotes.make_quote_handle(0.5),
      ],
      [
        @quotes.make_quote_handle(0.5),
        @quotes.make_quote_handle(0.6),
        @quotes.make_quote_handle(0.7),
      ],
    ]
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let bilinear = @credit.BaseCorrelationTermStructure::new(
      0,
      calendar,
      @time.Following,
      [one_year, two_years, three_years],
      levels,
      inputs,
      day_counter=dc,
    )
    let first_date = calendar.advance_period(
      @curvebase.TermStructure::reference_date(bilinear),
      one_year,
    )
    let bilinear_value = bilinear.correlation(first_date, levels[0]) catch {
      error =>
        fail("bilinear correlation failed: {@base.QlError::message(error)}")
    }
    assert_true((bilinear_value - 0.1).abs() < 1.0e-12)
  })
}

///|
test "Base correlation bicubic spline interpolates a curved quote grid" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let one_year = @time.Period::new(365, @time.Days)
    let two_years = @time.Period::new(730, @time.Days)
    let three_years = @time.Period::new(1095, @time.Days)
    let levels = [0.03, 0.06, 0.09]
    let inputs = [
      [
        @quotes.make_quote_handle(0.1),
        @quotes.make_quote_handle(0.2),
        @quotes.make_quote_handle(0.45),
      ],
      [
        @quotes.make_quote_handle(0.3),
        @quotes.make_quote_handle(0.4),
        @quotes.make_quote_handle(0.5),
      ],
      [
        @quotes.make_quote_handle(0.5),
        @quotes.make_quote_handle(0.6),
        @quotes.make_quote_handle(0.7),
      ],
    ]
    let curve = @credit.BaseCorrelationTermStructure::new(
      0,
      calendar,
      @time.Following,
      [one_year, two_years, three_years],
      levels,
      inputs,
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
      interpolation=@credit.BicubicSpline,
    )
    let date = calendar.advance_period(
      @curvebase.TermStructure::reference_date(curve),
      one_year,
    )
    let value = curve.correlation(date, levels[0]) catch {
      error =>
        fail("bicubic correlation failed: {@base.QlError::message(error)}")
    }
    assert_true((value - 0.1).abs() < 1.0e-12)
    // Natural spline through (1, 0.1), (2, 0.2), (3, 0.45).
    assert_true(
      (curve.correlation_time(1.5, levels[0]) - 0.1359375).abs() < 1.0e-12,
    )
    let implicit = Ok(curve.implicit_correlation(0.03, 0.06)) catch {
      error => Err(error)
    }
    assert_true(implicit is Err(@base.QlError::Failure(_)))
  })
}
