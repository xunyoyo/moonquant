///|
test "both ZABR smile constructors retain the selected evaluation when fitting" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let expiry = @time.Date::new(2026, 1, 1)
    let forward = 0.03
    let strikes = [0.025, 0.03, 0.04]
    let params = [0.08, 0.7, 0.2, -0.3, 1.0]
    let evaluations : Array[@zabr.ZabrEvaluation] = [
      ZabrShortMaturityLognormal,
      ZabrShortMaturityNormal,
      ZabrLocalVolatility,
    ]
    for evaluation in evaluations {
      let reference = @zabr.ZabrSmileSection::with_exercise_time(
        1.0, forward, params, evaluation,
      )
      let vols = [ for strike in strikes => reference.volatility_impl(strike) ]
      let values = @zabr.ZabrInterpolatedSmileSection::new(
        expiry,
        forward,
        strikes,
        false,
        0.0,
        vols,
        params[0],
        params[1],
        params[2],
        params[3],
        params[4],
        evaluation~,
        is_alpha_fixed=true,
        is_beta_fixed=true,
        is_nu_fixed=true,
        is_rho_fixed=true,
        is_gamma_fixed=true,
        vega_weighted=false,
      )
      let first_vol = @quotes.SimpleQuote::new(Some(vols[0]))
      let handles = @zabr.ZabrInterpolatedSmileSection::with_handles(
        expiry,
        @quotes.make_quote_handle(forward),
        strikes,
        false,
        @quotes.make_quote_handle(0.0),
        [
          @quotes.quote_handle(first_vol),
          @quotes.make_quote_handle(vols[1]),
          @quotes.make_quote_handle(vols[2]),
        ],
        params[0],
        params[1],
        params[2],
        params[3],
        params[4],
        evaluation~,
        is_alpha_fixed=true,
        is_beta_fixed=true,
        is_nu_fixed=true,
        is_rho_fixed=true,
        is_gamma_fixed=true,
        vega_weighted=false,
      )
      for section in [values, handles] {
        assert_true(section.max_error() < 1.0e-12)
        let smile : &@volatility.SmileSection = section
        let strike = 0.035
        @testkit.assert_golden(
          smile.volatility(strike),
          reference.volatility_impl(strike),
          atol=1.0e-12,
          rtol=0.0,
        )
      }
      first_vol.set_value(vols[0] + 0.01)
      @testkit.assert_golden(handles.max_error(), 0.01, atol=1.0e-12, rtol=0.0)
      @testkit.assert_golden(
        handles.volatility_impl(0.035),
        reference.volatility_impl(0.035),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "both ZABR smile constructors reach the full finite-difference mesher" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let expiry = @time.Date::new(2026, 1, 1)
    let forward = 0.03
    let strikes = [0.025, 0.03, 0.04]
    let vols = [0.2, 0.2, 0.2]
    // Zero nu is valid for ZABR but collapses the full FD volatility grid.
    // Its mesher rejects the interval before the PDE solve.
    let values = @zabr.ZabrInterpolatedSmileSection::new(
      expiry,
      forward,
      strikes,
      false,
      0.0,
      vols,
      0.08,
      0.7,
      0.0,
      -0.3,
      1.0,
      evaluation=ZabrFullFd,
    )
    let handles = @zabr.ZabrInterpolatedSmileSection::with_handles(
      expiry,
      @quotes.make_quote_handle(forward),
      strikes,
      false,
      @quotes.make_quote_handle(0.0),
      vols.map(@quotes.make_quote_handle),
      0.08,
      0.7,
      0.0,
      -0.3,
      1.0,
      evaluation=ZabrFullFd,
    )
    for section in [values, handles] {
      let smile : &@volatility.SmileSection = section
      let result = Ok(smile.volatility(forward)) catch { error => Err(error) }
      assert_true(
        result
        is Err(@base.QlError::Requirement("end must be larger than start")),
      )
    }
  })
}

///|
test "ZABR strike bounds use current quotes through SmileSection" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let expiry = @time.Date::new(2026, 1, 1)
    let forward = @observe.Handle::new(quote => @observe.Observable::node(quote))
    let middle = @observe.Handle::new(quote => @observe.Observable::node(quote))
    let atm = @observe.Handle::new(quote => @observe.Observable::node(quote))
    let low = @quotes.SimpleQuote::new(None)
    let high = @quotes.SimpleQuote::new(None)
    let section = @zabr.ZabrInterpolatedSmileSection::with_handles(
      expiry,
      forward,
      [-10.0, 0.0, 10.0],
      true,
      atm,
      [@quotes.quote_handle(low), middle, @quotes.quote_handle(high)],
      0.2,
      1.0,
      0.2,
      -0.3,
      1.0,
      is_alpha_fixed=true,
      is_beta_fixed=true,
      is_nu_fixed=true,
      is_rho_fixed=true,
      is_gamma_fixed=true,
    )
    let smile : &@volatility.SmileSection = section
    let spread = @quotes.make_quote_handle(0.0)
    let first = @volatility.SpreadedSmileSection::new(smile, spread)
    let second = @volatility.SpreadedSmileSection::new(first, spread)
    let layers : Array[&@volatility.SmileSection] = [smile, first, second]
    let assert_bounds = fn(lower : Double, upper : Double) raise {
      for layer in layers {
        assert_eq(layer.min_strike(), lower)
        assert_eq(layer.max_strike(), upper)
      }
      assert_eq(section.min_strike(), lower)
      assert_eq(section.max_strike(), upper)
    }
    assert_true(
      (Ok(section.min_strike()) catch { error => Err(error) }) is Err(_),
    )
    let forward_quote = @quotes.SimpleQuote::new(Some(100.0))
    forward.link_to(Some(forward_quote))
    assert_true(
      (Ok(section.max_strike()) catch { error => Err(error) }) is Err(_),
    )
    middle.link_to(Some(@quotes.SimpleQuote::new(None)))
    assert_true(
      (Ok(section.volatility_impl(100.0)) catch { error => Err(error) })
      is Err(@base.QlError::Requirement(_)),
    )
    middle.link_to(Some(@quotes.SimpleQuote::new(Some(0.0))))
    assert_true(
      (Ok(section.min_strike()) catch { error => Err(error) }) is Err(_),
    )
    let atm_quote = @quotes.SimpleQuote::new(Some(0.2))
    atm.link_to(Some(atm_quote))
    low.set_value(0.0)
    high.set_value(0.0)
    assert_bounds(90.0, 110.0)
    let previous_error = section.max_error()
    atm_quote.set_value(0.5)
    assert_bounds(90.0, 110.0)
    assert_true(section.max_error() > previous_error + 0.1)
    atm_quote.set_value(0.2)
    assert_bounds(90.0, 110.0)

    forward_quote.set_value(105.0)
    assert_eq(second.max_strike(), 115.0)
    assert_bounds(95.0, 115.0)
    low.reset()
    assert_eq(second.min_strike(), 105.0)
    assert_bounds(105.0, 115.0)
    high.reset()
    assert_eq(second.max_strike(), 105.0)
    assert_bounds(105.0, 105.0)
    middle.reset()
    assert_true(
      (Ok(section.min_strike()) catch { error => Err(error) }) is Err(_),
    )
    assert_true(
      (Ok(section.max_strike()) catch { error => Err(error) }) is Err(_),
    )
    for layer in layers {
      assert_eq(layer.min_strike(), 0.0)
      assert_eq(layer.max_strike(), 0.0)
    }
    middle.link_to(Some(@quotes.SimpleQuote::new(Some(0.0))))
    let manual_forward = @quotes.SimpleQuote::new(Some(110.0))
    forward.link_to(Some(manual_forward), register_as_observer=false)
    assert_bounds(110.0, 110.0)
    let lazy : &@observe.LazyObjectBehavior = section
    for i, next_forward in [111.0, 112.0, 113.0, 114.0, 115.0, 116.0] {
      manual_forward.set_value(next_forward)
      assert_bounds(next_forward - 1.0, next_forward - 1.0)
      match i {
        0 => section.update()
        1 => smile.update()
        2 => lazy.update()
        3 => lazy.recalculate()
        4 => section.perform_calculations()
        _ => lazy.perform_calculations()
      }
      assert_bounds(next_forward, next_forward)
    }
  })
}

///|
test "failed ZABR bounds use the valid strikes at construction before any fit" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    for floating in [false, true] {
      let forward = @quotes.SimpleQuote::new(Some(100.0))
      let low = @quotes.SimpleQuote::new(None)
      let high = @quotes.SimpleQuote::new(Some(0.2))
      let middle = @quotes.make_quote_handle(0.2)
      let strikes = if floating {
        [-10.0, 0.0, 10.0]
      } else {
        [90.0, 100.0, 110.0]
      }
      let section = @zabr.ZabrInterpolatedSmileSection::with_handles(
        @time.Date::new(2026, 1, 1),
        @quotes.quote_handle(forward),
        strikes,
        floating,
        @quotes.make_quote_handle(0.0),
        [@quotes.quote_handle(low), middle, @quotes.quote_handle(high)],
        0.2,
        1.0,
        0.2,
        -0.3,
        1.0,
        is_alpha_fixed=true,
        is_beta_fixed=true,
        is_nu_fixed=true,
        is_rho_fixed=true,
        is_gamma_fixed=true,
      )
      let smile : &@volatility.SmileSection = section
      let spread = @quotes.make_quote_handle(0.0)
      let first = @volatility.SpreadedSmileSection::new(smile, spread)
      let second = @volatility.SpreadedSmileSection::new(first, spread)
      let layers : Array[&@volatility.SmileSection] = [smile, first, second]
      low.set_value(0.2)
      high.reset()
      forward.set_value(105.0)
      for layer in layers {
        assert_eq(layer.min_strike(), if floating { 95.0 } else { 90.0 })
        assert_eq(layer.max_strike(), if floating { 105.0 } else { 100.0 })
      }
      middle.reset()
      for layer in layers {
        assert_eq(layer.min_strike(), 100.0)
        assert_eq(layer.max_strike(), 110.0)
      }
    }
  })
}

///|
test "empty ZABR value samples are reported on first calculation" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let section = @zabr.ZabrInterpolatedSmileSection::new(
      @time.Date::new(2026, 1, 1),
      0.03,
      [],
      false,
      0.0,
      [],
      0.08,
      0.7,
      0.2,
      -0.3,
      1.0,
    )
    assert_true(
      (Ok(section.min_strike()) catch { error => Err(error) })
      is Err(@base.QlError::Requirement(_)),
    )
    let smile : &@volatility.SmileSection = section
    assert_eq(smile.min_strike(), 0.0)
    assert_eq(smile.max_strike(), 0.0)
  })
}

///|
test "frozen ZABR variance uses the current evaluation date" {
  @observe.with_saved_settings(() => {
    let january = @time.Date::new(2025, 1, 1)
    let july = @time.Date::new(2025, 7, 1)
    let expiry = @time.Date::new(2026, 1, 1)
    let strikes = [90.0, 110.0]
    let vols = [0.2, 0.2]
    for use_handles in [false, true] {
      @observe.Settings::set(evaluation_date=Some(january))
      let forward = @quotes.make_quote_handle(100.0)
      let section = if use_handles {
        @zabr.ZabrInterpolatedSmileSection::with_handles(
          expiry,
          forward,
          strikes,
          false,
          @quotes.make_quote_handle(0.0),
          vols.map(@quotes.make_quote_handle),
          0.2,
          1.0,
          0.2,
          -0.3,
          1.0,
          is_alpha_fixed=true,
          is_beta_fixed=true,
          is_nu_fixed=true,
          is_rho_fixed=true,
          is_gamma_fixed=true,
        )
      } else {
        @zabr.ZabrInterpolatedSmileSection::new(
          expiry,
          100.0,
          strikes,
          false,
          0.0,
          vols,
          0.2,
          1.0,
          0.2,
          -0.3,
          1.0,
          is_alpha_fixed=true,
          is_beta_fixed=true,
          is_nu_fixed=true,
          is_rho_fixed=true,
          is_gamma_fixed=true,
        )
      }
      let smile : &@volatility.SmileSection = section
      let lazy : &@observe.LazyObjectBehavior = section
      let strike = 100.0
      let vol = section.volatility_impl(strike)
      assert_true(vol > 0.0)
      lazy.freeze()
      forward.reset()
      let spread = @quotes.make_quote_handle(0.0)
      let first = @volatility.SpreadedSmileSection::new(smile, spread)
      let second = @volatility.SpreadedSmileSection::new(first, spread)
      let layers : Array[&@volatility.SmileSection] = [smile, first, second]
      let queries : Array[() -> Double raise] = [
        fn() raise { section.variance_impl(strike) },
        fn() raise { smile.variance_impl(strike) },
      ]
      for layer in layers {
        queries.push(fn() raise { layer.variance(strike) })
      }
      for explicit_update in [false, true] {
        for variance in queries {
          // Each entry point is the first reader after the date changes.
          @observe.Settings::set(evaluation_date=Some(january))
          assert_eq(smile.exercise_time(), 1.0)
          @observe.Settings::set(evaluation_date=Some(july))
          if explicit_update {
            lazy.update()
          }
          @testkit.assert_golden(
            variance(),
            vol * vol * (184.0 / 365.0),
            atol=1.0e-14,
            rtol=0.0,
          )
          assert_eq(section.volatility_impl(strike), vol)
        }
      }
    }
  })
}

///|
test "ZABR bound fallbacks require every quote used by calibration" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2025, 1, 1)))
    let empty = @observe.Handle::new(quote => @observe.Observable::node(quote))
    let forward = @quotes.make_quote_handle(100.0)
    let vol = @quotes.make_quote_handle(0.2)
    let unreadable = @quotes.make_derived_quote(vol, fn(_) raise {
      @base.ql_fail("volatility unavailable")
    })
    assert_true(unreadable.is_valid())
    let failing_vol = @quotes.quote_handle(unreadable)
    for
      (strikes, floating, fwd, atm, second_vol) in [
        ([-10.0, 10.0], true, forward, empty, vol),
        ([90.0, 110.0], false, empty, vol, vol),
        ([90.0, 110.0], false, forward, vol, failing_vol),
      ] {
      let section = @zabr.ZabrInterpolatedSmileSection::with_handles(
        @time.Date::new(2026, 1, 1),
        fwd,
        strikes,
        floating,
        atm,
        [vol, second_vol],
        0.2,
        1.0,
        0.2,
        -0.3,
        1.0,
        is_alpha_fixed=true,
        is_beta_fixed=true,
        is_nu_fixed=true,
        is_rho_fixed=true,
        is_gamma_fixed=true,
      )
      assert_true((Ok(section.min_strike()) catch { e => Err(e) }) is Err(_))
      assert_true((Ok(section.max_strike()) catch { e => Err(e) }) is Err(_))
      let smile : &@volatility.SmileSection = section
      let spread = @quotes.make_quote_handle(0.0)
      let first = @volatility.SpreadedSmileSection::new(smile, spread)
      let second = @volatility.SpreadedSmileSection::new(first, spread)
      let layers : Array[&@volatility.SmileSection] = [smile, first, second]
      for layer in layers {
        assert_eq(layer.min_strike(), 0.0)
        assert_eq(layer.max_strike(), 0.0)
      }
    }
  })
}
