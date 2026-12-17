// Ported from QuantLib v1.44 test-suite/hestonslvmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014, 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2014, 2015 Klaus Spanderen

///|
test "hestonslvmodel.cpp::testSquareRootZeroFlowBC" {
  @test_observe.with_saved_settings(fn() raise {
    let kappa = 1.0
    let theta = 0.4
    let sigma = 0.8
    let v_0 = 0.1
    let t = 1.0
    let vmin = 0.0005
    let h = 0.0001
    let expected = [
      [0.000548, -0.000245, -0.005657, -0.001167, -0.000024],
      [-0.000595, -0.000701, -0.003296, -0.000883, -0.000691],
      [-0.001277, -0.001320, -0.003128, -0.001399, -0.001318],
      [-0.001979, -0.002002, -0.003425, -0.002047, -0.002001],
      [-0.002715, -0.002730, -0.003920, -0.002760, -0.002730],
    ]
    let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
      v_0, kappa, theta, sigma,
    )
    let tol = 0.000002
    for i in 0..<5 {
      let v = vmin + i.to_double() * 0.001
      let vm2 = v - 2.0 * h
      let vm1 = v - h
      let v0 = v
      let v1 = v + h
      let v2 = v + 2.0 * h
      let pm2 = rnd.pdf(vm2, t)
      let pm1 = rnd.pdf(vm1, t)
      let p0 = rnd.pdf(v0, t)
      let p1 = rnd.pdf(v1, t)
      let p2 = rnd.pdf(v2, t)
      let drift = (kappa * (v0 - theta) + sigma * sigma / 2.0) * p0
      let flow_sym2 = sigma * sigma * v0 / (4.0 * h) * (p1 - pm1) + drift
      let flow_sym4 = sigma *
        sigma *
        v0 /
        (24.0 * h) *
        (-p2 + 8.0 * p1 - 8.0 * pm1 + pm2) +
        drift
      let fwd1 = sigma * sigma * v0 / (2.0 * h) * (p1 - p0) + drift
      let fwd2 = sigma * sigma * v0 / (4.0 * h) * (4.0 * p1 - 3.0 * p0 - p2) +
        drift
      let fwd3 = sigma *
        sigma *
        v0 /
        (12.0 * h) *
        (-p2 + 6.0 * p1 - 3.0 * p0 - 2.0 * pm1) +
        drift
      @testkit.assert_golden(flow_sym2, expected[i][0], atol=tol, rtol=0.0)
      @testkit.assert_golden(flow_sym4, expected[i][1], atol=tol, rtol=0.0)
      @testkit.assert_golden(fwd1, expected[i][2], atol=tol, rtol=0.0)
      @testkit.assert_golden(fwd2, expected[i][3], atol=tol, rtol=0.0)
      @testkit.assert_golden(fwd3, expected[i][4], atol=tol, rtol=0.0)
    }
  })
}

///|
test "hestonslvmodel.cpp::testTransformedZeroFlowBC" {
  @test_observe.with_saved_settings(fn() raise {
    let kappa = 1.0
    let theta = 0.4
    let sigma = 2.0
    let v_grid = 100
    let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
      theta, kappa, theta, sigma,
    )
    let q_min = 0.01
    let q_max = 0.99
    let dq = (q_max - q_min) / (v_grid - 1).to_double()
    let locations = Array::makei(v_grid, i => {
      rnd.stationary_invcdf(q_min + i.to_double() * dq)
    })
    let mesher = @test_grid.FdmMesherComposite::one(
      @test_grid.Predefined1dMesher::new(locations),
    )
    let v = @test_grid.FdmMesher::locations(mesher, 0)
    let p = @test_linear_algebra.QlArray::new(v_grid)
    for i in 0..<v_grid {
      p.set(i, rnd.stationary_pdf(v.at(i)))
    }
    let alpha = 1.0 - 2.0 * kappa * theta / (sigma * sigma)
    let q = v.pow(alpha) * p
    for i in 0..<(v_grid / 2) {
      let hm = v.at(i + 1) - v.at(i)
      let hp = v.at(i + 2) - v.at(i + 1)
      let eta = 1.0 / (hm * (hm + hp) * hp)
      let a = -eta * ((hm + hp) * (hm + hp) - hm * hm)
      let b = eta * (hm + hp) * (hm + hp)
      let c = -eta * hm * hm
      let df = a * q.at(i) + b * q.at(i + 1) + c * q.at(i + 2)
      let flow = 0.5 * sigma * sigma * v.at(i) * df + kappa * v.at(i) * q.at(i)
      @testkit.assert_golden(flow, 0.0, atol=1.0e-6, rtol=0.0)
    }
  })
}

///|
test "hestonslvmodel.cpp::testSquareRootFokkerPlanckFwdEquation" {
  @test_observe.with_saved_settings(fn() raise {
    let kappa = 1.2
    let theta = 0.4
    let sigma = 0.7
    let v0 = theta
    let alpha = 1.0 - 2.0 * kappa * theta / (sigma * sigma)
    let maturity = 1.0
    let x_grid = 1001
    let t_grid = 500
    let vol = sigma * (theta / (2.0 * kappa)).sqrt()
    let upper_bound = theta + 6.0 * vol
    let lower_bound = (theta - 6.0 * vol).max(0.0002)
    let mesher_1d = @test_grid.Uniform1dMesher::new(
      lower_bound, upper_bound, x_grid,
    )
    let mesher = @test_grid.FdmMesherComposite::one(mesher_1d)
    let x = @test_grid.FdmMesher::locations(mesher, 0)
    let op = @test_fdm.FdmSquareRootFwdOp::new(mesher, kappa, theta, sigma, 0)
    let dt = maturity / t_grid.to_double()
    let n = 5
    let p = @test_linear_algebra.QlArray::new(x_grid)
    let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
      v0, kappa, theta, sigma,
    )
    for i in 0..<p.length() {
      p.set(i, rnd.pdf(x.at(i), n.to_double() * dt))
    }
    let q = x.pow(alpha) * p
    let evolver = @test_schemes.DouglasScheme::new(0.5, op)
    evolver.set_step(dt)
    let mut t = (n + 1).to_double() * dt
    while t <= maturity + 20.0 * @test_base.QL_EPSILON {
      evolver.step(p, t)
      evolver.step(q, t)
      t = t + dt
    }
    let tol = 0.002
    for i in 0..<x.length() {
      let expected = rnd.pdf(x.at(i), maturity)
      @testkit.assert_golden(p.at(i), expected, atol=tol, rtol=0.0)
    }
  })
}

///|
fn slv_evolve_stationary(
  mesher : @test_grid.FdmMesherComposite,
  density : @test_linear_algebra.QlArray,
  kappa : Double,
  theta : Double,
  sigma : Double,
  transform : @test_fdm.TransformationType,
) -> Unit raise {
  let op = @test_fdm.FdmSquareRootFwdOp::new(
    mesher,
    kappa,
    theta,
    sigma,
    0,
    transform~,
  )
  let evolver = @test_schemes.DouglasScheme::new(0.5, op)
  let dt = 0.01
  evolver.set_step(dt)
  for i in 1..<=100 {
    evolver.step(density, i.to_double() * dt)
  }
}

///|
test "hestonslvmodel.cpp::testSquareRootEvolveWithStationaryDensity" {
  @test_observe.with_saved_settings(fn() raise {
    let kappa = 2.5
    let theta = 0.2
    let eps = 0.01
    for sigma = 0.2; sigma < 2.01; sigma = sigma + 0.1 {
      let alpha = 1.0 - 2.0 * kappa * theta / (sigma * sigma)
      let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
        theta, kappa, theta, sigma,
      )
      let mesher = @test_grid.FdmMesherComposite::one(
        @test_grid.Uniform1dMesher::new(
          rnd.stationary_invcdf(eps),
          rnd.stationary_invcdf(1.0 - eps),
          100,
        ),
      )
      let v = mesher.locations(0)
      let powers = v.pow(alpha)
      let p = @test_linear_algebra.QlArray::new(v.length())
      let transform : @test_fdm.TransformationType = if sigma < 0.75 {
        Plain
      } else {
        Power
      }
      for i in 0..<v.length() {
        p[i] = rnd.stationary_pdf(v[i])
        if transform is Power {
          p[i] = p[i] * powers[i]
        }
      }
      slv_evolve_stationary(mesher, p, kappa, theta, sigma, transform)
      if transform is Power {
        for i in 0..<v.length() {
          p[i] = p[i] * (1.0 / powers[i])
        }
      }
      let spline = @test_interp.CubicNaturalSpline::new(
        v.iter().collect(),
        (powers * p).iter().collect(),
      )
      let integral = @slv_integrals.GaussLobattoIntegral::new(1000000, 1.0e-6)
      let mass = @slv_integrals.Integrator::call(
        integral,
        x => spline.call(x, allow_extrapolation=true) * @math.pow(x, -alpha),
        v.front(),
        v.back(),
      )
      @testkit.assert_golden(mass, 1.0 - 2.0 * eps, atol=0.005, rtol=0.0)
    }
  })
}

///|
test "hestonslvmodel.cpp::testSquareRootLogEvolveWithStationaryDensity" {
  @test_observe.with_saved_settings(fn() raise {
    let kappa = 2.5
    let theta = 0.2
    let eps = 0.01
    for sigma = 0.2; sigma < 2.01; sigma = sigma + 0.1 {
      let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
        theta, kappa, theta, sigma,
      )
      let lower = rnd.stationary_invcdf(eps).max(0.001)
      let low_eps = rnd.stationary_cdf(0.001).max(eps)
      let upper = rnd.stationary_invcdf(1.0 - eps)
      let mesher = @test_grid.FdmMesherComposite::one(
        @test_grid.Uniform1dMesher::new(@math.ln(lower), @math.ln(upper), 1000),
      )
      let z = mesher.locations(0)
      let p = @test_linear_algebra.QlArray::new(z.length())
      let alpha = 2.0 * kappa * theta / (sigma * sigma)
      let beta = alpha / theta
      let log_gamma = @slv_dist.GammaFunction::new().log_value(alpha)
      for i in 0..<z.length() {
        p[i] = @math.pow(beta, alpha) *
          @math.exp(z[i] * alpha) *
          @math.exp(-beta * @math.exp(z[i]) - log_gamma)
      }
      slv_evolve_stationary(mesher, p, kappa, theta, sigma, Log)
      let simpson = @slv_integrals.DiscreteSimpsonIntegral::new()
      let mass = @test_grid.FdmMesherIntegral::new(mesher, (x, y) => {
        simpson.call(x, y)
      }).integrate(p)
      @testkit.assert_golden(mass, 1.0 - eps - low_eps, atol=0.005, rtol=0.0)
    }
  })
}

///|
fn[T : @test_observe.Observable] slv_handle(
  value : T,
) -> @test_observe.Handle[T] raise {
  let handle = @test_observe.Handle::new(x => @test_observe.Observable::node(x))
  handle.link_to(Some(value))
  handle
}

///|
fn slv_fixed_local_vol(
  model : @test_equity_models.HestonModel,
  grid : @test_lattice.TimeGrid,
) -> &@test_equityfx.LocalVolTermStructure raise {
  let process = model.process()
  let black : &@test_equityfx.BlackVolTermStructure = @slv_surfaces.HestonBlackVolSurface::new(
    slv_handle(model),
    cpx_log_formula=AndersenPiterbarg,
    integration=@slv_integrals.FourierIntegration::gauss_laguerre(
      integration_order=32,
    ),
  )
  let local : &@test_equityfx.LocalVolTermStructure = @test_equityfx.NoExceptLocalVolSurface::with_underlying_quote(
    slv_handle(black),
    process.risk_free_rate(),
    process.dividend_yield(),
    process.s0(),
    process.theta().sqrt(),
  )
  let risk_free = process.risk_free_rate().get()
  let rnd = @test_fdm.LocalVolRNDCalculator::with_time_grid(
    process.s0().get(),
    risk_free,
    process.dividend_yield().get(),
    local,
    grid,
  )
  let expiries = Array::makei(grid.size() - 1, i => grid.at(i + 1))
  let strikes = expiries.map(t => {
    rnd.mesher(t).locations().map(x => @math.exp(x))
  })
  let matrix = @test_linear_algebra.Matrix::new(
    strikes[0].length(),
    expiries.length(),
  )
  for i in 0..<expiries.length() {
    for j in 0..<strikes[i].length() {
      matrix.set(
        (j, i),
        local.local_vol_time(expiries[i], strikes[i][j], extrapolate=true),
      )
    }
  }
  @test_equityfx.FixedLocalVolSurface::with_times_and_strike_grids(
    @test_curvebase.TermStructure::reference_date(risk_free),
    expiries,
    strikes,
    matrix,
    @test_curvebase.TermStructure::day_counter(risk_free),
  )
}

///|
test "hestonslvmodel.cpp::testMoustacheGraph" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2016, 1, 5)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let maturity = today.add_period(@test_time.Period::new(1, Years))
    let s0 = 100.0
    let theta = 0.06
    let sigma = 0.8
    let process = fdheston_test_process(
      today, dc, s0, 0.02, 0.01, 0.09, 1.0, theta, sigma, -0.8,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let exercise = @test_valuation.EuropeanExercise::new(maturity)
    let option = @test_options.VanillaOption::new(
      @test_instruments.PlainVanillaPayoff::new(Call, s0),
      exercise,
    )
    option.set_pricing_engine(
      @test_vanilla_heston.AnalyticHestonEngine::new(model),
    )
    fn black_process(
      vol : Double,
    ) -> @test_equity.GeneralizedBlackScholesProcess raise {
      @test_equity.GeneralizedBlackScholesProcess::new(
        process.s0(),
        process.dividend_yield(),
        process.risk_free_rate(),
        haug_vol_curve(today, @test_quotes.SimpleQuote::new(Some(vol)), dc),
      )
    }
    let implied = @test_vanilla_pde_lattice.vanilla_option_implied_volatility(
      option,
      @test_valuation.Instrument::npv(option),
      black_process(theta.sqrt()),
    )
    let analytic = @barrier.AnalyticDoubleBarrierBinaryEngine::new(
      black_process(implied),
    )
    let expiries = []
    for expiry = today.add_days(7)
        expiry <= maturity
        expiry = expiry.add_days(7) {
      expiries.push(dc.year_fraction(today, expiry))
    }
    let local = slv_fixed_local_vol(
      model,
      @test_lattice.TimeGrid::from_iter(expiries.iter()),
    )
    let modified = @test_equity_models.HestonModel::new(
      @test_heston.HestonProcess::new(
        process.risk_free_rate(),
        process.dividend_yield(),
        process.s0(),
        0.09,
        1.0,
        theta,
        0.90 * sigma,
        -0.8,
      ),
    )
    let factory = @slv_brownian.SobolBrownianGeneratorFactory::new(
      Diagonal,
      seed=1234UL,
      direction_integers=JoeKuoD7,
    )
    let leverage = @test_equity_models.HestonSLVMCModel::new(
        slv_handle(local),
        slv_handle(modified),
        factory,
        maturity,
        time_steps_per_year=182,
        n_bins=100,
        calibration_paths=20000,
      )
      .leverage_function()
      .unwrap()
    let fd = @barrier.FdHestonDoubleBarrierEngine::new(
      modified,
      t_grid=51,
      x_grid=101,
      v_grid=31,
      damping_steps=0,
      scheme_desc=@test_solvers.FdmSchemeDesc::hundsdorfer(),
      leverage_fct=Some(leverage),
    )
    let expected = [
      0.0334, 0.1141, 0.1319, 0.0957, 0.0464, 0.0058, -0.0192, -0.0293, -0.0297,
      -0.0251, -0.0192, -0.0134, -0.0084, -0.0045, -0.0015, 0.0005, 0.0017, 0.0020,
    ]
    for i in 0..<expected.length() {
      let dist = 10.0 + 5.0 * i.to_double()
      let barrier = @test_options.DoubleBarrierOption::new(
        KnockOut,
        (s0 - dist).max(0.01),
        s0 + dist,
        0.0,
        @test_instruments.CashOrNothingPayoff::new(Call, 0.0, 1.0),
        exercise,
      )
      barrier.set_pricing_engine(analytic)
      let bs_price = @test_valuation.Instrument::npv(barrier)
      barrier.set_pricing_engine(fd)
      @testkit.assert_golden(
        @test_valuation.Instrument::npv(barrier) - bs_price,
        expected[i],
        atol=0.01,
        rtol=0.0,
      )
    }
  })
}

///|
test "hestonslvmodel.cpp::testBarrierPricingViaHestonLocalVol" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2015, 11, 5)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let s0 = 100.0
    let r = 0.1
    let q = 0.025
    let heston_process = fdheston_test_process(
      today, dc, s0, r, q, 0.19, 2.0, 0.09, 0.8, -0.75,
    )
    let model = @test_equity_models.HestonModel::new(heston_process)
    let surface : &@test_equityfx.BlackVolTermStructure = @slv_surfaces.HestonBlackVolSurface::new(
      slv_handle(model),
    )
    let local_vol = @test_equityfx.LocalVolSurface::new(
      slv_handle(surface),
      heston_process.risk_free_rate(),
      heston_process.dividend_yield(),
      s0,
    )
    let heston_engine = @test_vanilla_heston.AnalyticHestonEngine::new(
      model,
      integration_order=164,
    )
    let strikes = [50.0, 75.0, 100.0, 125.0, 150.0, 200.0, 400.0]
    let maturities = [
      @test_time.Period::new(1, Months),
      @test_time.Period::new(2, Months),
      @test_time.Period::new(3, Months),
      @test_time.Period::new(4, Months),
      @test_time.Period::new(5, Months),
      @test_time.Period::new(6, Months),
      @test_time.Period::new(9, Months),
      @test_time.Period::new(1, Years),
      @test_time.Period::new(18, Months),
      @test_time.Period::new(2, Years),
      @test_time.Period::new(3, Years),
      @test_time.Period::new(5, Years),
    ]
    for strike in strikes {
      for period in maturities {
        let expiry = today.add_period(period)
        let t = dc.year_fraction(today, expiry)
        let implied = @test_equityfx.BlackVolTermStructure::black_vol_time(
          surface,
          t,
          strike,
          extrapolate=true,
        )
        let black_process = @test_equity.GeneralizedBlackScholesProcess::new(
          heston_process.s0(),
          heston_process.dividend_yield(),
          heston_process.risk_free_rate(),
          haug_vol_curve(
            today,
            @test_quotes.SimpleQuote::new(Some(implied)),
            dc,
          ),
        )
        let analytic_engine = @test_vanilla_analytic.AnalyticEuropeanEngine::new(
          black_process,
        )
        let exercise = @test_valuation.EuropeanExercise::new(expiry)
        let option_type = if s0 < strike {
          @test_valuation.Call
        } else {
          @test_valuation.Put
        }
        let payoff = @test_instruments.PlainVanillaPayoff::new(
          option_type, strike,
        )
        let local_engine = @test_vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
          black_process,
          t_grid=201,
          x_grid=801,
          damping_steps=0,
          scheme_desc=@test_solvers.FdmSchemeDesc::douglas(),
          local_vol=true,
        )
        let option = @test_options.VanillaOption::new(payoff, exercise)
        option.set_pricing_engine(analytic_engine)
        let analytic = @test_valuation.Instrument::npv(option)
        option.set_pricing_engine(heston_engine)
        let heston = @test_valuation.Instrument::npv(option)
        option.set_pricing_engine(local_engine)
        let local = @test_valuation.Instrument::npv(option)
        @testkit.assert_golden(analytic, heston, atol=0.001, rtol=0.0)
        @testkit.assert_golden(analytic, local, atol=0.001, rtol=0.0)
      }
    }
  })
}

///|
fn slv_fokker_planck_price_1d(
  mesher : @test_grid.FdmMesherComposite,
  op : &@test_grid.FdmLinearOpComposite,
  payoff : &@test_valuation.Payoff,
  x0 : Double,
  maturity : Double,
  t_grid : Int32,
) -> Double raise {
  let x = @test_grid.FdmMesher::locations(mesher, 0)
  let p = @test_linear_algebra.QlArray::new(x.length())
  @test_base.ql_require(
    x.length() > 3 && x.at(1) <= x0 && x.at(x.length() - 2) >= x0,
    "insufficient mesher",
  )
  let mut upper = 1
  while upper < x.length() && x.at(upper) <= x0 {
    upper = upper + 1
  }
  let lower = upper - 1
  if @ql_math.close_enough(x.at(upper), x0) {
    let dx = (x.at(upper + 1) - x.at(upper - 1)) / 2.0
    p.set(upper, 1.0 / dx)
  } else if @ql_math.close_enough(x.at(lower), x0) {
    let dx = (x.at(lower + 1) - x.at(lower - 1)) / 2.0
    p.set(lower, 1.0 / dx)
  } else {
    let dx = x.at(upper) - x.at(lower)
    let lower_p = (x.at(upper) - x0) / dx
    let upper_p = (x0 - x.at(lower)) / dx
    p.set(lower, lower_p / ((x.at(lower + 1) - x.at(lower - 1)) / 2.0))
    p.set(upper, upper_p / ((x.at(upper + 1) - x.at(upper - 1)) / 2.0))
  }
  let evolver = @test_schemes.DouglasScheme::new(0.5, op)
  let dt = maturity / t_grid.to_double()
  evolver.set_step(dt)
  let mut t = dt
  while t <= maturity + 20.0 * @test_base.QL_EPSILON {
    evolver.step(p, t)
    t = t + dt
  }
  let density = Array::makei(x.length(), i => {
    payoff.evaluate(@math.exp(x.at(i))) * p.at(i)
  })
  let spline = @test_interp.CubicNaturalSpline::new(x.iter().collect(), density)
  @test_interp.Interpolation::enable_extrapolation(spline)
  @slv_integrals.Integrator::integrate(
    @slv_integrals.GaussLobattoIntegral::new(1000, 1.0e-6),
    z => spline.call(z, allow_extrapolation=true),
    x.front(),
    x.back(),
  )
}

///|
test "hestonslvmodel.cpp::testBlackScholesFokkerPlanckFwdEquation" {
  @test_observe.with_saved_settings(fn() raise {
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let today = @test_time.Date::new(2012, 12, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@test_time.Period::new(2, Years))
    let maturity = dc.year_fraction(today, expiry)
    let s0 = 100.0
    let x0 = @math.ln(s0)
    let r = 0.035
    let q = 0.01
    let vol = 0.35
    let spot = @test_quotes.SimpleQuote::new(Some(s0))
    let rts = haug_yield_curve(
      today,
      @test_quotes.SimpleQuote::new(Some(r)),
      dc,
    )
    let qts = haug_yield_curve(
      today,
      @test_quotes.SimpleQuote::new(Some(q)),
      dc,
    )
    let process = @test_equity.GeneralizedBlackScholesProcess::new(
      @test_quotes.quote_handle(spot),
      qts,
      rts,
      haug_vol_curve(today, @test_quotes.SimpleQuote::new(Some(vol)), dc),
    )
    let analytic = @test_vanilla_analytic.AnalyticEuropeanEngine::new(process)
    let strikes = [50.0, 80.0, 100.0, 130.0, 150.0]
    for strike in strikes {
      let plain = @test_instruments.PlainVanillaPayoff::new(
        @test_valuation.Call,
        strike,
      )
      let option = @test_options.VanillaOption::new(
        plain,
        @test_valuation.EuropeanExercise::new(expiry),
      )
      option.set_pricing_engine(analytic)
      let expected = @test_valuation.Instrument::npv(option) /
        @test_yield.YieldTermStructure::discount(rts.get(), expiry)
      let calculated = []
      for shape in 0..<3 {
        let mesher_1d = if shape == 0 {
          @test_fdm.FdmBlackScholesMesher::new(201, process, maturity, s0)
        } else {
          let c_point = if shape == 1 { (s0, 0.1) } else { (s0 * 1.1, 0.2) }
          @test_fdm.FdmBlackScholesMesher::new(
            201,
            process,
            maturity,
            s0,
            eps=0.0001,
            scale_factor=1.5,
            c_point~,
          )
        }
        let mesher = @test_grid.FdmMesherComposite::one(mesher_1d)
        let op = @test_fdm.FdmBlackScholesFwdOp::new(
          mesher,
          process,
          s0,
          local_vol=false,
        )
        calculated.push(
          slv_fokker_planck_price_1d(mesher, op, plain, x0, maturity, 400),
        )
      }
      for value in calculated {
        @testkit.assert_golden(value, expected, atol=0.02, rtol=0.0)
      }
    }
  })
}

// |

///|
fn slv_smooth_implied_vol(
  today : @test_time.Date,
  dc : @test_time.DayCounter,
) -> (
  Array[Double],
  Array[@test_time.Date],
  @test_equityfx.BlackVarianceSurface,
) raise {
  let dates = [13, 41, 75, 165, 256, 345, 524, 703].map(days => {
    today.add_days(days)
  })
  let strikes = [
    2.222222222, 11.11111111, 44.44444444, 75.55555556, 80.0, 84.44444444, 88.88888889,
    93.33333333, 97.77777778, 100.0, 102.2222222, 106.6666667, 111.1111111, 115.5555556,
    120.0, 124.4444444, 166.6666667, 222.2222222, 444.4444444, 666.6666667,
  ]
  let values = [
    1.015873, 1.015873, 0.915873, 0.89729, 0.796493, 0.730914, 0.631335, 0.568895,
    0.851309, 0.821309, 0.781309, 0.641309, 0.635593, 0.583653, 0.508045, 0.463182,
    0.686034, 0.630534, 0.590534, 0.500534, 0.448706, 0.416661, 0.375470, 0.353442,
    0.526034, 0.482263, 0.447713, 0.387703, 0.355064, 0.337438, 0.316966, 0.306859,
    0.497587, 0.464373, 0.430764, 0.374052, 0.344336, 0.328607, 0.310619, 0.301865,
    0.479511, 0.446815, 0.414194, 0.361010, 0.334204, 0.320301, 0.304664, 0.297180,
    0.461866, 0.429645, 0.398092, 0.348638, 0.324680, 0.312512, 0.299082, 0.292785,
    0.444801, 0.413014, 0.382634, 0.337026, 0.315788, 0.305239, 0.293855, 0.288660,
    0.428604, 0.397219, 0.368109, 0.326282, 0.307555, 0.298483, 0.288972, 0.284791,
    0.420971, 0.389782, 0.361317, 0.321274, 0.303697, 0.295302, 0.286655, 0.282948,
    0.413749, 0.382754, 0.354917, 0.316532, 0.300016, 0.292251, 0.284420, 0.281164,
    0.400889, 0.370272, 0.343525, 0.307904, 0.293204, 0.286549, 0.280189, 0.277767,
    0.390685, 0.360399, 0.334344, 0.300507, 0.287149, 0.281380, 0.276271, 0.274588,
    0.383477, 0.353434, 0.327580, 0.294408, 0.281867, 0.276746, 0.272655, 0.271617,
    0.379106, 0.349214, 0.323160, 0.289618, 0.277362, 0.272641, 0.269332, 0.268846,
    0.377073, 0.347258, 0.320776, 0.286077, 0.273617, 0.269057, 0.266293, 0.266265,
    0.399925, 0.369232, 0.338895, 0.289042, 0.265509, 0.255589, 0.249308, 0.249665,
    0.423432, 0.406891, 0.373720, 0.314667, 0.281009, 0.263281, 0.246451, 0.242166,
    0.453704, 0.453704, 0.453704, 0.381255, 0.334578, 0.305527, 0.268909, 0.251367,
    0.517748, 0.517748, 0.517748, 0.416577, 0.364770, 0.331595, 0.287423, 0.264285,
  ]
  let matrix = @test_linear_algebra.Matrix::from_iter(
    strikes.length(),
    dates.length(),
    values.iter(),
  )
  let surface = @test_equityfx.BlackVarianceSurface::new(
    today,
    @test_time.Calendar::new(implementation=Some(@test_calendars.TARGET::new())),
    dates,
    strikes,
    matrix,
    dc,
    lower_extrapolation=ConstantExtrapolation,
    upper_extrapolation=ConstantExtrapolation,
  )
  surface.set_interpolation((x, y, z) => {
    @test_interp.Bicubic::interpolate(x, y, z)
  })
  (strikes, dates, surface)
}

///|
test "hestonslvmodel.cpp::testBlackScholesFokkerPlanckFwdEquationLocalVol" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2014, 7, 5)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let curve_dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let (strikes, dates, surface) = slv_smooth_implied_vol(today, curve_dc)
    let vol : &@test_equityfx.BlackVolTermStructure = surface
    let vts = slv_handle(vol)
    let spot = @test_quotes.make_quote_handle(100.0)
    let rts = haug_yield_curve(
      today,
      @test_quotes.SimpleQuote::new(Some(0.035)),
      curve_dc,
    )
    let qts = haug_yield_curve(
      today,
      @test_quotes.SimpleQuote::new(Some(0.01)),
      curve_dc,
    )
    let process = @test_equity.GeneralizedBlackScholesProcess::new(
      spot, qts, rts, vts,
    )
    let local_vol = @test_equityfx.NoExceptLocalVolSurface::with_underlying_quote(
      vts, rts, qts, spot, 0.2,
    )
    let engine = @test_vanilla_analytic.AnalyticEuropeanEngine::new(process)
    for i = 1; i < dates.length(); i = i + 2 {
      for j = 3; j < strikes.length() - 3; j = j + 2 {
        let expiry = dates[i]
        let maturity = dc.year_fraction(today, expiry)
        let payoff = @test_instruments.PlainVanillaPayoff::new(Call, strikes[j])
        let option = @test_options.VanillaOption::new(
          payoff,
          @test_valuation.EuropeanExercise::new(expiry),
        )
        option.set_pricing_engine(engine)
        let expected = @test_valuation.Instrument::npv(option)
        let discount = @test_yield.YieldTermStructure::discount(
          rts.get(),
          expiry,
        )
        let meshes = [
          @test_fdm.FdmBlackScholesMesher::new(101, process, maturity, 100.0),
          @test_fdm.FdmBlackScholesMesher::new(
            101,
            process,
            maturity,
            100.0,
            eps=0.0001,
            scale_factor=1.5,
            c_point=(100.0, 0.1),
          ),
          @test_fdm.FdmBlackScholesMesher::new(
            101,
            process,
            maturity,
            100.0,
            eps=0.0001,
            scale_factor=1.5,
            c_point=(110.0, 0.2),
          ),
        ]
        for mesh in meshes {
          let mesher = @test_grid.FdmMesherComposite::one(mesh)
          let op = @test_fdm.FdmLocalVolFwdOp::new(
            mesher,
            spot.get(),
            rts.get(),
            qts.get(),
            local_vol,
          )
          let calculated = slv_fokker_planck_price_1d(
              mesher,
              op,
              payoff,
              @math.ln(100.0),
              maturity,
              51,
            ) *
            discount
          @testkit.assert_golden(calculated, expected, atol=0.05, rtol=0.0)
        }
      }
    }
  })
}

///|
test "hestonslvmodel.cpp::testDiffusionAndDriftSlvProcess" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2020, 6, 6)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@test_time.Period::new(6, Months))
    let maturity = dc.year_fraction(today, expiry)
    let target_process = fdheston_test_process(
      today, dc, 100.0, -0.005, 0.04, 0.1, 1.0, 0.13, 0.8, 0.4,
    )
    let local_vol = slv_fixed_local_vol(
      @test_equity_models.HestonModel::new(target_process),
      @test_lattice.TimeGrid::new(maturity, 20),
    )
    let process = @test_heston.HestonProcess::new(
      target_process.risk_free_rate(),
      target_process.dividend_yield(),
      target_process.s0(),
      1.0,
      2.5,
      1.0,
      2.4,
      -0.75,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let slv = @test_heston.HestonSLVProcess::new(process, local_vol)
    let payoff = @test_instruments.PlainVanillaPayoff::new(Call, 100.0)
    let option = @test_options.VanillaOption::new(
      payoff,
      @test_valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(
      @test_vanilla_heston.FdHestonVanillaEngine::new(
        model,
        t_grid=26,
        x_grid=201,
        v_grid=101,
        damping_steps=0,
        scheme_desc=@test_solvers.FdmSchemeDesc::modified_craig_sneyd(),
        leverage_fct=Some(local_vol),
      ),
    )
    let expected = @test_valuation.Instrument::npv(option)
    let df = @test_yield.YieldTermStructure::discount_time(
      process.risk_free_rate().get(),
      maturity,
    )
    let steps = 40
    let dt = maturity / steps.to_double()
    let sqrt_dt = dt.sqrt()
    let rsg = @slv_brownian.SobolBrownianBridgeRsg::new(
      2,
      steps,
      ordering=Diagonal,
      seed=12345UL,
      direction_integers=JoeKuoD7,
    )
    let stats = @test_statistics.GeneralStatistics::new()
    let xt = @test_linear_algebra.QlArray::new(2)
    let dw = @test_linear_algebra.QlArray::new(2)
    for _ in 0..<16733 {
      let mut x = @test_linear_algebra.QlArray::new(2)
      x[0] = 100.0
      x[1] = 1.0
      let n = rsg.nextSequence().value
      let mut t = 0.0
      for j in 0..<steps {
        dw[0] = n[j]
        dw[1] = n[j + steps]
        xt[0] = x[0]
        xt[1] = x[1].max(0.0)
        let diffusion = @test_processes.StochasticProcess::diffusion(slv, t, xt)
        let drift = @test_processes.StochasticProcess::drift(slv, t, xt)
        x = @test_processes.StochasticProcess::apply(
          slv,
          x,
          diffusion.mul_scalar(sqrt_dt).mul_vector(dw) + drift.mul_scalar(dt),
        )
        t = t + dt
      }
      stats.add(df * @test_valuation.Payoff::evaluate(payoff, x[0]))
    }
    @testkit.assert_golden(
      stats.mean(),
      expected,
      atol=2.35 * stats.error_estimate(),
      rtol=0.0,
    )
  })
}

///|
fn slv_simpson(
  x : @test_linear_algebra.QlArray,
  y : @test_linear_algebra.QlArray,
) -> Double raise {
  @slv_integrals.DiscreteSimpsonIntegral::new().call(x, y)
}

///|
test "hestonslvmodel.cpp::testLocalVolsvSLVPropDensity" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2015, 10, 5)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@test_time.Period::new(1, Years))
    let dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.01, 0.02, 0.1974, 2.0, 0.074, 0.8, -0.51,
    )
    let (_, _, surface) = slv_smooth_implied_vol(today, dc)
    let implied_vol : &@test_equityfx.BlackVolTermStructure = surface
    let local_vol = @test_equityfx.NoExceptLocalVolSurface::with_underlying_quote(
      slv_handle(implied_vol),
      process.risk_free_rate(),
      process.dividend_yield(),
      process.s0(),
      0.3,
    )
    @test_curvebase.TermStructure::enable_extrapolation(local_vol, enabled=true)
    let local_vol : &@test_equityfx.LocalVolTermStructure = local_vol
    let x_grid = 51
    let params : @test_equity_models.HestonSLVFokkerPlanckFdmParams = {
      x_grid,
      v_grid: 151,
      t_max_steps_per_year: 500,
      t_min_steps_per_year: 50,
      t_step_number_decay: 100.0,
      n_rannacher_time_steps: 5,
      prediction_corretion_steps: 2,
      x0_density: 0.1,
      local_vol_eps_prob: 1.0e-4,
      max_integration_iterations: 10000,
      v_lower_eps: 1.0e-5,
      v_upper_eps: 1.0e-5,
      v_min: 0.0000025,
      v0_density: 1.0,
      v_lower_bound_density: 0.1,
      v_upper_bound_density: 0.9,
      leverage_fct_prop_eps: 1.0e-5,
      greens_algorithm: ZeroCorrelation,
      trafo_type: Log,
      scheme_desc: @test_solvers.FdmSchemeDesc::modified_craig_sneyd(),
    }
    let slv_model = @test_equity_models.HestonSLVFDMModel::new(
      slv_handle(local_vol),
      slv_handle(@test_equity_models.HestonModel::new(process)),
      expiry,
      params,
      logging=true,
    )
    let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
      0.1974, 2.0, 0.074, 0.8,
    )
    for entry in slv_model.log_entries() {
      if entry.t > 0.2 {
        let meshes = entry.mesher.get_fdm1d_meshers()
        let x = @test_linear_algebra.QlArray::from_iter(
          meshes[0].locations().iter(),
        )
        let z = meshes[1].locations()
        for i, log_variance in z {
          let p = @test_linear_algebra.QlArray::new(x_grid)
          for j in 0..<x_grid {
            p[j] = entry.prob[i * x_grid + j]
          }
          let variance = @math.exp(log_variance)
          let expected = rnd.pdf(variance, entry.t)
          let calculated = slv_simpson(x, p) / variance
          let abs_error = (expected - calculated).abs()
          assert_true(abs_error <= 0.01 || (abs_error / expected).abs() <= 0.04)
        }
      }
    }
  })
}

///|
test "hestonslvmodel.cpp::testMonteCarloCalibration" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2016, 1, 5)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@test_time.Period::new(1, Years))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.05, 0.02, 0.09, 1.0, 0.06, 0.4, -0.75,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let local_vol : &@test_equityfx.LocalVolTermStructure = @test_equityfx.LocalConstantVol::new(
      today, 0.3, dc,
    )
    let calibration = @test_equity_models.HestonSLVMCModel::new(
      slv_handle(local_vol),
      slv_handle(model),
      @slv_brownian.SobolBrownianGeneratorFactory::new(
        Diagonal,
        seed=1234UL,
        direction_integers=JoeKuoD7,
      ),
      expiry,
      time_steps_per_year=91,
      n_bins=400,
      calibration_paths=40000,
    )
    guard calibration.leverage_function() is Some(leverage) else {
      fail("Monte Carlo calibration did not return a leverage function")
    }
    let bs_process = @test_equity.GeneralizedBlackScholesProcess::new(
      process.s0(),
      process.dividend_yield(),
      process.risk_free_rate(),
      haug_vol_curve(today, @test_quotes.SimpleQuote::new(Some(0.3)), dc),
    )
    let bs_engine = @test_vanilla_analytic.AnalyticEuropeanEngine::new(
      bs_process,
    )
    let strikes = [50.0, 80.0, 100.0, 120.0, 150.0, 200.0]
    let mut quality_factor = 0.0
    let mut max_quality_factor = 0.0
    let mut count = 0
    for months in [3, 6, 12] {
      let maturity = today.add_period(@test_time.Period::new(months, Months))
      let maturity_time = dc.year_fraction(today, maturity)
      let computed_t_grid = (maturity_time * 51.0).to_int()
      let t_grid = if computed_t_grid < 26 { 26 } else { computed_t_grid }
      let fd = @test_vanilla_heston.FdHestonVanillaEngine::new(
        model,
        t_grid~,
        x_grid=201,
        v_grid=51,
        damping_steps=0,
        scheme_desc=@test_solvers.FdmSchemeDesc::modified_craig_sneyd(),
        leverage_fct=Some(leverage),
      )
      let exercise = @test_valuation.EuropeanExercise::new(maturity)
      for strike in strikes {
        let option_type : @test_valuation.OptionType = if strike < 100.0 {
          Put
        } else {
          Call
        }
        let payoff = @test_instruments.PlainVanillaPayoff::new(
          option_type, strike,
        )
        let option = @test_options.VanillaOption::new(payoff, exercise)
        option.set_pricing_engine(bs_engine)
        let bs = @test_valuation.Instrument::npv(option)
        let sqrt_t = maturity_time.sqrt()
        let d1 = (
            @math.ln(100.0 / strike) +
            (0.05 - 0.02 + 0.5 * 0.3 * 0.3) * maturity_time
          ) /
          (0.3 * sqrt_t)
        let vega = 100.0 *
          @math.exp(-0.02 * maturity_time) *
          @math.exp(-0.5 * d1 * d1) /
          (2.0 * @test_base.M_PI).sqrt() *
          sqrt_t
        if bs > 0.02 {
          option.set_pricing_engine(fd)
          let fdm = @test_valuation.Instrument::npv(option)
          let diff = (fdm - bs).abs() / vega * 1.0e4
          quality_factor += diff
          max_quality_factor = max_quality_factor.max(diff)
          count += 1
        }
      }
    }
    let average = quality_factor / count.to_double()
    assert_true(average <= 7.5)
    // QuantLib also checks the average at 15 bp and reports the maximum on failure.
    if average > 15.0 {
      fail(
        "Maximum calibration error: \{max_quality_factor} bp, average: \{average} bp",
      )
    }
  })
}

///|
struct SlvSpotQuantile {
  engine : @test_vanilla_heston.AnalyticPDFHestonEngine
  maturity : Double
  probability : Double
}

///|
impl @slv_solvers1d.SolverFunction for SlvSpotQuantile with fn value(self, spot) {
  self.engine.cdf(spot, self.maturity) - self.probability
}

///|
impl @slv_solvers1d.SolverFunction for SlvSpotQuantile with fn derivative(
  _self,
  _spot,
) {
  None
}

///|
test "hestonslvmodel.cpp::testHestonFokkerPlanckFwdEquation" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2014, 12, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let maturities = [
      @test_time.Period::new(1, Months),
      @test_time.Period::new(3, Months),
      @test_time.Period::new(6, Months),
      @test_time.Period::new(9, Months),
      @test_time.Period::new(1, Years),
      @test_time.Period::new(2, Years),
      @test_time.Period::new(3, Years),
    ]
    let maturity = dc.year_fraction(today, today.add_period(maturities[6]))
    let s0 = 100.0
    let v0 = 0.05
    let kappa = 1.0
    let theta = 0.05
    let cases : Array[
      (
        Double,
        Int32,
        Int32,
        Int32,
        Double,
        Double,
        @test_fdm.TransformationType,
        @test_fdm.Algorithm,
      ),
    ] = [
      (0.2.sqrt(), 101, 401, 25, 0.02, 0.05, Power, Gaussian),
      (0.2.sqrt(), 201, 501, 10, 0.005, 0.02, Log, Gaussian),
      (0.2.sqrt(), 201, 501, 25, 0.01, 0.03, Log, ZeroCorrelation),
      (0.05.sqrt(), 201, 401, 5, 0.01, 0.02, Plain, Gaussian),
    ]
    let strikes = [50.0, 80.0, 90.0, 100.0, 110.0, 120.0, 150.0, 200.0]
    // The source lists a minimum step count and scheme for each row, but
    // always evolves with Modified Craig-Sneyd and uses the stated step count.
    for (sigma, x_grid, v_grid, steps, avg_tol, tol, transform, greens) in cases {
      let process = fdheston_test_process(
        today, dc, s0, 0.01, 0.02, v0, kappa, theta, sigma, -0.75,
      )
      let model = @test_equity_models.HestonModel::new(process)
      let engine = @test_vanilla_heston.AnalyticHestonEngine::new(model)
      let pdf = @test_vanilla_heston.AnalyticPDFHestonEngine::new(model)
      let root = @slv_solvers1d.Brent::new()
      let lower_quantile : SlvSpotQuantile = {
        engine: pdf,
        maturity,
        probability: 1.0e-4,
      }
      let upper_quantile : SlvSpotQuantile = {
        engine: pdf,
        maturity,
        probability: 1.0 - 1.0e-4,
      }
      let lower = @math.ln(
        root.solve_with_bracket(
          lower_quantile,
          s0 * 1.0e-3,
          s0,
          s0 * 0.001,
          1000.0 * s0,
        ),
      )
      let upper = @math.ln(
        root.solve_with_bracket(
          upper_quantile,
          s0 * 1.0e-3,
          s0,
          s0 * 0.001,
          1000.0 * s0,
        ),
      )
      let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
        v0, kappa, theta, sigma,
      )
      let variance_upper = rnd.stationary_invcdf(0.9995)
      let (v_min, v_max, points) = match transform {
        Log => {
          let lower = @math.ln(0.00001)
          let upper = @math.ln(variance_upper)
          (
            lower,
            upper,
            [
              (lower, 1.0, false),
              (@math.ln(v0), 10.0, true),
              (upper, 100.0, false),
            ],
          )
        }
        Plain => {
          let lower = rnd.stationary_invcdf(1.0e-5)
          (lower, variance_upper, [(lower, 0.0001, false), (v0, 0.1, true)])
        }
        Power =>
          (
            0.000075,
            variance_upper,
            [(0.000075, 0.005, false), (v0, 1.0, true)],
          )
      }
      let variance_mesh = @test_grid.Concentrating1dMesher::with_points(
        v_min,
        v_max,
        v_grid,
        points,
        tol=1.0e-12,
      )
      let spot_mesh = @test_grid.Concentrating1dMesher::new(
        lower,
        upper,
        x_grid,
        c_point=@math.ln(s0),
        density=0.1,
        require_c_point=true,
      )
      let mesher = @test_grid.FdmMesherComposite::two(spot_mesh, variance_mesh)
      let op = @test_fdm.FdmHestonFwdOp::new(mesher, process, type_=transform)
      let scheme = @test_solvers.FdmSchemeDesc::modified_craig_sneyd()
      let evolver = @test_schemes.ModifiedCraigSneydScheme::new(
        scheme.theta(),
        scheme.mu(),
        op,
      )
      let mut t = 1.0 / 365.0
      let p = @test_fdm.FdmHestonGreensFct::new(mesher, process, transform).get(
        t, greens,
      )
      let integral = @test_grid.FdmMesherIntegral::new(mesher, slv_simpson)
      let x = mesher.locations(0)
      let v = mesher.locations(1)
      let alpha = 1.0 - 2.0 * kappa * theta / (sigma * sigma)
      for period in maturities {
        let expiry = today.add_period(period)
        let next_t = dc.year_fraction(today, expiry)
        let dt = (next_t - t) / steps.to_double()
        evolver.set_step(dt)
        for _ in 0..<steps {
          evolver.step(p, t + dt)
          t += dt
        }
        let mut average = 0.0
        let discount = @test_yield.YieldTermStructure::discount(
          process.risk_free_rate().get(),
          expiry,
        )
        let exercise = @test_valuation.EuropeanExercise::new(expiry)
        for strike in strikes {
          let option_type : @test_valuation.OptionType = if strike > s0 {
            Call
          } else {
            Put
          }
          let payoff = @test_instruments.PlainVanillaPayoff::new(
            option_type, strike,
          )
          let pd = @test_linear_algebra.QlArray::new(p.length())
          for i in 0..<p.length() {
            pd[i] = @test_valuation.Payoff::evaluate(payoff, @math.exp(x[i])) *
              p[i]
            if transform is Power {
              pd[i] = pd[i] * @math.pow(v[i], -alpha)
            }
          }
          let calculated = integral.integrate(pd) * discount
          let option = @test_options.VanillaOption::new(payoff, exercise)
          option.set_pricing_engine(engine)
          let expected = @test_valuation.Instrument::npv(option)
          let abs_error = (expected - calculated).abs()
          let error = abs_error.min(
            abs_error / expected.max(@test_base.QL_EPSILON),
          )
          average += error
          @testkit.assert_golden(error, 0.0, atol=tol, rtol=0.0)
        }
        @testkit.assert_golden(
          average / strikes.length().to_double(),
          0.0,
          atol=avg_tol,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "hestonslvmodel.cpp::testHestonFokkerPlanckFwdEquationLogLVLeverage" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2012, 12, 28)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let curve_dc = @test_daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@test_time.Period::new(1, Years))
    let maturity = dc.year_fraction(today, expiry)
    let s0 = 100.0
    let x0 = @math.ln(s0)
    let v0 = 1.0
    let sigma = 0.02
    let process = fdheston_test_process(
      today, curve_dc, s0, 0.0, 0.0, v0, 1.0, 1.0, sigma, -0.75,
    )
    let rnd = @test_densities.SquareRootProcessRNDCalculator::new(
      v0, 1.0, 1.0, sigma,
    )
    let lower = rnd.stationary_invcdf(0.01)
    let upper = rnd.stationary_invcdf(0.99)
    let variance_mesh = @test_grid.Concentrating1dMesher::with_points(
      lower,
      upper,
      401,
      [(lower, 10.0, true), (v0, 0.1, true), (upper, 10.0, true)],
    )
    let spot_mesh = @test_grid.Concentrating1dMesher::new(
      @math.ln(2.0),
      @math.ln(600.0),
      201,
      c_point=x0 + 0.005,
      density=0.1,
      require_c_point=true,
    )
    let mesher = @test_grid.FdmMesherComposite::two(spot_mesh, variance_mesh)
    let (_, dates, surface) = slv_smooth_implied_vol(today, curve_dc)
    let implied_vol : &@test_equityfx.BlackVolTermStructure = surface
    let lv_process = @test_equity.GeneralizedBlackScholesProcess::new(
      process.s0(),
      process.dividend_yield(),
      process.risk_free_rate(),
      slv_handle(implied_vol),
    )
    let e_t = 2.0 / 365.0
    let bs_vol = @test_equityfx.BlackVolTermStructure::black_vol_time(
      implied_vol,
      0.0,
      s0,
      extrapolate=true,
    )
    let bs_variance = bs_vol * bs_vol * e_t
    let p = @test_linear_algebra.QlArray::new(mesher.layout().size())
    let x = mesher.locations(0)
    let v = mesher.locations(1)
    let mut last_v = -1.0
    let mut p_v = 0.0
    for i in 0..<p.length() {
      if v[i] != last_v {
        last_v = v[i]
        p_v = if (last_v - v0).abs() < 5.0 * sigma * (v0 * e_t).sqrt() {
          rnd.pdf(last_v, e_t)
        } else {
          0.0
        }
      }
      let dx = x[i] - x0
      p[i] = p_v *
        @math.exp(-0.5 * dx * dx / bs_variance) /
        (@test_base.M_TWOPI * bs_variance).sqrt()
    }
    let dense_strikes = [
      2.222222222, 11.11111111, 20.0, 25.0, 30.0, 35.0, 40.0, 44.44444444, 50.0,
      55.0, 60.0, 65.0, 70.0, 75.55555556, 80.0, 84.44444444, 88.88888889, 93.33333333,
      97.77777778, 100.0, 102.2222222, 106.6666667, 111.1111111, 115.5555556, 120.0,
      124.4444444, 166.6666667, 222.2222222, 444.4444444, 666.6666667,
    ]
    let sampled_vol = lv_process.local_volatility().get()
    let vol_matrix = @test_linear_algebra.Matrix::new(
      dense_strikes.length(),
      dates.length(),
    )
    for i, strike in dense_strikes {
      for j, date in dates {
        vol_matrix[(i, j)] = @test_equityfx.LocalVolTermStructure::local_vol(
          sampled_vol,
          date,
          strike,
          extrapolate=true,
        ) catch {
          _ => 0.2
        }
      }
    }
    let leverage = @test_equityfx.FixedLocalVolSurface::new(
      today, dates, dense_strikes, vol_matrix, dc,
    )
    let op = @test_fdm.FdmHestonFwdOp::new(
      mesher,
      process,
      type_=Plain,
      leverage_fct=Some(leverage),
    )
    let scheme = @test_solvers.FdmSchemeDesc::hundsdorfer()
    let evolver = @test_schemes.HundsdorferScheme::new(
      scheme.theta(),
      scheme.mu(),
      op,
    )
    let dt = (maturity - e_t) / 25.0
    evolver.set_step(dt)
    let mut t = dt
    for _ in 0..<25 {
      evolver.step(p, t)
      t += dt
    }
    let fdm = @test_vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
      lv_process,
      t_grid=50,
      x_grid=201,
      damping_steps=0,
      scheme_desc=@test_solvers.FdmSchemeDesc::douglas(),
      local_vol=true,
      illegal_local_vol_overwrite=0.2,
    )
    let exercise = @test_valuation.EuropeanExercise::new(expiry)
    let integral = @test_grid.FdmMesherIntegral::new(mesher, slv_simpson)
    let discount = @test_yield.YieldTermStructure::discount(
      process.risk_free_rate().get(),
      expiry,
    )
    for strike = 5; strike < 200; strike = strike + 10 {
      let payoff = @test_instruments.CashOrNothingPayoff::new(
        Put,
        strike.to_double(),
        1.0,
      )
      let pd = @test_linear_algebra.QlArray::new(p.length())
      for i in 0..<p.length() {
        pd[i] = @test_valuation.Payoff::evaluate(payoff, @math.exp(x[i])) * p[i]
      }
      let calculated = integral.integrate(pd) * discount
      let option = @test_options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(fdm)
      @testkit.assert_golden(
        calculated,
        @test_valuation.Instrument::npv(option),
        atol=0.015,
        rtol=0.0,
      )
    }
  })
}

///|
// Adapt the SLV process to the MoonBit engine's risk-free-curve trait.
struct SlvMonteCarloProcess {
  process : @test_heston.HestonSLVProcess
}

///|
impl @test_observe.Observable for SlvMonteCarloProcess with fn node(self) {
  @test_observe.Observable::node(self.process)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn base(
  self,
) {
  @test_processes.StochasticProcess::base(self.process)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn size(
  self,
) {
  @test_processes.StochasticProcess::size(self.process)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn factors(
  self,
) {
  @test_processes.StochasticProcess::factors(self.process)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn initial_values(
  self,
) {
  @test_processes.StochasticProcess::initial_values(self.process)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn drift(
  self,
  t,
  state,
) {
  @test_processes.StochasticProcess::drift(self.process, t, state)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn diffusion(
  self,
  t,
  state,
) {
  @test_processes.StochasticProcess::diffusion(self.process, t, state)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn evolve(
  self,
  t,
  state,
  dt,
  dw,
) {
  @test_processes.StochasticProcess::evolve(self.process, t, state, dt, dw)
}

///|
impl @test_processes.StochasticProcess for SlvMonteCarloProcess with fn time(
  self,
  date,
) {
  @test_processes.StochasticProcess::time(self.process, date)
}

///|
impl @test_vanilla_mc.MCHestonProcess for SlvMonteCarloProcess with fn risk_free_rate(
  self,
) {
  self.process.risk_free_rate()
}

///|
test "hestonslvmodel.cpp::testMonteCarloVsFdmPricing" {
  @test_observe.with_saved_settings(fn() raise {
    let today = @test_time.Date::new(2015, 12, 5)
    @test_observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_period(@test_time.Period::new(1, Years))
    let dc = @test_daycounters.ActualActual::new(ISDA).to_day_counter()
    let process = fdheston_test_process(
      today, dc, 100.0, 0.05, 0.02, 0.19, 2.0, 0.18, 0.8, -0.75,
    )
    let model = @test_equity_models.HestonModel::new(process)
    let leverage : &@test_equityfx.LocalVolTermStructure = @test_equityfx.LocalConstantVol::new(
      today, 0.25, dc,
    )
    let slv : SlvMonteCarloProcess = {
      process: @test_heston.HestonSLVProcess::new(process, leverage),
    }
    let mc = @test_vanilla_mc.MakeMCEuropeanHestonEngine::new(slv)
      .with_steps_per_year(100)
      .with_antithetic_variate()
      .with_samples(10000)
      .with_seed(1234UL)
      .operator()
    let scheme = @test_solvers.FdmSchemeDesc::modified_craig_sneyd()
    let fd = @test_vanilla_heston.FdHestonVanillaEngine::new(
      model,
      t_grid=51,
      x_grid=401,
      v_grid=101,
      damping_steps=0,
      scheme_desc=scheme,
      leverage_fct=Some(leverage),
    )
    let mixing_process = @test_heston.HestonProcess::new(
      process.risk_free_rate(),
      process.dividend_yield(),
      process.s0(),
      0.19,
      2.0,
      0.18,
      0.8 * 10.0,
      -0.75,
      discretization=QuadraticExponentialMartingale,
    )
    let mixing_fd = @test_vanilla_heston.FdHestonVanillaEngine::new(
      @test_equity_models.HestonModel::new(mixing_process),
      t_grid=51,
      x_grid=401,
      v_grid=101,
      damping_steps=0,
      scheme_desc=scheme,
      leverage_fct=Some(leverage),
      mixing_factor=0.1,
    )
    let exercise = @test_valuation.EuropeanExercise::new(expiry)
    for strike in [100.0, 1.1 * 100.0] {
      let payoff = @test_instruments.PlainVanillaPayoff::new(Call, strike)
      let option = @test_options.VanillaOption::new(payoff, exercise)
      option.set_pricing_engine(fd)
      let fdm_price = @test_valuation.Instrument::npv(option)
      option.set_pricing_engine(mixing_fd)
      let mixing_price = @test_valuation.Instrument::npv(option)
      option.set_pricing_engine(mc)
      let mc_price = @test_valuation.Instrument::npv(option)
      let error = @test_valuation.Instrument::error_estimate(option)
      assert_true(error <= 0.1)
      @testkit.assert_golden(fdm_price, mc_price, atol=2.3 * error, rtol=0.0)
      assert_eq(fdm_price, mixing_price)
    }
  })
}
