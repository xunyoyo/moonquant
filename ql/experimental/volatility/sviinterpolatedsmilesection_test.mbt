// Ported from QuantLib v1.44 ql/experimental/volatility/sviinterpolatedsmilesection.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
test "sviinterpolatedsmilesection updates strike range after forward quote changes" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let forward = @quotes.SimpleQuote::new(Some(0.05))
    let atm_vol = @quotes.SimpleQuote::new(Some(0.20))
    let vol1 = @quotes.SimpleQuote::new(Some(0.19))
    let vol2 = @quotes.SimpleQuote::new(Some(0.21))
    let section = SviInterpolatedSmileSection::with_handles(
      @time.Date::new(2026, 1, 2),
      @quotes.quote_handle(forward),
      [-0.01, 0.01],
      true,
      @quotes.quote_handle(atm_vol),
      [@quotes.quote_handle(vol1), @quotes.quote_handle(vol2)],
      0.02,
      0.4,
      0.3,
      -0.2,
      0.0,
      true,
      true,
      true,
      true,
      true,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::min_strike(section),
      0.04,
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::max_strike(section),
      0.06,
      atol=1.0e-14,
      rtol=0.0,
    )

    forward.set_value(0.055)
    @testkit.assert_golden(
      SviInterpolatedSmileSection::min_strike(section),
      0.045,
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::max_strike(section),
      0.065,
      atol=1.0e-14,
      rtol=0.0,
    )
  })
}

///|
test "sviinterpolatedsmilesection observes ATM handle linked after construction" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let atm_handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
      @observe.Observable::node(quote)
    })
    let section = SviInterpolatedSmileSection::with_handles(
      @time.Date::new(2026, 1, 2),
      @quotes.make_quote_handle(100.0),
      [-20.0, -10.0, 0.0, 10.0, 20.0],
      true,
      atm_handle,
      [0.03, 0.01, 0.0, 0.01, 0.03].map(vol => @quotes.make_quote_handle(vol)),
      0.01,
      0.05,
      0.2,
      0.0,
      0.0,
      false,
      true,
      true,
      true,
      true,
    )
    let atm_quote = @quotes.SimpleQuote::new(Some(0.20))
    let atm_quote_for_handle : &@quotes.Quote = atm_quote
    atm_handle.link_to(Some(atm_quote_for_handle))
    let initial_a = SviInterpolatedSmileSection::a(section)
    atm_quote.set_value(0.25)
    let updated_a = SviInterpolatedSmileSection::a(section)
    assert_true(updated_a != initial_a)
  })
}

///|
test "sviinterpolatedsmilesection fits lazily and preserves frozen interpolation" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let forward = 100.0
    let strikes = [80.0, 90.0, 100.0, 110.0, 120.0]
    let vols = strikes.map(strike => {
      let x = @core_math.ln(strike / forward)
      svi_total_variance(0.03, 0.05, 0.2, 0.0, 0.0, x).sqrt()
    })
    let vol_quotes = vols.map(vol => @quotes.SimpleQuote::new(Some(vol)))
    let section = SviInterpolatedSmileSection::with_handles(
      @time.Date::new(2026, 1, 2),
      @quotes.make_quote_handle(forward),
      strikes,
      false,
      @quotes.make_quote_handle(0.2),
      vol_quotes.map(quote => @quotes.quote_handle(quote)),
      0.01,
      0.05,
      0.2,
      0.0,
      0.0,
      false,
      true,
      true,
      true,
      true,
    )
    assert_false(@observe.LazyObjectBehavior::is_calculated(section))
    @testkit.assert_golden(
      @vol_base.SmileSection::volatility(section, forward),
      0.2,
      atol=1.0e-5,
      rtol=0.0,
    )
    let cached_volatility = @vol_base.SmileSection::volatility(section, forward)
    @observe.LazyObjectBehavior::freeze(section)
    vol_quotes[2].set_value(vols[2] + 0.01)
    SviInterpolatedSmileSection::update(section)
    @testkit.assert_golden(
      @vol_base.SmileSection::volatility(section, forward),
      cached_volatility,
      atol=0.0,
      rtol=0.0,
    )

    @observe.LazyObjectBehavior::unfreeze(section)
    assert_true(
      @vol_base.SmileSection::volatility(section, forward) != cached_volatility,
    )
  })
}

///|
test "sviinterpolatedsmilesection refits after evaluation date changes" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let forward = 100.0
    let strikes = [80.0, 90.0, 100.0, 110.0, 120.0]
    let vols = strikes.map(strike => {
      let x = @core_math.ln(strike / forward)
      svi_total_variance(0.03, 0.05, 0.2, 0.0, 0.0, x).sqrt()
    })
    let section = SviInterpolatedSmileSection::new(
      @time.Date::new(2026, 1, 2),
      forward,
      strikes,
      false,
      0.2,
      vols,
      0.01,
      0.05,
      0.2,
      0.0,
      0.0,
      false,
      true,
      true,
      true,
      true,
    )
    let initial_a = SviInterpolatedSmileSection::a(section)
    @observe.Settings::set(evaluation_date=Some(reference.add_days(90)))
    let rolled_a = SviInterpolatedSmileSection::a(section)
    assert_true(rolled_a != initial_a)
  })
}

///|
test "sviinterpolatedsmilesection keeps strikes available while frozen before fit" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let section = SviInterpolatedSmileSection::new(
      @time.Date::new(2026, 1, 2),
      100.0,
      [80.0, 100.0, 120.0],
      false,
      0.2,
      [0.25, 0.20, 0.24],
      0.01,
      0.05,
      0.2,
      0.0,
      0.0,
      false,
      true,
      true,
      true,
      true,
    )
    @observe.LazyObjectBehavior::freeze(section)
    @testkit.assert_golden(
      SviInterpolatedSmileSection::min_strike(section),
      80.0,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::max_strike(section),
      120.0,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::a(section),
      0.01,
      atol=0.0,
      rtol=0.0,
    )
    let failed = Ok(
      SviInterpolatedSmileSection::volatility_impl(section, 100.0),
    ) catch {
      error => Err(error)
    }
    assert_true(failed is Err(_))
    @testkit.assert_golden(
      SviInterpolatedSmileSection::atm_level(section),
      100.0,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::b(section),
      0.05,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::sigma(section),
      0.2,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::rho(section),
      0.0,
      atol=0.0,
      rtol=0.0,
    )
    @testkit.assert_golden(
      SviInterpolatedSmileSection::m(section),
      0.0,
      atol=0.0,
      rtol=0.0,
    )
  })
}

///|
test "sviinterpolatedsmilesection direct interpolation refreshes expiry" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let section = SviInterpolatedSmileSection::new(
      @time.Date::new(2026, 1, 2),
      100.0,
      [80.0, 90.0, 100.0, 110.0, 120.0],
      false,
      0.2,
      [0.25, 0.22, 0.20, 0.21, 0.23],
      0.01,
      0.05,
      0.2,
      0.0,
      0.0,
      false,
      true,
      true,
      true,
      true,
    )
    let _ = SviInterpolatedSmileSection::volatility_impl(section, 100.0)
    let initial_expiry = 1.0
    @observe.Settings::set(evaluation_date=Some(reference.add_days(90)))
    section.create_interpolation()
    let expected_expiry = @time.Date::new(2026, 1, 2)
      .days_since(reference.add_days(90))
      .to_double() /
      365.0
    @testkit.assert_golden(
      section.interpolation_.unwrap().expiry(),
      expected_expiry,
      atol=1.0e-14,
      rtol=0.0,
    )
    assert_true(section.interpolation_.unwrap().expiry() != initial_expiry)
  })
}

///|
test "sviinterpolatedsmilesection rebuild uses updated vega weighting" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let section = SviInterpolatedSmileSection::new(
      @time.Date::new(2026, 1, 2),
      100.0,
      [80.0, 90.0, 100.0, 110.0, 120.0],
      false,
      0.2,
      [0.26, 0.23, 0.20, 0.21, 0.25],
      0.01,
      0.05,
      0.2,
      0.0,
      0.0,
      false,
      false,
      true,
      true,
      true,
      vega_weighted=true,
    )
    let _ = SviInterpolatedSmileSection::min_strike(section)
    SviInterpolatedSmileSection::set_vega_weighted(section, false)
    section.create_interpolation()
    assert_false(section.vega_weighted_)
    assert_true(section.interpolation_.is_some())
  })
}

///|
test "sviinterpolatedsmilesection accepts an unlinked forward handle" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 2)))
    let forward : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
      @observe.Observable::node(quote)
    })
    let section = SviInterpolatedSmileSection::with_handles(
      @time.Date::new(2026, 1, 2),
      forward,
      [-0.01, 0.01],
      true,
      @quotes.make_quote_handle(0.20),
      [@quotes.make_quote_handle(0.19), @quotes.make_quote_handle(0.21)],
      0.02,
      0.4,
      0.3,
      -0.2,
      0.0,
      true,
      true,
      true,
      true,
      true,
    )
    assert_false(@observe.LazyObjectBehavior::is_calculated(section))
    let linked_forward : &@quotes.Quote = @quotes.SimpleQuote::new(Some(0.05))
    forward.link_to(Some(linked_forward))
    assert_true(SviInterpolatedSmileSection::min_strike(section) > 0.0)
  })
}
