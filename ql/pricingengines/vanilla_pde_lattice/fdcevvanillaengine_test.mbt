// Ported from QuantLib v1.44 test-suite/fdcev.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
fn fd_cev_test_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(value => @observe.Observable::node(value))
  handle.link_to(Some(curve))
  handle
}

///|
/// QuantLib's CEV formula with the non-central chi-square arguments in their
/// C++ order. The upstream AnalyticCEVEngine currently reverses these inputs
/// for beta above one, so this is the reference for that branch.
fn fd_cev_test_reference_value(
  f0 : Double,
  alpha : Double,
  beta : Double,
  strike : Double,
  option_type : @valuation.OptionType,
  maturity : Double,
) -> Double raise {
  let scale = alpha * (1.0 - beta)
  let x0 = @core_math.pow(f0, 2.0 * (1.0 - beta)) / (scale * scale)
  let k_tilde = @core_math.pow(strike, 2.0 * (1.0 - beta)) / (scale * scale)
  let delta = (1.0 - 2.0 * beta) / (1.0 - beta)
  let cdf = fn(df : Double, ncp : Double, x : Double) raise {
    @distributions.NonCentralCumulativeChiSquareDistribution::new(df, ncp).evaluate(
      x,
    )
  }
  if delta < 2.0 {
    match option_type {
      Call =>
        f0 * (1.0 - cdf(4.0 - delta, x0 / maturity, k_tilde / maturity)) -
        strike * cdf(2.0 - delta, k_tilde / maturity, x0 / maturity)
      Put =>
        -f0 * cdf(4.0 - delta, x0 / maturity, k_tilde / maturity) +
        strike * (1.0 - cdf(2.0 - delta, k_tilde / maturity, x0 / maturity))
    }
  } else {
    let gamma = @distributions.CumulativeGammaDistribution::new(
      0.5 * delta - 1.0,
    ).evaluate(x0 / (2.0 * maturity))
    match option_type {
      Call =>
        f0 * (gamma - cdf(delta - 2.0, k_tilde / maturity, x0 / maturity)) -
        strike * cdf(delta, x0 / maturity, k_tilde / maturity)
      Put =>
        -f0 * cdf(delta - 2.0, k_tilde / maturity, x0 / maturity) +
        strike * (1.0 - cdf(delta, x0 / maturity, k_tilde / maturity))
    }
  }
}

///|
test "fdcev.cpp::testFdmCevOp" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2018, 2, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let exercise = @valuation.EuropeanExercise::new(maturity)
    let strike = 2.3
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.15, day_counter,
    )
    let risk_free_handle = fd_cev_test_curve_handle(risk_free_curve)
    let f0 = 2.1
    let alpha = 0.75
    let eps = 1.0e-3
    let tol = 0.01
    let option_types = [@valuation.Call, @valuation.Put]
    let betas = [-2.0, -0.5, 0.45, 0.6, 0.9, 1.45]
    for option_type in option_types {
      let payoff = @instruments.PlainVanillaPayoff::new(option_type, strike)
      let option = @options.VanillaOption::new(payoff, exercise)
      for beta in betas {
        option.set_pricing_engine(
          @vanilla_analytic.AnalyticCEVEngine::new(
            f0, alpha, beta, risk_free_curve,
          ),
        )
        let analytic_npv = @valuation.Instrument::npv(option)
        option.set_pricing_engine(
          @vanilla_analytic.AnalyticCEVEngine::new(
            f0 * (1.0 + eps),
            alpha,
            beta,
            risk_free_curve,
          ),
        )
        let analytic_up_npv = @valuation.Instrument::npv(option)
        option.set_pricing_engine(
          @vanilla_analytic.AnalyticCEVEngine::new(
            f0 * (1.0 - eps),
            alpha,
            beta,
            risk_free_curve,
          ),
        )
        let analytic_down_npv = @valuation.Instrument::npv(option)
        let analytic_delta = (analytic_up_npv - analytic_down_npv) /
          (2.0 * eps * f0)
        let maturity_time = day_counter.year_fraction(today, maturity)
        let cxx_formula_npv = fd_cev_test_reference_value(
            f0, alpha, beta, strike, option_type, maturity_time,
          ) *
          @yield.YieldTermStructure::discount(risk_free_curve, maturity)
        let expected_npv = if beta > 1.0 {
          cxx_formula_npv
        } else {
          analytic_npv
        }
        let expected_delta = if beta > 1.0 {
          let up = fd_cev_test_reference_value(
              f0 * (1.0 + eps),
              alpha,
              beta,
              strike,
              option_type,
              maturity_time,
            ) *
            @yield.YieldTermStructure::discount(risk_free_curve, maturity)
          let down = fd_cev_test_reference_value(
              f0 * (1.0 - eps),
              alpha,
              beta,
              strike,
              option_type,
              maturity_time,
            ) *
            @yield.YieldTermStructure::discount(risk_free_curve, maturity)
          (up - down) / (2.0 * eps * f0)
        } else {
          analytic_delta
        }
        option.set_pricing_engine(
          @vanilla_pde_lattice.FdCEVVanillaEngine::new(
            f0,
            alpha,
            beta,
            risk_free_handle,
            t_grid=100,
            x_grid=1000,
            damping_steps=1,
            scaling_factor=1.0,
            eps=1.0e-6,
          ),
        )
        let calculated_npv = @valuation.Instrument::npv(option)
        let calculated_delta = option.option.delta()
        assert_true(
          (calculated_npv - expected_npv).abs() <= tol,
          msg="fdcev.cpp::testFdmCevOp price mismatch: beta=\{beta}, type=\{option_type}, calculated=\{calculated_npv}, expected=\{expected_npv}",
        )
        if (calculated_delta - expected_delta).abs() > tol {
          fail(
            "fdcev.cpp::testFdmCevOp delta mismatch: beta={beta}, type={option_type}, calculated={calculated_delta}, analytic={expected_delta}",
          )
        }
      }
    }
  })
}

///|
test "fdcev.cpp::testLocalMartingale" {
  @observe.with_saved_settings(fn() raise {
    let maturity = 1.0
    let f0 = 2.1
    let alpha = 1.75
    let betas = [-2.4, 0.23, 0.9, 1.1, 1.5]
    let eps = 1.0e-10
    let tol = 100.0 * eps
    for beta in betas {
      let calculator = @fdm.CEVRNDCalculator::new(f0, alpha, beta)
      let upper_bound = 10.0 * calculator.invcdf(1.0 - eps, maturity)
      let integral = @integrals.GaussLobattoIntegral::new(10000, eps)
      let expectation_value = @integrals.Integrator::integrate(
        integral,
        fn(f) { f * calculator.pdf(f, maturity) },
        @base.QL_EPSILON,
        upper_bound,
      )
      let diff = expectation_value - f0
      if beta < 1.0 {
        @testkit.assert_golden(expectation_value, f0, atol=tol, rtol=0.0)
      }
      if beta > 1.0 {
        assert_true(diff < -tol)
      }

      if beta > 1.2 {
        let n_sims = 5000
        let n_steps = 2000
        let dt = maturity / n_steps.to_double()
        let sqrt_dt = dt.sqrt()
        let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=42UL)
        let statistics = @statistics.GeneralStatistics::new()
        for _ in 0..<n_sims {
          let mut f = f0
          for _ in 0..<n_steps {
            if f > 0.0 {
              let uniform = rng.nextReal().max(1.0e-16).min(1.0 - 1.0e-16)
              let normal = @distributions.InverseCumulativeNormal::standard_value(
                uniform,
              )
              f += alpha * @core_math.pow(f, beta) * normal * sqrt_dt
              f = f.max(0.0)
            }
          }
          statistics.add(f - f0)
        }
        let calculated = statistics.mean()
        let error = statistics.error_estimate()
        @testkit.assert_golden(calculated, diff, atol=2.35 * error, rtol=0.0)
      }
    }
  })
}
