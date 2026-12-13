// Ported from QuantLib v1.44 test-suite/batesmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2008 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
fn bates_yield_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn bates_flat_rate(
  rate : Double,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  bates_yield_handle(
    @yield.FlatForward::with_settlement_days_rate(
      0, calendar, rate, day_counter,
    ),
  )
}

///|
// Represent the C++ BatesProcess-to-HestonProcess upcast for the real MC engine.
priv struct BatesMcProcess(@heston.BatesProcess)

///|
impl @observe.Observable for BatesMcProcess with fn node(self) {
  @processes.StochasticProcess::node(self.0)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn base(self) {
  @processes.StochasticProcess::base(self.0)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn size(self) {
  @processes.StochasticProcess::size(self.0)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn factors(self) {
  @processes.StochasticProcess::factors(self.0)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn initial_values(
  self,
) raise {
  @processes.StochasticProcess::initial_values(self.0)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn drift(
  self,
  time,
  state,
) raise {
  @processes.StochasticProcess::drift(self.0, time, state)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn diffusion(
  self,
  time,
  state,
) raise {
  @processes.StochasticProcess::diffusion(self.0, time, state)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn evolve(
  self,
  time,
  state,
  dt,
  dw,
) raise {
  @processes.StochasticProcess::evolve(self.0, time, state, dt, dw)
}

///|
impl @processes.StochasticProcess for BatesMcProcess with fn time(self, date) raise {
  @processes.StochasticProcess::time(self.0, date)
}

///|
impl @vanilla_mc.MCHestonProcess for BatesMcProcess with fn risk_free_rate(self) {
  self.0.risk_free_rate()
}

///|
test "batesmodel.cpp::testAnalyticAndMcVsJumpDiffusion" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::todays_date()
    @observe.Settings::set(evaluation_date=Some(settlement))
    let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let risk_free = bates_flat_rate(0.1, dc)
    let dividend = bates_flat_rate(0.04, dc)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let spot = @quotes.make_quote_handle(100.0)
    let v0 = 0.0433
    let vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    vol.link_to(
      Some(
        @equityfx.BlackConstantVol::with_reference_date_quote(
          settlement,
          calendar,
          @quotes.make_quote_handle(v0.sqrt()),
          dc,
        ),
      ),
    )
    let intensity = @quotes.make_quote_handle(2.0)
    let mean = @quotes.make_quote_handle(-0.2)
    let jump_vol = @quotes.make_quote_handle(0.2)
    let process = @heston.BatesProcess::new(
      risk_free,
      dividend,
      spot,
      v0,
      0.5,
      v0,
      1.0e-4,
      0.0,
      intensity.get().value(),
      mean.get().value(),
      jump_vol.get().value(),
    )
    let analytic = @heston_engine.BatesEngine::new(
      @equity_models.BatesModel::new(process),
      integration_order=160,
    )
    let mc_tol = 0.1
    let mc = @vanilla_mc.MakeMCEuropeanHestonEngine::new(
        BatesMcProcess(process),
      )
      .with_steps_per_year(2)
      .with_antithetic_variate()
      .with_absolute_tolerance(mc_tol)
      .with_seed(1234UL)
      .operator()
    let merton = @vanilla_analytic.JumpDiffusionEngine::new(
      @equity.Merton76Process::new(
        spot, dividend, risk_free, vol, intensity, mean, jump_vol,
      ),
      relative_accuracy=1.0e-10,
      max_iterations=1000,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 95.0)
    for years in [1, 3, 5] {
      let expiry = settlement.add_period(@time.Period::new(years, @time.Years))
      let exercise = @valuation.EuropeanExercise::new(expiry)
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(analytic)
      let calculated = @valuation.Instrument::npv(option)
      option.set_pricing_engine(mc)
      let mc_calculated = @valuation.Instrument::npv(option)
      // QuantLib's EuropeanOption specializes VanillaOption with this exercise.
      let merton_option = @options.VanillaOption::new(payoff, exercise)
      merton_option.set_pricing_engine(merton)
      let expected = @valuation.Instrument::npv(merton_option)
      @testkit.assert_close_fraction(calculated, expected, 2.0e-8)
      @testkit.assert_golden(
        mc_calculated,
        expected,
        atol=3.0 * mc_tol,
        rtol=0.0,
      )
    }
  })
}

///|
test "batesmodel.cpp::testAnalyticVsMCPricing" {
  @observe.with_saved_settings(fn() raise {
    let settlement = @time.Date::new(2007, 3, 30)
    @observe.Settings::set(evaluation_date=Some(settlement))
    let dc = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let expiry = @time.Date::new(2012, 3, 30)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let heston_models = [
      // v0, kappa, theta, sigma, rho, r, q
      (0.04, 1.5, 0.04, 0.3, -0.9, 0.025, 0.0), // 't Hout case 1
      (0.0625, 5.0, 0.16, 0.9, 0.1, 0.1, 0.0), // Ikonen-Toivanen
      (0.16, 1.0, 0.16, 2.0, -0.8, 0.0, 0.0), // Kahl-Jaeckel
      (0.07, 2.0, 0.04, 0.55, -0.8, 0.03, 0.035), // Equity case
    ]
    for (v0, kappa, theta, sigma, rho, r, q) in heston_models {
      let process = @heston.BatesProcess::new(
        bates_flat_rate(r, dc),
        bates_flat_rate(q, dc),
        @quotes.make_quote_handle(100.0),
        v0,
        kappa,
        theta,
        sigma,
        rho,
        2.0,
        -0.2,
        0.1,
      )
      let mc_tolerance = 0.5
      let mc = @vanilla_mc.MakeMCEuropeanHestonEngine::new(
          BatesMcProcess(process),
        )
        .with_steps_per_year(20)
        .with_antithetic_variate()
        .with_absolute_tolerance(mc_tolerance)
        .with_seed(1234UL)
        .operator()
      let model = @equity_models.BatesModel::new(process)
      let fd = @vanilla_pde_lattice.FdBatesVanillaEngine::new(
        model,
        t_grid=50,
        x_grid=100,
        v_grid=30,
      )
      let analytic = @heston_engine.BatesEngine::new(
        model,
        integration_order=160,
      )
      let option = @options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(mc)
      let calculated = @valuation.Instrument::npv(option)
      option.set_pricing_engine(analytic)
      let expected = @valuation.Instrument::npv(option)
      option.set_pricing_engine(fd)
      let fd_calculated = @valuation.Instrument::npv(option)
      @testkit.assert_golden(
        calculated,
        expected,
        atol=3.0 * mc_tolerance,
        rtol=0.0,
      )
      @testkit.assert_golden(fd_calculated, expected, atol=0.2, rtol=0.0)
    }
  })
}
