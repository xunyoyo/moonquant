// Ported from QuantLib v1.44 test-suite/piecewiseblackvariancesurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Richard Amaya
// Copyright (C) 2026 Yassine Idyiahia

///|
test "piecewiseblackvariancesurface.cpp::testExactRepricing" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let dates = [
      today.add_period(@time.Period::new(3, Months)),
      today.add_period(@time.Period::new(6, Months)),
      today.add_period(@time.Period::new(1, Years)),
    ]
    let vols = [0.20, 0.25, 0.30]
    let sections : Array[&@vol_base.SmileSection] = dates.mapi((i, date) => {
      @vol_base.FlatSmileSection::with_exercise_date(
        date,
        vols[i],
        dc,
        reference_date=today,
      )
    })
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      dates,
      sections,
      day_counter=dc,
    )
    for i, date in dates {
      @testkit.assert_golden(
        surface.black_variance(date, 100.0),
        sections[i].variance(100.0),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testInterpolation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let sections : Array[&@vol_base.SmileSection] = [
      @vol_base.FlatSmileSection::with_exercise_date(
        d1,
        0.20,
        dc,
        reference_date=today,
      ),
      @vol_base.FlatSmileSection::with_exercise_date(
        d2,
        0.30,
        dc,
        reference_date=today,
      ),
    ]
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1, d2],
      sections,
      day_counter=dc,
    )
    @curvebase.TermStructure::enable_extrapolation(surface)
    let t1 = dc.year_fraction(today, d1)
    let t2 = dc.year_fraction(today, d2)
    let var1 = 0.20 * 0.20 * t1
    let var2 = 0.30 * 0.30 * t2
    let midpoint = today.add_days((0.5 * (t1 + t2) * 365.0).round().to_int())
    let alpha = (dc.year_fraction(today, midpoint) - t1) / (t2 - t1)
    @testkit.assert_golden(
      surface.black_variance(midpoint, 100.0),
      var1 + (var2 - var1) * alpha,
      atol=1.0e-12,
      rtol=0.0,
    )
    let early = today.add_period(@time.Period::new(1, Months))
    @testkit.assert_golden(
      surface.black_variance(early, 100.0),
      var1 * dc.year_fraction(today, early) / t1,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testExtrapolation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let sections : Array[&@vol_base.SmileSection] = [
      @vol_base.FlatSmileSection::with_exercise_date(
        d1,
        0.20,
        dc,
        reference_date=today,
      ),
      @vol_base.FlatSmileSection::with_exercise_date(
        d2,
        0.30,
        dc,
        reference_date=today,
      ),
    ]
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1, d2],
      sections,
      day_counter=dc,
    )
    @curvebase.TermStructure::enable_extrapolation(surface)
    let t2 = dc.year_fraction(today, d2)
    let beyond = today.add_period(@time.Period::new(2, Years))
    let expected = 0.30 * 0.30 * t2 * dc.year_fraction(today, beyond) / t2
    @testkit.assert_golden(
      surface.black_variance(beyond, 100.0, extrapolate=true),
      expected,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      surface.black_vol(beyond, 100.0, extrapolate=true),
      0.30,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testBlackVolDerivation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let section : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      d1,
      0.25,
      dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1],
      [section],
      day_counter=dc,
    )
    let variance = surface.black_variance(d1, 100.0)
    @testkit.assert_golden(
      surface.black_vol(d1, 100.0),
      (variance / dc.year_fraction(today, d1)).sqrt(),
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testZeroTimeVariance" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let section : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      d1,
      0.25,
      dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1],
      [section],
      day_counter=dc,
    )
    assert_eq(surface.black_variance(today, 100.0), 0.0)
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testAccessors" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let sections : Array[&@vol_base.SmileSection] = [
      @vol_base.FlatSmileSection::with_exercise_date(
        d1,
        0.25,
        dc,
        reference_date=today,
      ),
      @vol_base.FlatSmileSection::with_exercise_date(
        d2,
        0.25,
        dc,
        reference_date=today,
      ),
    ]
    let surface = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1, d2],
      sections,
      day_counter=dc,
    )
    assert_eq(surface.day_counter().name(), dc.name())
    assert_eq(surface.max_date(), d2)
    assert_eq(surface.min_strike(), @base.QL_MIN_REAL)
    assert_eq(surface.max_strike(), @base.QL_MAX_REAL)
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testSingleTenorSurface" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(1, Years))
    let section : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      d1,
      0.25,
      dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1],
      [section],
      day_counter=dc,
    )
    @curvebase.TermStructure::enable_extrapolation(surface)
    let t1 = dc.year_fraction(today, d1)
    let variance = 0.25 * 0.25 * t1
    @testkit.assert_golden(
      surface.black_variance(d1, 100.0),
      variance,
      atol=1.0e-12,
      rtol=0.0,
    )
    let early = today.add_period(@time.Period::new(3, Months))
    let late = today.add_period(@time.Period::new(2, Years))
    @testkit.assert_golden(
      surface.black_variance(early, 100.0),
      variance * dc.year_fraction(today, early) / t1,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      surface.black_variance(late, 100.0, extrapolate=true),
      variance * dc.year_fraction(today, late) / t1,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testSingleSectionConstructor" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@time.Period::new(6, Months))
    let section : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      expiry,
      0.20,
      dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
      today,
      expiry,
      section,
      day_counter=dc,
    )
    @curvebase.TermStructure::enable_extrapolation(surface)
    for
      tenor in [
        @time.Period::new(1, Months),
        @time.Period::new(3, Months),
        @time.Period::new(6, Months),
        @time.Period::new(1, Years),
        @time.Period::new(2, Years),
      ] {
      @testkit.assert_golden(
        surface.black_vol(today.add_period(tenor), 100.0, extrapolate=true),
        0.20,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testStrikeDependence" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(1, Years))
    let sqrt_t = dc.year_fraction(today, d1).sqrt()
    let strikes = [80.0, 100.0, 120.0]
    let section : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date(
      d1,
      strikes,
      [0.30 * sqrt_t, 0.25 * sqrt_t, 0.20 * sqrt_t],
      100.0,
      day_counter=dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1],
      [section],
      day_counter=dc,
    )
    for strike in strikes {
      @testkit.assert_golden(
        surface.black_variance(d1, strike),
        section.variance(strike),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    assert_true(
      surface.black_variance(d1, 80.0) > surface.black_variance(d1, 120.0),
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testObserver" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let t1 = dc.year_fraction(today, d1)
    let sqrt_t = t1.sqrt()
    let quotes = Array::makei(3, _ => {
      @quotes.SimpleQuote::new(Some(0.25 * sqrt_t))
    })
    let handles = quotes.map(quote => @quotes.quote_handle(quote))
    let section : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_handles(
      t1,
      [80.0, 100.0, 120.0],
      handles,
      @quotes.make_quote_handle(100.0),
      day_counter=dc,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1],
      [section],
      day_counter=dc,
    )
    ignore(surface.black_variance(d1, 100.0))
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(surface))
    let revision = flag.verify()
    quotes[1].set_value(0.30 * sqrt_t)
    assert_true(flag.verify() > revision)
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testSabrEquivalence" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let sabr : &@equityfx.BlackVolTermStructure = @volatility.SABRVolTermStructure::new(
      0.2, 0.8, 0.4, -0.3, 100.0, 0.05, today, dc,
    )
    for
      tenor in [
        @time.Period::new(3, Months),
        @time.Period::new(6, Months),
        @time.Period::new(1, Years),
        @time.Period::new(2, Years),
      ] {
      let expiry = today.add_period(tenor)
      let t = dc.year_fraction(today, expiry)
      let forward = 100.0 * @core_math.exp(0.05 * t)
      let smile : &@vol_base.SmileSection = @parametric.SabrSmileSection::with_exercise_time(
        t,
        forward,
        [0.2, 0.8, 0.4, -0.3],
      )
      let adapter : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
        today,
        expiry,
        smile,
        day_counter=dc,
      )
      for strike in [80.0, 90.0, 100.0, 110.0, 120.0] {
        @testkit.assert_golden(
          adapter.black_vol(expiry, strike),
          sabr.black_vol(expiry, strike, extrapolate=true),
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testSviSmileSection" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@time.Period::new(6, Months))
    let t = dc.year_fraction(today, expiry)
    let smile : &@vol_base.SmileSection = @volatility.SviSmileSection::with_exercise_time(
      t,
      100.0,
      [0.04, 0.1, 0.3, -0.4, 0.0],
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::with_single_section(
      today,
      expiry,
      smile,
      day_counter=dc,
    )
    for strike in [80.0, 90.0, 100.0, 110.0, 120.0] {
      @testkit.assert_golden(
        surface.black_vol(expiry, strike),
        smile.volatility(strike),
        atol=1.0e-10,
        rtol=0.0,
      )
    }
    let low = surface.black_vol(expiry, 80.0)
    let atm = surface.black_vol(expiry, 100.0)
    let high = surface.black_vol(expiry, 120.0)
    assert_true((low - atm).abs() >= 1.0e-6 || (high - atm).abs() >= 1.0e-6)
  })
}

///|
fn[T] check_surface_requirement(
  action : () -> T raise @base.QlError,
  expected : String,
) -> Unit raise {
  let result = Ok(action()) catch { error => Err(error) }
  match result {
    Err(@base.QlError::Requirement(message)) =>
      assert_true(message.contains(expected))
    _ => fail("expected requirement containing \{expected}")
  }
}

///|
test "piecewiseblackvariancesurface.cpp::testConstructorValidation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let first : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      d1,
      0.25,
      dc,
      reference_date=today,
    )
    let second : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      d2,
      0.25,
      dc,
      reference_date=today,
    )
    let at_reference : &@vol_base.SmileSection = @vol_base.FlatSmileSection::with_exercise_date(
      today,
      0.25,
      dc,
      reference_date=today,
    )
    for
      (dates, sections, message) in [
        ([], [], "at least one date"),
        ([d1, d2], [first], "mismatch"),
        ([today], [at_reference], "must be after reference"),
        ([d2, d1], [second, first], "sorted and unique"),
        ([d1, d1], [first, first], "sorted and unique"),
      ] {
      check_surface_requirement(
        () => {
          @equityfx.PiecewiseBlackVarianceSurface::new(
            today,
            dates,
            sections,
            day_counter=dc,
          )
        },
        message,
      )
      // The MoonBit constructor requires a non-optional SmileSection.
    }
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testMakeFromGridValidation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let strikes = [80.0, 100.0, 120.0]
    let wrong_rows = @linear_algebra.Matrix::from_rows([[0.20], [0.25]])
    let wrong_columns = @linear_algebra.Matrix::new(3, 2, fill=0.20)
    check_surface_requirement(
      () => {
        @equityfx.PiecewiseBlackVarianceSurface::make_from_grid(
          today,
          [d1],
          strikes,
          wrong_rows,
          day_counter=dc,
        )
      },
      "strikes",
    )
    check_surface_requirement(
      () => {
        @equityfx.PiecewiseBlackVarianceSurface::make_from_grid(
          today,
          [d1],
          strikes,
          wrong_columns,
          day_counter=dc,
        )
      },
      "dates",
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testMakeFromGrid" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let dates = [d1, d2]
    let strikes = [80.0, 100.0, 120.0]
    let vols = @linear_algebra.Matrix::from_rows([
      [0.25, 0.30],
      [0.20, 0.25],
      [0.18, 0.20],
    ])
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::make_from_grid(
      today,
      dates,
      strikes,
      vols,
      day_counter=dc,
    )
    for j, date in dates {
      let t = dc.year_fraction(today, date)
      for i, strike in strikes {
        let vol = vols[(i, j)]
        @testkit.assert_golden(
          surface.black_variance(date, strike),
          vol * vol * t,
          atol=1.0e-12,
          rtol=0.0,
        )
      }
    }
    assert_true(
      surface.black_variance(d1, 80.0) > surface.black_variance(d1, 120.0),
    )
    let t1 = dc.year_fraction(today, d1)
    let t2 = dc.year_fraction(today, d2)
    let vol90 = 0.5 * (vols[(0, 0)] + vols[(1, 0)])
    @testkit.assert_golden(
      surface.black_variance(d1, 90.0),
      vol90 * vol90 * t1,
      atol=1.0e-12,
      rtol=0.0,
    )
    let mid = today.add_period(@time.Period::new(9, Months))
    let alpha = (dc.year_fraction(today, mid) - t1) / (t2 - t1)
    let v1 = vols[(1, 0)] * vols[(1, 0)] * t1
    let v2 = vols[(1, 1)] * vols[(1, 1)] * t2
    @testkit.assert_golden(
      surface.black_variance(mid, 100.0),
      v1 + (v2 - v1) * alpha,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testMultiTenorSmileInterpolation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let t1 = dc.year_fraction(today, d1)
    let t2 = dc.year_fraction(today, d2)
    let strikes = [80.0, 100.0, 120.0]
    let first : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date(
      d1,
      strikes,
      [0.25, 0.20, 0.18].map(v => v * t1.sqrt()),
      100.0,
      day_counter=dc,
      reference_date=today,
    )
    let second : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date(
      d2,
      strikes,
      [0.35, 0.25, 0.20].map(v => v * t2.sqrt()),
      100.0,
      day_counter=dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1, d2],
      [first, second],
      day_counter=dc,
    )
    let mid = today.add_period(@time.Period::new(9, Months))
    let alpha = (dc.year_fraction(today, mid) - t1) / (t2 - t1)
    for strike in strikes {
      let v1 = first.variance(strike)
      let v2 = second.variance(strike)
      @testkit.assert_golden(
        surface.black_variance(mid, strike),
        v1 + (v2 - v1) * alpha,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    let low = surface.black_variance(mid, 80.0)
    let atm = surface.black_variance(mid, 100.0)
    let high = surface.black_variance(mid, 120.0)
    assert_true(low > atm && atm > high)
    for strike in strikes {
      let v1 = surface.black_variance(d1, strike)
      let vm = surface.black_variance(mid, strike)
      let v2 = surface.black_variance(d2, strike)
      assert_true(v1 <= vm + 1.0e-12)
      assert_true(vm <= v2 + 1.0e-12)
    }
    let dk = 1.0
    for strike in [85.0, 90.0, 95.0, 100.0, 105.0, 110.0, 115.0] {
      let w = surface.black_variance(mid, strike)
      let wp = surface.black_variance(mid, strike + dk)
      let wm = surface.black_variance(mid, strike - dk)
      assert_true((wp + wm - 2.0 * w) / (dk * dk) >= -1.0e-10)
    }
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testRaggedStrikeGrids" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let t1 = dc.year_fraction(today, d1)
    let t2 = dc.year_fraction(today, d2)
    let strikes1 = [80.0, 100.0, 120.0]
    let strikes2 = [70.0, 90.0, 110.0, 130.0]
    let first : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date(
      d1,
      strikes1,
      [0.30, 0.20, 0.18].map(v => v * t1.sqrt()),
      100.0,
      day_counter=dc,
      reference_date=today,
    )
    let second : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date(
      d2,
      strikes2,
      [0.35, 0.25, 0.22, 0.20].map(v => v * t2.sqrt()),
      100.0,
      day_counter=dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1, d2],
      [first, second],
      day_counter=dc,
    )
    let mid = today.add_period(@time.Period::new(9, Months))
    for strike in strikes1 {
      @testkit.assert_golden(
        surface.black_variance(d1, strike),
        first.variance(strike),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    for strike in strikes2 {
      @testkit.assert_golden(
        surface.black_variance(d2, strike),
        second.variance(strike),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    let strike = 75.0
    check_surface_requirement(
      () => surface.black_variance(mid, strike),
      "outside the range",
    )
    @curvebase.TermStructure::enable_extrapolation(surface)
    let alpha = (dc.year_fraction(today, mid) - t1) / (t2 - t1)
    let v1 = first.variance(strike)
    let v2 = second.variance(strike)
    @testkit.assert_golden(
      surface.black_variance(mid, strike),
      v1 + (v2 - v1) * alpha,
      atol=1.0e-12,
      rtol=0.0,
    )
    for strike in [70.0, 80.0, 90.0, 100.0, 110.0, 120.0, 130.0] {
      let v1 = surface.black_variance(d1, strike, extrapolate=true)
      let vm = surface.black_variance(mid, strike, extrapolate=true)
      let v2 = surface.black_variance(d2, strike, extrapolate=true)
      assert_true(v1 <= vm + 1.0e-12)
      assert_true(vm <= v2 + 1.0e-12)
    }
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testSmileSectionFromBlackVolSurface" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let d1 = today.add_period(@time.Period::new(6, Months))
    let d2 = today.add_period(@time.Period::new(1, Years))
    let t1 = dc.year_fraction(today, d1)
    let t2 = dc.year_fraction(today, d2)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let flat : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today, calendar, 0.20, dc,
    )
    let flat_smile = flat.smile_section(
      today.add_period(@time.Period::new(1, Years)),
    )
    for strike in [80.0, 100.0, 120.0] {
      @testkit.assert_golden(
        flat_smile.volatility(strike),
        0.20,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    let strikes = [80.0, 90.0, 100.0, 110.0, 120.0]
    let first_atm = @quotes.SimpleQuote::new(Some(100.0))
    let second_atm = @quotes.SimpleQuote::new(Some(100.0))
    let first : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date_and_handles(
      d1,
      strikes,
      [0.30, 0.25, 0.20, 0.22, 0.28].map(v => {
        @quotes.make_quote_handle(v * t1.sqrt())
      }),
      @quotes.quote_handle(first_atm),
      day_counter=dc,
      reference_date=today,
    )
    let second : &@vol_base.SmileSection = @vol_base.InterpolatedSmileSection::with_expiry_date_and_handles(
      d2,
      strikes,
      [0.28, 0.23, 0.19, 0.21, 0.26].map(v => {
        @quotes.make_quote_handle(v * t2.sqrt())
      }),
      @quotes.quote_handle(second_atm),
      day_counter=dc,
      reference_date=today,
    )
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      [d1, d2],
      [first, second],
      day_counter=dc,
    )
    let mid = today.add_period(@time.Period::new(9, Months))
    let smile1 = surface.smile_section(d1)
    let smile2 = surface.smile_section(d2)
    assert_true(
      physical_equal(
        @observe.Observable::node(smile1),
        @observe.Observable::node(first),
      ),
    )
    assert_true(
      physical_equal(
        @observe.Observable::node(smile2),
        @observe.Observable::node(second),
      ),
    )
    for strike in strikes {
      @testkit.assert_golden(
        smile1.volatility(strike),
        surface.black_vol(d1, strike),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    let smile_mid = surface.smile_section(mid)
    let mid_node = @observe.Observable::node(smile_mid)
    assert_false(physical_equal(mid_node, @observe.Observable::node(first)))
    assert_false(physical_equal(mid_node, @observe.Observable::node(second)))
    for strike in strikes {
      @testkit.assert_golden(
        smile_mid.volatility(strike),
        surface.black_vol(mid, strike),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
    // Both stored slices must read their own live ATM quote, even when a
    // wrapper could share the source's observer node and volatility.
    assert_eq(smile1.atm_level(), 100.0)
    assert_eq(smile2.atm_level(), 100.0)
    first_atm.set_value(101.0)
    assert_eq(smile1.atm_level(), 101.0)
    assert_eq(smile2.atm_level(), 100.0)
    second_atm.set_value(102.0)
    assert_eq(smile1.atm_level(), 101.0)
    assert_eq(smile2.atm_level(), 102.0)
  })
}

///|
// MoonBit's trait reference owns the source for the lifetime of the adapter.
fn smile_from_local_surface(
  today : @time.Date,
  dc : @time.DayCounter,
) -> &@vol_base.SmileSection raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let surface : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today, calendar, 0.20, dc,
  )
  surface.smile_section(today.add_period(@time.Period::new(1, Years)))
}

///|
test "piecewiseblackvariancesurface.cpp::testSmileSectionRequiresSharedPtr" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let smile = smile_from_local_surface(today, dc)
    @testkit.assert_golden(
      smile.volatility(100.0),
      0.20,
      atol=1.0e-12,
      rtol=0.0,
    )
  })
}

///|
test "piecewiseblackvariancesurface.cpp::testLocalVolFdPricingFromSabrSmiles" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let s0 = 100.0
    let r = 0.03
    let q = 0.01
    let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, r, dc,
    )
    let dividend : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, q, dc,
    )
    let r_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    let q_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    r_handle.link_to(Some(risk_free))
    q_handle.link_to(Some(dividend))
    let dates = []
    let smiles : Array[&@vol_base.SmileSection] = []
    for
      tenor in [
        @time.Period::new(3, Months),
        @time.Period::new(6, Months),
        @time.Period::new(1, Years),
        @time.Period::new(2, Years),
      ] {
      let expiry = today.add_period(tenor)
      let t = dc.year_fraction(today, expiry)
      let fwd = s0 * @core_math.exp((r - q) * t)
      dates.push(expiry)
      smiles.push(
        @parametric.SabrSmileSection::with_exercise_time(t, fwd, [
          0.3, 0.7, 0.4, -0.4,
        ]),
      )
    }
    let surface : &@equityfx.BlackVolTermStructure = @equityfx.PiecewiseBlackVarianceSurface::new(
      today,
      dates,
      smiles,
      day_counter=dc,
    )
    @curvebase.TermStructure::enable_extrapolation(surface)
    let vol_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    vol_handle.link_to(Some(surface))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(s0),
      q_handle,
      r_handle,
      vol_handle,
    )
    let fd = @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
      process,
      t_grid=100,
      x_grid=200,
      damping_steps=0,
      scheme_desc=@solvers.FdmSchemeDesc::douglas(),
      local_vol=true,
    )
    let analytic = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    for tenor in [@time.Period::new(6, Months), @time.Period::new(1, Years)] {
      let exercise = @valuation.EuropeanExercise::new(today.add_period(tenor))
      for strike in [90.0, 100.0, 110.0] {
        let payoff = @instruments.PlainVanillaPayoff::new(
          @valuation.Call,
          strike,
        )
        let option = @options.VanillaOption::new(payoff, exercise)
        option.set_pricing_engine(analytic)
        let expected = @valuation.Instrument::npv(option)
        option.set_pricing_engine(fd)
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=0.01,
          rtol=0.0,
        )
      }
    }
  })
}
