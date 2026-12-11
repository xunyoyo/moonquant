// Ported from QuantLib v1.44 test-suite/varianceoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 StatPro Italia srl

///|
test "varianceoption.cpp::testIntegralHeston" {
  @observe.with_saved_settings(fn() raise {
    let dc = @daycounters.Actual360::new().to_day_counter()
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let s0 = @quotes.make_quote_handle(1.0)
    let empty_dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
        curve : &@yield.YieldTermStructure,
      ) {
        @observe.Observable::node(curve)
      },
    )
    let risk_free_curve = @yield.FlatForward::with_rate(today, 0.0, dc)
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
        curve : &@yield.YieldTermStructure,
      ) {
        @observe.Observable::node(curve)
      },
    )
    risk_free.link_to(Some(risk_free_curve))
    let make_engine = fn(v0 : Double) raise {
      let process = @heston.HestonProcess::new(
        risk_free, empty_dividend, s0, v0, 2.0, 0.01, 0.1, -0.5,
      )
      IntegralHestonVarianceOptionEngine::new(process)
    }
    let maturity = today.add_days(540)
    let call = @instruments.PlainVanillaPayoff::new(@valuation.Call, 0.05)
    let option1 = VarianceOption::new(Some(call), 1.0, today, maturity)
    option1.set_pricing_engine(make_engine(2.0))
    let calculated1 = @valuation.Instrument::npv(option1)
    @testkit.assert_golden(calculated1, 0.9104619, atol=1.0e-7, rtol=0.0)
    let put = @instruments.PlainVanillaPayoff::new(@valuation.Put, 0.7)
    let option2 = VarianceOption::new(
      Some(put),
      1.0,
      today,
      today.add_days(360),
    )
    option2.set_pricing_engine(make_engine(1.5))
    let calculated2 = @valuation.Instrument::npv(option2)
    @testkit.assert_golden(calculated2, 0.0466796, atol=1.0e-7, rtol=0.0)
  })
}
