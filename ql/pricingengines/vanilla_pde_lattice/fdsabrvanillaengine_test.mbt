// Ported from QuantLib v1.44 test-suite/fdsabr.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 Klaus Spanderen

///|
fn fd_sabr_test_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
fn fd_sabr_test_bsm_price(
  option_type : @valuation.OptionType,
  forward : Double,
  strike : Double,
  maturity : Double,
  discount : Double,
  volatility : Double,
) -> Double raise {
  let std_dev = volatility * @core_math.pow(maturity, 0.5)
  let d1 = @core_math.ln(forward / strike) / std_dev + 0.5 * std_dev
  let d2 = d1 - std_dev
  let normal = @distributions.CumulativeNormalDistribution::new()
  match option_type {
    Call =>
      discount * (forward * normal.evaluate(d1) - strike * normal.evaluate(d2))
    Put =>
      discount *
      (strike * normal.evaluate(-d2) - forward * normal.evaluate(-d1))
  }
}

///|
fn fd_sabr_test_implied_vol(
  option_type : @valuation.OptionType,
  forward : Double,
  strike : Double,
  maturity : Double,
  discount : Double,
  target : Double,
) -> Double raise {
  let mut low = 1.0e-8
  let mut high = 5.0
  for _ in 0..<80 {
    let mid = 0.5 * (low + high)
    let value = fd_sabr_test_bsm_price(
      option_type, forward, strike, maturity, discount, mid,
    )
    if value > target {
      high = mid
    } else {
      low = mid
    }
  }
  0.5 * (low + high)
}

///|
fn fd_sabr_test_mc_price(
  f0 : Double,
  maturity : Double,
  strike : Double,
  option_type : @valuation.OptionType,
  alpha : Double,
  beta : Double,
  nu : Double,
  rho : Double,
  dt : Double,
) -> Double raise {
  let n_sims = 64 * 1024
  let time_steps = (maturity / dt + 1.0e-8).to_int()
  let sqrt_dt = dt.sqrt()
  let orthogonal_weight = @core_math.pow(1.0 - rho * rho, 0.5)
  let log_alpha = @core_math.ln(alpha)
  let generator = @browniangenerators.SobolBrownianBridgeRsg::new(
    2,
    time_steps,
    ordering=@browniangenerators.Diagonal,
    seed=12345UL,
  )
  let statistics = @statistics.GeneralStatistics::new()
  for _ in 0..<n_sims {
    let mut f = f0
    let mut log_vol = log_alpha
    let normals = generator.nextSequence().value
    for step in 0..<time_steps {
      if f > 0.0 {
        let r1 = normals[step]
        let r2 = rho * r1 + normals[step + time_steps] * orthogonal_weight
        f += @core_math.exp(log_vol) * @core_math.pow(f, beta) * r1 * sqrt_dt
        log_vol += -0.5 * nu * nu * dt + nu * r2 * sqrt_dt
      }
    }
    f = f.max(0.0)
    let payoff = match option_type {
      Call => (f - strike).max(0.0)
      Put => (strike - f).max(0.0)
    }
    statistics.add(payoff)
  }
  statistics.mean()
}

///|
test "fdsabr.cpp::testFdmSabrOp" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 2, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity_date = today.add_period(@time.Period::new(2, @time.Years))
    let maturity = day_counter.year_fraction(today, maturity_date)
    let strike = 1.5
    let exercise = @valuation.EuropeanExercise::new(maturity_date)
    let put_payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Put,
      strike,
    )
    let call_payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      strike,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_free_handle = fd_sabr_test_curve_handle(risk_free_curve)
    let f0 = 1.0
    let alpha = 0.35
    let nu = 1.0
    let rho = 0.25
    let betas = [0.25, 0.6]
    let parity_tol = 1.0e-4
    let vol_tol = 5.0e-3
    for beta in betas {
      let pde_engine = @vanilla_pde_lattice.FdSabrVanillaEngine::new(
        f0,
        alpha,
        beta,
        nu,
        rho,
        risk_free_handle,
        t_grid=100,
        f_grid=400,
        x_grid=100,
      )
      let put_option = @options.VanillaOption::new(put_payoff, exercise)
      put_option.set_pricing_engine(pde_engine)
      let pde_put = @valuation.Instrument::npv(put_option) catch {
        @base.QlError::Requirement(message) => {
          assert_true(false, msg="SABR PDE put failed: " + message)
          0.0
        }
        error => raise error
      }
      let call_option = @options.VanillaOption::new(call_payoff, exercise)
      call_option.set_pricing_engine(pde_engine)
      let pde_call = @valuation.Instrument::npv(call_option) catch {
        @base.QlError::Requirement(message) => {
          assert_true(false, msg="SABR PDE call failed: " + message)
          0.0
        }
        error => raise error
      }
      let pde_forward = pde_call - pde_put
      @testkit.assert_golden(
        pde_forward,
        f0 - strike,
        atol=parity_tol,
        rtol=0.0,
      )
      let discount = @yield.YieldTermStructure::discount_time(
        risk_free_curve, maturity,
      )
      let put_pde_iv = fd_sabr_test_implied_vol(
        Put,
        f0,
        strike,
        maturity,
        discount,
        pde_put,
      )
      let mc_pricer = fn(dt : Double) raise {
        fd_sabr_test_mc_price(
          f0,
          maturity,
          strike,
          Put,
          alpha,
          beta,
          nu,
          rho,
          dt,
        )
      }
      let extrapolation = @solvers1d.RichardsonExtrapolation::new(
        mc_pricer, 0.25,
      )
      let mc_npv = extrapolation.evaluate_unknown_order(4.0, 2.0)
      let put_mc_iv = fd_sabr_test_implied_vol(
        Put,
        f0,
        strike,
        maturity,
        discount,
        mc_npv,
      )
      @testkit.assert_golden(put_pde_iv, put_mc_iv, atol=vol_tol, rtol=0.0)
    }
  }) catch {
    @base.QlError::Requirement(message) =>
      assert_true(
        false,
        msg="fdsabr.cpp::testFdmSabrOp requirement: " + message,
      )
    error => raise error
  }
}

///|
test "fdsabr.cpp::testFdmSabrCevPricing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 1, 3)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let f0 = 1.2
    let alpha = 0.35
    let nu = 1.0e-3
    let rho = 0.25
    let betas = [0.1, 0.9]
    let strikes = [0.9, 1.5]
    let option_types = [@valuation.Put, @valuation.Call]
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let risk_free_handle = fd_sabr_test_curve_handle(risk_free_curve)
    let tol = 5.0e-5
    for option_type in option_types {
      for strike in strikes {
        let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
        let option = @options.VanillaOption::new(payoff, exercise)
        for beta in betas {
          option.set_pricing_engine(
            @vanilla_pde_lattice.FdSabrVanillaEngine::new(
              f0,
              alpha,
              beta,
              nu,
              rho,
              risk_free_handle,
              t_grid=100,
              f_grid=400,
              x_grid=3,
            ),
          )
          let calculated = @valuation.Instrument::npv(option)
          option.set_pricing_engine(
            @vanilla_analytic.AnalyticCEVEngine::new(
              f0, alpha, beta, risk_free_curve,
            ),
          )
          let expected = @valuation.Instrument::npv(option)
          @testkit.assert_golden(calculated, expected, atol=tol, rtol=0.0)
        }
      }
    }
  })
}

///|
test "fdsabr.cpp::testFdmSabrVsVolApproximation" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 1, 8)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity_date = today.add_period(@time.Period::new(6, @time.Months))
    let maturity = day_counter.year_fraction(today, maturity_date)
    let f0 = 100.0
    let alpha = 0.35
    let beta = 0.85
    let nu = 0.75
    let rho = 0.85
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let risk_free_handle = fd_sabr_test_curve_handle(risk_free_curve)
    let strikes = [90.0, 100.0, 110.0]
    let option_types = [@valuation.Put, @valuation.Call]
    let tol = 2.5e-3
    let discount = @yield.YieldTermStructure::discount_time(
      risk_free_curve, maturity,
    )
    for option_type in option_types {
      for strike in strikes {
        let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
        let exercise = @valuation.EuropeanExercise::new(maturity_date)
        let option = @options.VanillaOption::new(payoff, exercise)
        option.set_pricing_engine(
          @vanilla_pde_lattice.FdSabrVanillaEngine::new(
            f0,
            alpha,
            beta,
            nu,
            rho,
            risk_free_handle,
            t_grid=25,
            f_grid=100,
            x_grid=50,
          ),
        )
        let pde_npv = @valuation.Instrument::npv(option)
        let fdm_vol = fd_sabr_test_implied_vol(
          option_type, f0, strike, maturity, discount, pde_npv,
        )
        let hagen_vol = @parametric.sabr_volatility(
          strike, f0, maturity, alpha, beta, nu, rho,
        )
        @testkit.assert_golden(fdm_vol, hagen_vol, atol=tol, rtol=0.0)
      }
    }
  })
}

///|
test "fdsabr.cpp::testOosterleeTestCaseIV" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 1, 8)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_free_handle = fd_sabr_test_curve_handle(risk_free_curve)
    let f0 = 0.07
    let alpha = 0.4
    let nu = 0.8
    let beta = 0.4
    let rho = -0.6
    let years = [2, 5, 10]
    let strikes = [0.4 * f0, f0, 1.6 * f0]
    let references = [
      [0.0610, 0.0604],
      [0.0468, 0.0463],
      [0.0347, 0.0343],
      [0.0632, 0.0625],
      [0.0512, 0.0506],
      [0.0406, 0.0400],
      [0.0635, 0.0630],
      [0.0523, 0.0520],
      [0.0422, 0.0421],
    ]
    let tol = 0.00035
    for i in 0..<years.length() {
      let maturity_date = today.add_period(
        @time.Period::new(years[i], @time.Years),
      )
      let maturity = day_counter.year_fraction(today, maturity_date)
      let time_steps = (5.0 * maturity).to_int()
      let engine = @vanilla_pde_lattice.FdSabrVanillaEngine::new(
        f0,
        alpha,
        beta,
        nu,
        rho,
        risk_free_handle,
        t_grid=time_steps,
        f_grid=200,
        x_grid=21,
      )
      let exercise = @valuation.EuropeanExercise::new(maturity_date)
      for j in 0..<strikes.length() {
        let option = @options.VanillaOption::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, strikes[j]),
          exercise,
        )
        option.set_pricing_engine(engine)
        let calculated = @valuation.Instrument::npv(option)
        let index = i * 3 + j
        let reference_pair = references[index]
        let reference_function = fn(step : Double) raise {
          if (step - 1.0 / 16.0).abs() < 1.0e-12 {
            reference_pair[0]
          } else if (step - 1.0 / 32.0).abs() < 1.0e-12 {
            reference_pair[1]
          } else {
            @base.ql_fail("unmatched Oosterlee reference step")
          }
        }
        let extrapolation = @solvers1d.RichardsonExtrapolation::new(
          reference_function,
          1.0 / 16.0,
          order=1.0,
        )
        let expected = extrapolation.evaluate_known_order(t=2.0)
        @testkit.assert_golden(calculated, expected, atol=tol, rtol=0.0)
      }
    }
  })
}

///|
test "fdsabr.cpp::testBenchOpSabrCase" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 1, 8)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0, day_counter,
    )
    let risk_free_handle = fd_sabr_test_curve_handle(risk_free_curve)
    let years = [2, 10]
    let f0s = [0.5, 0.07]
    let alphas = [0.5, 0.4]
    let nus = [0.4, 0.8]
    let betas = [0.5, 0.5]
    let rhos = [0.0, -0.6]
    let expected = [
      [0.221383196830866, 0.193836689413803, 0.166240814653231],
      [0.052450313614407, 0.046585753491306, 0.039291470612989],
    ]
    let factor = 2.0
    let tol = 2.0e-4
    for i in 0..<2 {
      let maturity_date = today.add_days(years[i] * 365)
      let maturity = day_counter.year_fraction(today, maturity_date)
      let f0 = f0s[i]
      let alpha = alphas[i]
      let nu = nus[i]
      let beta = betas[i]
      let rho = rhos[i]
      let root_t = @core_math.pow(maturity, 0.5)
      let strikes = [
        f0 * @core_math.exp(-0.1 * root_t),
        f0,
        f0 * @core_math.exp(0.1 * root_t),
      ]
      for j in 0..<3 {
        let option = @options.VanillaOption::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, strikes[j]),
          @valuation.EuropeanExercise::new(maturity_date),
        )
        option.set_pricing_engine(
          @vanilla_pde_lattice.FdSabrVanillaEngine::new(
            f0,
            alpha,
            beta,
            nu,
            rho,
            risk_free_handle,
            t_grid=(10.0 * factor).to_int(),
            f_grid=(400.0 * factor).to_int(),
            x_grid=(25.0 * @core_math.pow(factor, 0.5)).to_int(),
          ),
        )
        let calculated = @valuation.Instrument::npv(option)
        @testkit.assert_golden(calculated, expected[i][j], atol=tol, rtol=0.0)
      }
    }
  })
}
