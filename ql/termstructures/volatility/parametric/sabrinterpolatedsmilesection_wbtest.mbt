// Ported from QuantLib v1.44 ql/termstructures/volatility/sabrinterpolatedsmilesection.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Cristina Duminuco
// Copyright (C) 2006 François du Vignaud
// Copyright (C) 2015 Peter Caspers

///|
fn sabr_smile_layers(
  section : SabrInterpolatedSmileSection,
) -> Array[&@volatility.SmileSection] raise @base.QlError {
  let spread = @quotes.make_quote_handle(0.0)
  let first = @volatility.SpreadedSmileSection::new(section, spread)
  let second = @volatility.SpreadedSmileSection::new(first, spread)
  [section, first, second]
}

///|
test "SABR value constructor owns strikes and volatilities before first calibration" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let strikes = [0.02, 0.03, 0.04, 0.05]
    let vols = [0.2, 0.2, 0.2]
    let section = SabrInterpolatedSmileSection::new(
      @time.Date::new(2026, 1, 1),
      0.03,
      strikes,
      false,
      0.2,
      vols,
      0.2,
      1.0,
      0.0,
      0.0,
      is_alpha_fixed=true,
      is_beta_fixed=true,
      is_nu_fixed=true,
      is_rho_fixed=true,
    )
    strikes[0] = 0.021
    vols[0] = 0.5
    assert_eq(section.min_strike(), 0.02)
    assert_true(section.max_error() < 1.0e-14)
    for layer in sabr_smile_layers(section) {
      assert_eq(layer.min_strike(), 0.02)
      assert_eq(layer.max_strike(), 0.04)
    }
  })
}

///|
test "SABR owns the handle array and observes the retained links" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let first = @quotes.SimpleQuote::new(Some(0.2))
    let retained = @quotes.quote_handle(first)
    let handles = [
      retained,
      @quotes.make_quote_handle(0.2),
      @quotes.make_quote_handle(0.2),
    ]
    let strikes = [0.02, 0.03, 0.04]
    let section = SabrInterpolatedSmileSection::with_handles(
      @time.Date::new(2026, 1, 1),
      @quotes.make_quote_handle(0.03),
      strikes,
      false,
      @quotes.make_quote_handle(0.2),
      handles,
      0.2,
      1.0,
      0.0,
      0.0,
      is_alpha_fixed=true,
      is_beta_fixed=true,
      is_nu_fixed=true,
      is_rho_fixed=true,
    )
    let layers = sabr_smile_layers(section)
    strikes[0] = 0.021
    handles[0] = @quotes.quote_handle(@quotes.SimpleQuote::new(None))
    assert_eq(section.min_strike(), 0.02)
    for layer in layers {
      assert_eq(layer.min_strike(), 0.02)
    }
    let revisions = layers.map(layer => {
      @observe.Observable::node(layer).verify()
    })
    handles[0].link_to(Some(@quotes.SimpleQuote::new(Some(0.9))))
    for i, layer in layers {
      assert_eq(@observe.Observable::node(layer).verify(), revisions[i])
    }
    first.reset()
    assert_eq(section.min_strike(), 0.03)
    for i, layer in layers {
      assert_true(@observe.Observable::node(layer).verify() > revisions[i])
      assert_eq(layer.min_strike(), 0.03)
    }
    retained.link_to(Some(@quotes.SimpleQuote::new(Some(0.6))))
    assert_true(section.max_error() > 0.39)
    for layer in layers {
      assert_eq(layer.min_strike(), 0.02)
    }
  })
}

///|
test "explicit SABR calculation rebuilds a valid cache through both entry points" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let quote = @quotes.SimpleQuote::new(Some(0.03))
    let forward = @quotes.quote_handle(quote)
    forward.link_to(Some(quote), register_as_observer=false)
    let section = SabrInterpolatedSmileSection::with_handles(
      @time.Date::new(2026, 1, 1),
      forward,
      [-0.01, 0.0, 0.01],
      true,
      @quotes.make_quote_handle(0.2),
      [0.0, 0.0, 0.0].map(@quotes.make_quote_handle),
      0.03,
      0.5,
      0.4,
      -0.3,
      is_alpha_fixed=true,
      is_beta_fixed=true,
      is_nu_fixed=true,
      is_rho_fixed=true,
    )
    let lazy_section : &@observe.LazyObjectBehavior = section
    let layers = sabr_smile_layers(section)
    assert_eq(section.atm_level(), 0.03)
    for i, next_forward in [0.035, 0.04, 0.045, 0.05, 0.055, 0.06] {
      let previous_forward = section.atm_level()
      quote.set_value(next_forward)
      assert_eq(section.atm_level(), previous_forward)
      match i {
        0 => section.perform_calculations()
        1 => lazy_section.perform_calculations()
        2 => lazy_section.recalculate()
        3 => section.update()
        4 => @volatility.SmileSection::update(section)
        _ => lazy_section.update()
      }
      let expected = sabr_volatility(
        0.03, next_forward, 1.0, 0.03, 0.5, 0.4, -0.3,
      )
      for layer in layers {
        assert_eq(layer.atm_level(), next_forward)
        assert_eq(layer.min_strike(), next_forward - 0.01)
        assert_eq(layer.max_strike(), next_forward + 0.01)
        assert_eq(layer.volatility(0.03), expected)
      }
    }
    quote.reset()
    let failed = Ok(lazy_section.perform_calculations()) catch {
      error => Err(error)
    }
    assert_true(failed is Err(@base.QlError::Failure("invalid SimpleQuote")))
    section.update()
    for layer in layers {
      let level = Ok(layer.atm_level()) catch { error => Err(error) }
      assert_true(level is Err(@base.QlError::Failure("invalid SimpleQuote")))
      assert_eq(layer.min_strike(), 0.06 - 0.01)
      assert_eq(layer.max_strike(), 0.06 + 0.01)
    }
    quote.set_value(0.065)
    lazy_section.recalculate()
    assert_eq(section.atm_level(), 0.065)
  })
}
