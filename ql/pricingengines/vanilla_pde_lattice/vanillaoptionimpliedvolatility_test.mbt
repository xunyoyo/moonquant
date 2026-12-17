// Ported from QuantLib v1.44 test-suite/hestonslvmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl

///|
test "vanillaoptionimpliedvolatility.cpp::testVanillaOptionImpliedVolatilityRecovery" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2016, 1, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@time.Period::new(1, @time.Years))
    let spot = @quotes.make_quote_handle(100.0)
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    dividend.link_to(Some(@yield.FlatForward::with_rate(today, 0.01, dc)))
    risk_free.link_to(Some(@yield.FlatForward::with_rate(today, 0.02, dc)))
    let vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
        @observe.Observable::node(surface)
      },
    )
    vol.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
          0.25,
          dc,
        ),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      spot, dividend, risk_free, vol,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let option = @options.VanillaOption::new(payoff, exercise)
    let engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    option.set_pricing_engine(engine)
    let price = @valuation.Instrument::npv(option)
    @testkit.assert_golden(
      @vanilla_pde_lattice.vanilla_option_implied_volatility(
        option,
        price,
        process,
        accuracy=1.0e-8,
      ),
      0.25,
      atol=1.0e-6,
      rtol=0.0,
    )
  })
}
