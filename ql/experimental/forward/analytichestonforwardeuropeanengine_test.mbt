// Ported from QuantLib v1.44 test-suite/forwardoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Jack Gillett
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
fn forward_heston_test_process(
  today : @time.Date,
  vol_of_vol : Double,
  spot~ : @observe.Handle[&@quotes.Quote] = @quotes.make_quote_handle(100.0),
) -> @heston.HestonProcess raise @base.QlError {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.01, day_counter)),
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.04, day_counter)),
  )
  @heston.HestonProcess::new(
    risk_free, dividend, spot, 0.060025, 1.0, 0.08, vol_of_vol, -0.93,
  )
}

///|
test "forward Heston characteristic function and propagator" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = forward_heston_test_process(today, 0.39)
    let engine = @forward.AnalyticHestonForwardEuropeanEngine::new(process)
    let chf = engine.forward_chf(process.s0(), process.v0())
    let at_zero = chf.chf(@complex.Complex::new(0.0), 0.5)
    @testkit.assert_close_fraction(at_zero.real(), 1.0, 1.0e-13)
    @testkit.assert_close_fraction(at_zero.imag(), 0.0, 1.0e-13)
    let density = engine.propagator(0.5, 0.04)
    assert_true(density > 0.0 && density.is_finite())
  })
}

///|
test "forward Heston engine enforces vol-of-vol lower bound" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let process = forward_heston_test_process(today, 0.1)
    let result = Ok(@forward.AnalyticHestonForwardEuropeanEngine::new(process)) catch {
      error => Err(error)
    }
    assert_true(result is Err(_))
  })
}

///|
test "forward Heston option keeps its cached NPV after a spot update" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let process = forward_heston_test_process(
      today,
      0.39,
      spot=@quotes.quote_handle(spot),
    )
    let engine = @forward.AnalyticHestonForwardEuropeanEngine::new(process)
    let option = @options.ForwardVanillaOption::new(
      1.0,
      today.add_period(@time.Period::new(6, @time.Months)),
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.0),
      @valuation.EuropeanExercise::new(
        today.add_period(@time.Period::new(1, @time.Years)),
      ),
    )
    option.set_pricing_engine(engine)
    let cached = @valuation.Instrument::npv(option)
    assert_true(cached > 0.0)
    let process_node = @observe.Observable::node(process)
    let engine_node = @observe.Observable::node(engine)
    let process_revision = process_node.verify()
    let engine_revision = engine_node.verify()
    spot.set_value(110.0)
    assert_true(process_node.verify() > process_revision)
    assert_eq(@valuation.Instrument::npv(option), cached)
    assert_eq(engine_node.verify(), engine_revision)
    @valuation.Instrument::recalculate(option)
    @testkit.assert_close_fraction(
      @valuation.Instrument::npv(option),
      1.1 * cached,
      1.0e-12,
    )
  })
}
