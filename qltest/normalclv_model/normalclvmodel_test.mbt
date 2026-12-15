// Ported from QuantLib v1.44 test-suite/normalclvmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
fn normal_clv_process(
  today : @time.Date,
  spot_value : Double,
  risk_free_rate : Double,
  dividend_rate : Double,
  volatility : Double,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.make_quote_handle(spot_value)
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend.link_to(
    Some(@yield.FlatForward::with_rate(today, dividend_rate, day_counter)),
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, risk_free_rate, day_counter)),
  )
  let vol : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  vol.link_to(
    Some(
      @equityfx.BlackConstantVol::new(
        today,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        volatility,
        day_counter,
      ),
    ),
  )
  @equity.GeneralizedBlackScholesProcess::new(spot, dividend, risk_free, vol)
}

///|
test "normalclvmodel.cpp::testBSCumlativeDistributionFunction" {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let today = @time.Date::new(2016, 6, 22)
  let maturity = today.add_period(@time.Period::new(6, @time.Months))
  let process = normal_clv_process(today, 100.0, 0.1, 0.05, 0.25)
  let ou = @process_core.OrnsteinUhlenbeckProcess::new(0.0, 0.0)
  let model = @normalclv.NormalCLVModel::new(process, ou, [], 5)
  let reference = @fdm_models.BSMRNDCalculator::new(process)
  let t = day_counter.year_fraction(today, maturity)
  let tolerance = 1.0e5 * @base.QL_EPSILON
  for strike in 10..<400 {
    if strike % 10 == 0 {
      let x = strike.to_double()
      @testkit.assert_golden(
        model.cdf(maturity, x),
        reference.cdf(@math.ln(x), t),
        atol=tolerance,
        rtol=0.0,
      )
    }
  }
}

///|
test "normalclvmodel.cpp::testHestonCumlativeDistributionFunction" {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let today = @time.Date::new(2016, 6, 22)
  let maturity = today.add_period(@time.Period::new(1, @time.Years))
  let spot = @quotes.make_quote_handle(100.0)
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.1, day_counter)),
  )
  let process = @heston.HestonProcess::new(
    risk_free, dividend, spot, 0.01, 2.0, 0.09, 0.4, -0.75,
  )
  let heston_model = @equity_models.HestonModel::new(process)
  let heston_model_handle : @observe.Handle[@equity_models.HestonModel] = @observe.Handle::new(model => {
      @observe.Observable::node(model)
    },
  )
  heston_model_handle.link_to(Some(heston_model))
  let heston_vol = @equityfx_models.HestonBlackVolSurface::new(
    heston_model_handle,
  )
  let heston_vol_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  heston_vol_handle.link_to(Some(heston_vol))
  let bs_process = @equity.GeneralizedBlackScholesProcess::new(
    spot, dividend, risk_free, heston_vol_handle,
  )
  let ou = @process_core.OrnsteinUhlenbeckProcess::new(0.0, 0.0)
  let model = @normalclv.NormalCLVModel::new(bs_process, ou, [], 5)
  let reference = @fdm_models.HestonRNDCalculator::new(process)
  let t = day_counter.year_fraction(today, maturity)
  for strike in 10..<400 {
    if (strike - 10) % 25 == 0 {
      let x = strike.to_double()
      @testkit.assert_golden(
        model.cdf(maturity, x),
        reference.cdf(@math.ln(x), t),
        atol=1.0e-6,
        rtol=0.0,
      )
    }
  }
}

///|
test "normalclvmodel.cpp::testIllustrative1DExample" {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let today = @time.Date::new(2016, 6, 22)
  let spot_value = 1.0
  let spot = @quotes.make_quote_handle(spot_value)
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)),
  )
  dividend.link_to(Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)))
  let sabr_surface = @experimental_volatility.SABRVolTermStructure::new(
    0.2, 0.5, 0.2, -0.9, spot_value, 0.03, today, day_counter,
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
      @observe.Observable::node(surface)
    },
  )
  volatility.link_to(Some(sabr_surface))
  let bs_process = @equity.GeneralizedBlackScholesProcess::new(
    spot, dividend, risk_free, volatility,
  )
  let ou = @process_core.OrnsteinUhlenbeckProcess::new(
    1.3,
    0.25,
    x0=1.0,
    level=0.1,
  )
  let maturity_dates = [18, 90, 180, 360, 720].map(days => today.add_days(days))
  let model = @normalclv.NormalCLVModel::new(bs_process, ou, maturity_dates, 4)
  let g = model.g()
  let maturities = [maturity_dates[0], maturity_dates[2], maturity_dates[4]]
  let expected_x = [
    [1.070, 0.984, 0.903, 0.817],
    [0.879, 0.668, 0.472, 0.261],
    [0.528, 0.282, 0.052, -0.194],
  ]
  let expected_s = [
    [1.104, 1.035, 0.969, 0.895],
    [1.328, 1.122, 0.911, 0.668],
    [1.657, 1.283, 0.854, 0.339],
  ]
  let collocation_nodes = [2.3344, 0.7420, -0.7420, -2.3344]
  for i in 0..<maturities.length() {
    let t = day_counter.year_fraction(today, maturities[i])
    let x = model.collocationPointsX(maturities[i])
    let s = model.collocationPointsY(maturities[i])
    let expectation = @processes.StochasticProcess1D::expectation(
      ou,
      0.0,
      ou.x0(),
      t,
    )
    let std_deviation = @processes.StochasticProcess1D::std_deviation(
      ou,
      0.0,
      ou.x0(),
      t,
    )
    for j in 0..<collocation_nodes.length() {
      @testkit.assert_golden(x[j], expected_x[i][j], atol=0.001, rtol=0.0)
      @testkit.assert_golden(s[j], expected_s[i][j], atol=0.001, rtol=0.0)
      @testkit.assert_golden(
        g(t, expectation + std_deviation * collocation_nodes[j]),
        expected_s[i][j],
        atol=0.001,
        rtol=0.0,
      )
    }
  }
}

///|
test "normalclvmodel.cpp::testMonteCarloBSOptionPricing" {
  let today = @time.Date::new(2016, 6, 22)
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity = today.add_period(@time.Period::new(1, @time.Years))
    let t = day_counter.year_fraction(today, maturity)
    let strike = 110.0
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, strike)
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let speed = 2.3
    let level = 100.0
    let sigma = 0.35
    let x0 = 100.0
    let process = normal_clv_process(today, x0, 0.1, 0.04, 0.25)
    let ou = @process_core.OrnsteinUhlenbeckProcess::new(
      speed,
      sigma,
      x0~,
      level~,
    )
    let maturities = [
      today.add_period(@time.Period::new(6, @time.Months)),
      maturity,
    ]
    let model = @normalclv.NormalCLVModel::new(process, ou, maturities, 8)
    let g = model.g()
    let random = @randomnumbers.low_discrepancy().make_sequence_generator(
      1,
      seed=23455UL,
    )
    let statistics = @statistics.GeneralStatistics::new()
    for _ in 0..<32767 {
      let dw = random.next_sequence().value[0]
      let ou_t = @processes.StochasticProcess1D::evolve(ou, 0.0, x0, t, dw)
      let underlying = g(t, ou_t)
      statistics.add(@valuation.Payoff::evaluate(payoff, underlying))
    }
    let risk_free_curve = process.risk_free_rate().get()
    let calculated = statistics.mean() * risk_free_curve.discount(maturity)
    let option = @options.VanillaOption::new(payoff, exercise)
    let analytic_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    option.set_pricing_engine(analytic_engine)
    let expected = @valuation.Instrument::npv(option)
    @testkit.assert_golden(calculated, expected, atol=0.01, rtol=0.0)
    let clv_payoff = ClvModelPayoff::{ payoff, g, t, }
    let fdm_option = @options.VanillaOption::new(clv_payoff, exercise)
    let fdm_engine = @finitedifferences.FdOrnsteinUhlenbeckVanillaEngine::new(
      ou,
      risk_free_curve,
      t_grid=50,
      x_grid=800,
    )
    fdm_option.set_pricing_engine(fdm_engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(fdm_option),
      expected,
      atol=0.01,
      rtol=0.0,
    )
  })
}

///|
test "normalclvmodel.cpp::testMoustacheGraph" {
  let today = @time.Date::new(2016, 8, 5)
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter()
    let maturity_date = today.add_period(@time.Period::new(1, @time.Years))
    let maturity = day_counter.year_fraction(today, maturity_date)
    let spot_value = 100.0
    let spot = @quotes.make_quote_handle(spot_value)
    let risk_free_rate = 0.02
    let dividend_rate = 0.01
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    risk_free.link_to(
      Some(@yield.FlatForward::with_rate(today, risk_free_rate, day_counter)),
    )
    dividend.link_to(
      Some(@yield.FlatForward::with_rate(today, dividend_rate, day_counter)),
    )
    let heston_process = @heston.HestonProcess::new(
      risk_free, dividend, spot, 0.09, 1.0, 0.06, 0.8, -0.8,
    )
    let heston_model = @equity_models.HestonModel::new(heston_process)
    let heston_handle : @observe.Handle[@equity_models.HestonModel] = @observe.Handle::new(model => {
        @observe.Observable::node(model)
      },
    )
    heston_handle.link_to(Some(heston_model))
    let heston_surface = @equityfx_models.HestonBlackVolSurface::new(
      heston_handle,
    )
    let heston_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
        @observe.Observable::node(surface)
      },
    )
    heston_volatility.link_to(Some(heston_surface))
    let heston_bs_process = @equity.GeneralizedBlackScholesProcess::new(
      spot, dividend, risk_free, heston_volatility,
    )
    let call_payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      spot_value,
    )
    let exercise = @valuation.EuropeanExercise::new(maturity_date)
    let vanilla_option = @options.VanillaOption::new(call_payoff, exercise)
    let heston_engine = @vanilla_heston.AnalyticHestonEngine::new(heston_model)
    vanilla_option.set_pricing_engine(heston_engine)
    let market_price = @valuation.Instrument::npv(vanilla_option)
    let flat_volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(surface => {
        @observe.Observable::node(surface)
      },
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    flat_volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today,
          calendar,
          heston_process.theta().sqrt(),
          day_counter,
        ),
      ),
    )
    let flat_process = @equity.GeneralizedBlackScholesProcess::new(
      spot, dividend, risk_free, flat_volatility,
    )
    let vol_quote = @quotes.SimpleQuote::new(None)
    let implied_process = @implied_vol.ImpliedVolatilityHelper::clone(
      flat_process, vol_quote,
    )
    let implied_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(
      implied_process,
    )
    let implied_binding = @valuation.EngineBinding::new(
      implied_engine,
      @instruments.OneAssetOptionEngine::core(implied_engine),
      args => @valuation.OptionInstrument::setup_arguments(vanilla_option, args),
      _ => (),
    )
    let implied_volatility = @implied_vol.ImpliedVolatilityHelper::calculate(
      implied_binding, vol_quote, market_price, 1.0e-4, 100, 1.0e-7, 4.0,
    )
    flat_volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          today, calendar, implied_volatility, day_counter,
        ),
      ),
    )
    let ou = @process_core.OrnsteinUhlenbeckProcess::new(
      -0.8,
      0.15,
      x0=100.0,
      level=100.0,
    )
    let mut next_maturity = today.add_period(@time.Period::new(2, @time.Weeks))
    let maturities = [next_maturity]
    while next_maturity < maturity_date {
      next_maturity = next_maturity.add_period(
        @time.Period::new(2, @time.Weeks),
      )
      maturities.push(next_maturity)
    }
    let model = @normalclv.NormalCLVModel::new(
      heston_bs_process, ou, maturities, 8,
    )
    let g = model.g()
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      0.0,
      1.0,
    )
    let barrier_engine = @barrier.AnalyticDoubleBarrierBinaryEngine::new(
      flat_process,
    )
    let risk_free_curve = risk_free.get()
    let steps = 200
    let brownian_bridge = @browniangenerators.SobolBrownianBridgeRsg::new(
      1, steps,
    )
    let time_grid = @lattice.TimeGrid::new(maturity, steps)
    let ou_process : &@processes.StochasticProcess1D = ou
    let ou_as_process = ou_process.stochastic_process_1d_as_process()
    let path_generator = @montecarlo.PathGenerator::with_time_grid(
      ou_as_process, time_grid, brownian_bridge, false,
    )
    // The first and last rows of the source's 18-barrier grid (K0064).
    let barrier_rows = [(10.0, 0.0093023407), (95.0, 0.0023821554)]
    let statistics = barrier_rows.map(_ => @statistics.GeneralStatistics::new())
    let lower_barriers = barrier_rows.map(row => {
      (spot_value - row.0).max(1.0e-2)
    })
    let upper_barriers = barrier_rows.map(row => spot_value + row.0)
    let analytical_prices = Array::makei(barrier_rows.length(), index => {
      let option = @options.DoubleBarrierOption::new(
        @instruments.KnockOut,
        lower_barriers[index],
        upper_barriers[index],
        0.0,
        payoff,
        exercise,
      )
      option.set_pricing_engine(barrier_engine)
      @valuation.Instrument::npv(option)
    })
    let discount_factor = risk_free_curve.discount(maturity_date)
    for _ in 0..<100000 {
      let path = path_generator.next().value
      let touched = Array::make(barrier_rows.length(), false)
      let mut underlying = 0.0
      for step in 1..<=steps {
        let t = time_grid.at(step)
        underlying = g(t, path.value(step))
        for index in 0..<barrier_rows.length() {
          if underlying <= lower_barriers[index] ||
            underlying >= upper_barriers[index] {
            touched[index] = true
          }
        }
      }
      for index in 0..<barrier_rows.length() {
        let value = if touched[index] {
          0.0
        } else {
          discount_factor * @valuation.Payoff::evaluate(payoff, underlying)
        }
        statistics[index].add(value)
      }
    }
    for index, (_, expected) in barrier_rows {
      @testkit.assert_golden(
        statistics[index].mean() - analytical_prices[index],
        expected,
        atol=1.0e-5,
        rtol=0.0,
      )
    }
  })
}

///|
priv struct ClvModelPayoff {
  payoff : @instruments.PlainVanillaPayoff
  g : (Double, Double) -> Double raise
  t : Double
}

///|
impl @valuation.Payoff for ClvModelPayoff with fn name(self) {
  @valuation.Payoff::name(self.payoff)
}

///|
impl @valuation.Payoff for ClvModelPayoff with fn description(self) {
  @valuation.Payoff::description(self.payoff)
}

///|
impl @valuation.Payoff for ClvModelPayoff with fn evaluate(self, x) raise {
  @valuation.Payoff::evaluate(self.payoff, (self.g)(self.t, x))
}

///|
impl @valuation.Payoff for ClvModelPayoff with fn publish_self(self) {
  @instruments.publish_striked_type_payoff(self)
}

///|
impl @instruments.TypePayoff for ClvModelPayoff with fn type_payoff_base(self) {
  @instruments.TypePayoff::type_payoff_base(self.payoff)
}

///|
impl @instruments.StrikedTypePayoff for ClvModelPayoff with fn striked_type_payoff_base(
  self,
) {
  @instruments.StrikedTypePayoff::striked_type_payoff_base(self.payoff)
}
