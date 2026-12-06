// Ported from QuantLib v1.44 test-suite/interpolatedsmilesection.cpp.

///|
fn linear_interp(
  x : Double,
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
) -> Double {
  if x2 == x1 {
    y1
  } else {
    y1 + (y2 - y1) * ((x - x1) / (x2 - x1))
  }
}

///|
test "interpolatedsmilesection.cpp::testInterpolationAndVariance" {
  let expiry = 0.25
  let sqrt_t = expiry.sqrt()
  let std_devs = [0.20 * sqrt_t, 0.15 * sqrt_t, 0.18 * sqrt_t]
  let section = InterpolatedSmileSection::new(
    expiry,
    [90.0, 100.0, 110.0],
    std_devs,
    95.0,
  )
  let expected_vol = linear_interp(
    95.0,
    90.0,
    std_devs[0] / sqrt_t,
    100.0,
    std_devs[1] / sqrt_t,
  )
  @testkit.assert_close_percent(
    section.volatility_impl(95.0),
    expected_vol,
    1.0e-12,
  )
  @testkit.assert_close_percent(
    section.variance_impl(95.0),
    expected_vol * expected_vol * expiry,
    1.0e-12,
  )
}

///|
test "interpolatedsmilesection.cpp::testExtrapolationWhenAllowed" {
  let expiry = 0.25
  let sqrt_t = expiry.sqrt()
  let std_devs = [0.20 * sqrt_t, 0.15 * sqrt_t, 0.18 * sqrt_t]
  let section = InterpolatedSmileSection::new(
    expiry,
    [90.0, 100.0, 110.0],
    std_devs,
    95.0,
  )
  @testkit.assert_close_percent(
    section.volatility_impl(80.0),
    linear_interp(80.0, 90.0, 0.20, 100.0, 0.15),
    1.0e-12,
  )
  @testkit.assert_close_percent(
    section.volatility_impl(120.0),
    linear_interp(120.0, 110.0, 0.18, 100.0, 0.15),
    1.0e-12,
  )
}

///|
test "interpolatedsmilesection.cpp::testHandlesUpdatePropagates" {
  let expiry = 0.25
  let sqrt_t = expiry.sqrt()
  let q0 = @quotes.SimpleQuote::new(Some(0.20 * sqrt_t))
  let q1 = @quotes.SimpleQuote::new(Some(0.15 * sqrt_t))
  let q2 = @quotes.SimpleQuote::new(Some(0.18 * sqrt_t))
  let atm = @quotes.SimpleQuote::new(Some(95.0))
  let section = InterpolatedSmileSection::with_handles(
    expiry,
    [80.0, 90.0, 100.0],
    [
      @quotes.quote_handle(q0),
      @quotes.quote_handle(q1),
      @quotes.quote_handle(q2),
    ],
    @quotes.quote_handle(atm),
  )
  let before = linear_interp(95.0, 90.0, 0.15, 100.0, 0.18)
  @testkit.assert_close_percent(section.volatility_impl(95.0), before, 1.0e-12)
  q1.set_value(0.20 * sqrt_t)
  let after = linear_interp(95.0, 90.0, 0.20, 100.0, 0.18)
  @testkit.assert_close_percent(section.volatility_impl(95.0), after, 1.0e-12)
}

///|
test "interpolatedsmilesection.cpp::testFlatStrikeExtrapolation" {
  let expiry = 0.25
  let sqrt_t = expiry.sqrt()
  let q0 = @quotes.SimpleQuote::new(Some(0.20 * sqrt_t))
  let q1 = @quotes.SimpleQuote::new(Some(0.15 * sqrt_t))
  let q2 = @quotes.SimpleQuote::new(Some(0.18 * sqrt_t))
  let atm = @quotes.SimpleQuote::new(Some(95.0))
  let section = InterpolatedSmileSection::with_handles(
    expiry,
    [90.0, 100.0, 110.0],
    [
      @quotes.quote_handle(q0),
      @quotes.quote_handle(q1),
      @quotes.quote_handle(q2),
    ],
    @quotes.quote_handle(atm),
    flat_strike_extrapolation=true,
  )
  @testkit.assert_close_percent(section.volatility_impl(85.0), 0.20, 1.0e-12)
  @testkit.assert_close_percent(section.volatility_impl(120.0), 0.18, 1.0e-12)
  q0.set_value(0.21 * sqrt_t)
  @testkit.assert_close_percent(section.volatility_impl(85.0), 0.21, 1.0e-12)
}

///|
test "flat strike extrapolation applies through SmileSection pricing methods" {
  let expiry = 0.25
  let sqrt_t = expiry.sqrt()
  let q0 = @quotes.SimpleQuote::new(Some(0.20 * sqrt_t))
  let q1 = @quotes.SimpleQuote::new(Some(0.15 * sqrt_t))
  let q2 = @quotes.SimpleQuote::new(Some(0.18 * sqrt_t))
  let atm = @quotes.SimpleQuote::new(Some(95.0))
  let section = InterpolatedSmileSection::with_handles(
    expiry,
    [90.0, 100.0, 110.0],
    [
      @quotes.quote_handle(q0),
      @quotes.quote_handle(q1),
      @quotes.quote_handle(q2),
    ],
    @quotes.quote_handle(atm),
    flat_strike_extrapolation=true,
  )
  @testkit.assert_close_percent(
    SmileSection::volatility(section, 85.0),
    0.20,
    1.0e-12,
  )
  @testkit.assert_close_percent(
    SmileSection::variance(section, 85.0),
    0.01,
    1.0e-12,
  )
  let flat = FlatSmileSection::with_exercise_time(
    expiry,
    0.20,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    atm_level=95.0,
  )
  @testkit.assert_close_percent(
    SmileSection::option_price(section, 85.0),
    SmileSection::option_price(flat, 85.0),
    1.0e-12,
  )
}

///|
test "interpolated smile accepts an interpolation factory and time configuration" {
  let backward_flat = @interpolations.InterpolationFactory::with_update_flag((
    x,
    y,
    update,
  ) => @interpolations.BackwardFlat::interpolate(x, y, update~))
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let section = InterpolatedSmileSection::new(
    1.0,
    [90.0, 100.0, 110.0],
    [0.20, 0.15, 0.18],
    100.0,
    interpolator=backward_flat,
    day_counter~,
    volatility_type=Normal,
    shift=0.25,
  )
  @testkit.assert_close_percent(section.volatility_impl(95.0), 0.15, 1.0e-12)
  assert_true(SmileSection::volatility_type(section) == Normal)
  assert_eq(SmileSection::shift(section), 0.25)
  assert_true(SmileSection::day_counter(section).equal(day_counter))

  let q0 = @quotes.SimpleQuote::new(Some(0.20))
  let q1 = @quotes.SimpleQuote::new(Some(0.15))
  let q2 = @quotes.SimpleQuote::new(Some(0.18))
  let atm = @quotes.SimpleQuote::new(Some(100.0))
  let handle_section = InterpolatedSmileSection::with_handles(
    1.0,
    [90.0, 100.0, 110.0],
    [
      @quotes.quote_handle(q0),
      @quotes.quote_handle(q1),
      @quotes.quote_handle(q2),
    ],
    @quotes.quote_handle(atm),
    interpolator=backward_flat,
    day_counter~,
    volatility_type=Normal,
    shift=0.25,
  )
  @testkit.assert_close_percent(
    handle_section.volatility_impl(95.0),
    0.15,
    1.0e-12,
  )
  assert_true(SmileSection::volatility_type(handle_section) == Normal)
  assert_eq(SmileSection::shift(handle_section), 0.25)
  assert_true(SmileSection::day_counter(handle_section).equal(day_counter))
}

///|
test "interpolated quote constructor defers reading an empty ATM handle" {
  let q0 = @quotes.SimpleQuote::new(Some(0.20))
  let q1 = @quotes.SimpleQuote::new(Some(0.15))
  let q2 = @quotes.SimpleQuote::new(Some(0.18))
  let atm_handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
    @observe.Observable::node(quote)
  })
  let section = InterpolatedSmileSection::with_handles(
    1.0,
    [90.0, 100.0, 110.0],
    [
      @quotes.quote_handle(q0),
      @quotes.quote_handle(q1),
      @quotes.quote_handle(q2),
    ],
    atm_handle,
  )
  @testkit.assert_close_percent(section.volatility_impl(95.0), 0.175, 1.0e-12)
  let linked_atm = @quotes.SimpleQuote::new(Some(95.0))
  atm_handle.link_to(Some(linked_atm))
  assert_eq(SmileSection::atm_level(section), 95.0)
  atm_handle.reset()
  @testkit.assert_close_percent(section.volatility_impl(95.0), 0.175, 1.0e-12)
  let atm_result : Result[Double, @base.QlError] = Ok(
    SmileSection::atm_level(section),
  ) catch {
    error => Err(error)
  }
  assert_true(atm_result is Err(_))
}

///|
test "interpolated variance follows a floating expiry as evaluation date moves" {
  @observe.with_saved_settings(fn() raise {
    let first = @time.Date::new(2025, 1, 1)
    let expiry = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(first))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let section = InterpolatedSmileSection::with_expiry_date(
      expiry,
      [90.0, 100.0, 110.0],
      [0.20, 0.20, 0.20],
      100.0,
      day_counter=dc,
    )
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 7, 2)))
    @testkit.assert_close_fraction(
      SmileSection::variance(section, 100.0),
      0.04 * 183.0 / 365.0,
      1.0e-12,
    )
  })
}

///|
test "interpolated smile copies strikes and freezes observed quotes" {
  let expiry = 1.0
  let strikes = [90.0, 100.0, 110.0]
  let std_devs = [0.20, 0.15, 0.18]
  let section = InterpolatedSmileSection::new(expiry, strikes, std_devs, 95.0)
  strikes[0] = 85.0
  assert_eq(section.min_strike(), 90.0)

  let q0 = @quotes.SimpleQuote::new(Some(0.20))
  let q1 = @quotes.SimpleQuote::new(Some(0.15))
  let q2 = @quotes.SimpleQuote::new(Some(0.18))
  let atm = @quotes.SimpleQuote::new(Some(95.0))
  let observed = InterpolatedSmileSection::with_handles(
    expiry,
    [90.0, 100.0, 110.0],
    [
      @quotes.quote_handle(q0),
      @quotes.quote_handle(q1),
      @quotes.quote_handle(q2),
    ],
    @quotes.quote_handle(atm),
  )
  @testkit.assert_close_percent(observed.volatility_impl(90.0), 0.20, 1.0e-12)
  observed.freeze()
  q0.set_value(0.25)
  @testkit.assert_close_percent(observed.volatility_impl(90.0), 0.20, 1.0e-12)
  observed.unfreeze()
  @testkit.assert_close_percent(observed.volatility_impl(90.0), 0.25, 1.0e-12)
}

///|
test "freezing before the first numeric smile calculation preserves zero cache" {
  let section = InterpolatedSmileSection::new(
    1.0,
    [90.0, 100.0, 110.0],
    [0.20, 0.15, 0.18],
    100.0,
  )
  section.freeze()
  assert_eq(SmileSection::volatility(section, 90.0), 0.0)
  section.unfreeze()
  @testkit.assert_close_percent(
    SmileSection::volatility(section, 90.0),
    0.20,
    1.0e-12,
  )
}

///|
test "explicit null ATM values fall back to the source section" {
  let source = FlatSmileSection::with_exercise_time(
    1.0,
    0.20,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    atm_level=100.0,
  )
  let atm_section = AtmSmileSection::new(source, atm=@base.null())
  let adjusted_section = AtmAdjustedSmileSection::new(source, atm=@base.null())
  let utils = SmileSectionUtils::new(source, atm=@base.null())
  assert_eq(SmileSection::atm_level(atm_section), 100.0)
  assert_eq(SmileSection::atm_level(adjusted_section), 100.0)
  assert_eq(utils.atm_level(), 100.0)
}

///|
test "interpolatedsmilesection.cpp::testErrorThrowingWhenNonSortedStrikes" {
  let result : Result[InterpolatedSmileSection, @base.QlError] = Ok(
    InterpolatedSmileSection::new(
      0.25,
      [90.0, 110.0, 100.0],
      [0.20 * 0.5, 0.15 * 0.5, 0.18 * 0.5],
      95.0,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(_))
}

///|
test "interpolatedsmilesection.cpp::testDigitalOptionPriceAtLargeStrikes" {
  let vol = 0.20
  let expected = 0.5 * @ql_math.erfc(0.5 * vol / @base.M_SQRT2)
  for atm in [1.0e2, 1.0e3, 1.0e6, 1.0e11] {
    let section = InterpolatedSmileSection::new(
      1.0,
      [0.9 * atm, atm, 1.1 * atm],
      [vol, vol, vol],
      atm,
    )
    @testkit.assert_close_fraction(
      SmileSection::digital_option_price(section, atm, option_type=Call),
      expected,
      1.0e-4,
    )
  }
}

///|
test "interpolatedsmilesection.cpp::testDensityAtLargeStrikes" {
  let vol = 0.20
  let d2 = -0.5 * vol
  for atm in [1.0e2, 2.5e3, 5.0e3, 3.8e4, 1.0e6, 1.0e11] {
    let section = InterpolatedSmileSection::new(
      1.0,
      [0.9 * atm, atm, 1.1 * atm],
      [vol, vol, vol],
      atm,
    )
    let expected = @base.M_1_SQRTPI /
      @base.M_SQRT2 *
      @core_math.exp(-0.5 * d2 * d2) /
      (atm * vol)
    @testkit.assert_close_fraction(
      SmileSection::density(section, atm),
      expected,
      1.0e-3,
    )
  }
}

///|
test "interpolatedsmilesection.cpp::testDensityHonoursExplicitGap" {
  let atm = 1.0e11
  let gap = 1.0e10
  let section = InterpolatedSmileSection::new(
    1.0,
    [0.9 * atm, atm, 1.1 * atm],
    [0.20, 0.20, 0.20],
    atm,
  )
  let expected = (
      SmileSection::option_price(section, atm - gap) -
      2.0 * SmileSection::option_price(section, atm) +
      SmileSection::option_price(section, atm + gap)
    ) /
    (gap * gap)
  @testkit.assert_close_fraction(
    SmileSection::density(section, atm, gap~),
    expected,
    1.0e-8,
  )
}
