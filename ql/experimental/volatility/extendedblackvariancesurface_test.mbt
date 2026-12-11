// Ported from QuantLib v1.44 test-suite/extendedblackvariancesurface.cpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/extendedblackvariancesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Abhay Chaudhary
// Copyright (C) 2008 Frank Hövermann

///|
test "extendedblackvariancesurface.cpp::testVariancesAtNodes" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let dates = [
      today.add_period(@time.Period::new(1, Years)),
      today.add_period(@time.Period::new(2, Years)),
    ]
    let strikes = [90.0, 100.0, 110.0]
    let quotes = []
    for i in 0..<strikes.length() {
      for j in 0..<dates.length() {
        quotes.push(
          @quotes.make_quote_handle(
            0.10 + 0.10 * i.to_double() + 0.01 * j.to_double(),
          ),
        )
      }
    }
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let surface : &@equityfx.BlackVolTermStructure = @volatility.ExtendedBlackVarianceSurface::new(
      today, calendar, dates, strikes, quotes, dc,
    )
    for i, strike in strikes {
      for j, date in dates {
        let t = dc.year_fraction(today, date)
        let sigma = 0.10 + 0.10 * i.to_double() + 0.01 * j.to_double()
        @testkit.assert_golden(
          surface.black_variance(date, strike),
          t * sigma * sigma,
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "extendedblackvariancesurface quotes follow caller array replacements" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let quotes = [
      @quotes.make_quote_handle(0.20),
      @quotes.make_quote_handle(0.20),
    ]
    let surface = @volatility.ExtendedBlackVarianceSurface::new(
      today,
      calendar,
      [today.add_period(@time.Period::new(1, Years))],
      [90.0, 100.0],
      quotes,
      dc,
    )
    quotes[0] = @quotes.make_quote_handle(0.30)
    surface.update()
    let black : &@equityfx.BlackVolTermStructure = surface
    @testkit.assert_golden(
      black.black_variance_time(1.0, 90.0),
      0.09,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "extended surface refreshes a bicubic interpolation after quote changes" {
  let today = @time.Date::new(2026, 9, 15)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let first = @quotes.SimpleQuote::new(Some(0.20))
  let surface = @volatility.ExtendedBlackVarianceSurface::new(
    today,
    calendar,
    [today.add_days(365), today.add_days(730)],
    [90.0, 100.0],
    [
      @quotes.quote_handle(first),
      @quotes.make_quote_handle(0.25),
      @quotes.make_quote_handle(0.30),
      @quotes.make_quote_handle(0.35),
    ],
    dc,
    lower_extrapolation=ConstantExtrapolation,
  )
  surface.set_interpolation((times, strikes, variances) => {
    @interpolations.Bicubic::interpolate(times, strikes, variances)
  })
  let black : &@equityfx.BlackVolTermStructure = surface
  first.set_value(0.30)
  assert_eq(black.black_variance_time(0.0, 100.0), 0.0)
  @testkit.assert_golden(
    black.black_variance_time(1.0, 90.0),
    0.09,
    atol=1.0e-12,
    rtol=0.0,
  )
  @testkit.assert_golden(
    black.black_variance_time(3.0, 80.0, extrapolate=true),
    0.1875,
    atol=1.0e-12,
    rtol=0.0,
  )
}
