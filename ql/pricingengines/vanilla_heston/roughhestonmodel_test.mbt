// Ported from QuantLib v1.44 test-suite/roughhestonmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Colin Alberts

///|
fn rough_complex(real : Double, imag~ : Double = 0.0) -> @complex.Complex {
  @complex.Complex::new(real, imag~)
}

///|
fn rough_absolute(
  actual : Double,
  expected : Double,
  tolerance : Double,
) -> Unit raise {
  @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
}

///|
fn[T] rough_expect_requirement(
  f : () -> T raise,
  message~ : String = "",
) -> Unit raise {
  let result = Ok(f()) catch { error => Err(error) }
  match result {
    Err(@base.QlError::Requirement(text)) =>
      assert_true(message == "" || text.contains(message), msg=text)
    Err(error) => raise error
    Ok(_) => fail("expected a QuantLib requirement error containing \{message}")
  }
}

///|
test "roughhestonmodel.cpp::testFractionalAdamsScheme" {
  let alpha = 0.6
  let gamma = @distributions.GammaFunction::new()
  let g = gamma.value(5.0) / gamma.value(5.0 - alpha)
  let adams = @ode.FractionalAdams::new(alpha)
  let max_error = fn(steps : Int32) raise {
    let grid = adams.solve(
      fn(t : Double, x : Double) raise {
        g * @core_math.pow(t, 4.0 - alpha) + t * t * t * t - x
      },
      0.0,
      1.0,
      steps,
    )
    let mut error = 0.0
    for i, y in grid {
      let t = i.to_double() / steps.to_double()
      error = error.max((y - t * t * t * t).abs())
    }
    error
  }
  let coarse_error = max_error(100)
  let fine_error = max_error(200)
  assert_true(fine_error <= 3.0e-4, msg="fine grid error \{fine_error}")
  assert_true(coarse_error / fine_error >= 2.2)
  let lambda = rough_complex(0.0, imag=1.5)
  let mut real_reference = 0.0
  let mut real_term = 1.0
  let mut complex_reference = rough_complex(0.0)
  let mut complex_term = rough_complex(1.0)
  for k in 0..<100 {
    let denominator = gamma.value(alpha * k.to_double() + 1.0)
    real_reference += real_term / denominator
    real_term = -real_term
    complex_reference = complex_reference + complex_term.div_real(denominator)
    complex_term = complex_term * lambda
  }
  let real_grid = adams.solve(fn(_, x : Double) raise { -x }, 1.0, 1.0, 400)
  let complex_grid = adams.solve(
    fn(_, x) raise { lambda * x },
    rough_complex(1.0),
    1.0,
    400,
  )
  rough_absolute(real_grid[400], real_reference, 1.0e-4)
  rough_absolute((complex_grid[400] - complex_reference).abs(), 0.0, 1.0e-4)
}

///|
test "roughhestonmodel.cpp::testRiemannLiouvilleIntegral" {
  let steps = 500
  let maturity = 2.0
  let dt = maturity / steps.to_double()
  let gamma = @distributions.GammaFunction::new()
  for p in [1.0, 2.0, 3.0] {
    let real = Array::makei(steps + 1, i => {
      @core_math.pow(i.to_double() * dt, p)
    })
    let complex = real.map(y => rough_complex(y, imag=y))
    for alpha in [0.0, 0.25, 0.6, 1.0] {
      let expected = gamma.value(p + 1.0) /
        gamma.value(p + 1.0 + alpha) *
        @core_math.pow(maturity, p + alpha)
      let tolerance = if p == 1.0 { 1.0e-12 } else { 5.0e-5 }
      rough_absolute(
        @ode.riemann_liouville_integral(real[:], alpha, dt),
        expected,
        tolerance,
      )
      let calculated = @ode.riemann_liouville_integral(complex[:], alpha, dt)
      rough_absolute(
        (calculated - rough_complex(expected, imag=expected)).abs(),
        0.0,
        tolerance,
      )
    }
  }
}

///|
test "roughhestonmodel.cpp::testRiemannLiouvilleWeightReuse" {
  for steps in [1, 2, 256] {
    let real = Array::makei(steps + 1, i => {
      let x = i.to_double() / steps.to_double()
      @core_math.exp(-0.7 * x) * (1.0 + x * x)
    })
    let complex = Array::makei(steps + 1, i => {
      let x = i.to_double() / steps.to_double()
      rough_complex(real[i], imag=@core_math.sin(37.0 * x))
    })
    for alpha in [0.0, 0.25, 1.0] {
      let reused = @ode.RiemannLiouvilleWeights::new(alpha, steps)
      for dt in [1.0e-3, 0.5] {
        assert_eq(
          reused.integrate(real[:], dt),
          @ode.riemann_liouville_integral(real[:], alpha, dt),
        )
        let calculated = reused.integrate(complex[:], dt)
        let expected = @ode.riemann_liouville_integral(complex[:], alpha, dt)
        assert_eq(calculated.real(), expected.real())
        assert_eq(calculated.imag(), expected.imag())
      }
    }
  }
  let steps = 64
  let dt = 0.01
  let grid = Array::makei(steps + 1, i => 1.0 + @core_math.sin(i.to_double()))
  let mut trapezoid = 0.5 * (grid[0] + grid[steps])
  for i in 1..<steps {
    trapezoid += grid[i]
  }
  @testkit.assert_close_percent(
    @ode.RiemannLiouvilleWeights::new(1.0, steps).integrate(grid[:], dt),
    trapezoid * dt,
    1.0e-10,
  )
  rough_expect_requirement(fn() raise {
    @ode.RiemannLiouvilleWeights::new(0.6, 0)
  })
  rough_expect_requirement(fn() raise {
    @ode.RiemannLiouvilleWeights::new(-1.0e-8, steps)
  })
  rough_expect_requirement(fn() raise {
    @ode.RiemannLiouvilleWeights::new(0.6, steps - 1).integrate(grid[:], dt)
  })
  rough_expect_requirement(fn() raise {
    @ode.RiemannLiouvilleWeights::new(0.6, steps).integrate(grid[:], 0.0)
  })
}

///|
test "roughhestonmodel.cpp::testFractionalKernelApproximation" {
  let t_max = 1.0
  let gamma = @distributions.GammaFunction::new()
  for hurst in [0.05, 0.1, 0.3] {
    let alpha = hurst + 0.5
    let normalizer = gamma.value(alpha)
    let mut previous_error = @base.QL_MAX_REAL
    for n in [10, 20, 40, 80] {
      let kernel = @ode.FractionalKernelApproximation::new(alpha, n, t_max)
      assert_eq(kernel.size(), n)
      let weights = kernel.weights()
      let rates = kernel.rates()
      for i in 0..<n {
        assert_true(weights[i] >= 0.0 && rates[i] >= 0.0)
        if i > 0 {
          assert_true(rates[i] > rates[i - 1])
        }
      }
      let m = 6.0
      let q = 4000
      let mut error = 0.0
      for j in 0..<q {
        let u = (j.to_double() + 0.5) / q.to_double()
        let t = t_max * @core_math.pow(u, m)
        let weight = t_max * m * @core_math.pow(u, m - 1.0) / q.to_double()
        let exact = @core_math.pow(t, alpha - 1.0) / normalizer
        error += weight * (kernel.evaluate(t) - exact).abs()
      }
      error /= @core_math.pow(t_max, alpha) / gamma.value(1.0 + alpha)
      assert_true(
        error <= previous_error / 1.7,
        msg="H \{hurst}, factors \{n}, error \{error}",
      )
      previous_error = error
    }
  }
  let classical = @ode.FractionalKernelApproximation::new(1.0, 20, t_max)
  let weights = classical.weights()
  let tolerance = 10.0 * @base.QL_EPSILON
  rough_absolute(weights[0], 1.0, tolerance)
  assert_eq(classical.rates()[0], 0.0)
  for i in 1..<classical.size() {
    rough_absolute(weights[i], 0.0, tolerance)
  }
  for t in [0.1, 0.5, 1.0] {
    rough_absolute(classical.evaluate(t), 1.0, tolerance)
  }
}

///|
priv struct RoughTestMarket {
  today : @time.Date
  dc : @time.DayCounter
  risk_free : @observe.Handle[&@yield.YieldTermStructure]
  dividend : @observe.Handle[&@yield.YieldTermStructure]
  spot : @observe.Handle[&@quotes.Quote]
}

///|
fn RoughTestMarket::new(r : Double, q : Double) -> Self raise @base.QlError {
  let today = @time.Date::new(2026, 7, 2)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(@yield.FlatForward::with_rate(today, r, dc)))
  dividend.link_to(Some(@yield.FlatForward::with_rate(today, q, dc)))
  @observe.Settings::set(evaluation_date=Some(today))
  { today, dc, risk_free, dividend, spot: @quotes.make_quote_handle(100.0), }
}

///|
fn RoughTestMarket::process(
  self : Self,
  v0~ : Double = 0.04,
  kappa~ : Double = 0.3,
  theta~ : Double = 0.04,
  sigma~ : Double = 0.4,
  rho~ : Double = -0.7,
) -> @heston.HestonProcess raise @base.QlError {
  @heston.HestonProcess::new(
    self.risk_free,
    self.dividend,
    self.spot,
    v0,
    kappa,
    theta,
    sigma,
    rho,
  )
}

///|
fn RoughTestMarket::model(
  self : Self,
  hurst : Double,
) -> @equity.RoughHestonModel raise @base.QlError {
  @equity.RoughHestonModel::new(self.process(), hurst)
}

///|
fn RoughTestMarket::forward_and_discount(
  self : Self,
  t : Double,
) -> (Double, Double) raise {
  let df = @yield.YieldTermStructure::discount_time(self.risk_free.get(), t)
  let dq = @yield.YieldTermStructure::discount_time(self.dividend.get(), t)
  (self.spot.get().value() * dq / df, df)
}

///|
fn RoughTestMarket::vanilla(
  self : Self,
  payoff : @instruments.PlainVanillaPayoff,
  months : Int32,
) -> @options.VanillaOption raise @base.QlError {
  let maturity = self.today.add_period(@time.Period::new(months, Months))
  @options.VanillaOption::new(
    payoff,
    @valuation.EuropeanExercise::new(maturity),
  )
}

///|
test "roughhestonmodel.cpp::testWeightCacheInvalidation" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.01)
    let process = market.process(kappa=1.5, sigma=0.3)
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 100.0)
    for
      approximation in [
        @vanilla_heston.Approximation::AdamsPredictorCorrector,
        @vanilla_heston.Approximation::Pade,
      ] {
      let model = @equity.RoughHestonModel::new(process, 0.1)
      let engine = AnalyticRoughHestonEngine::new(
        model,
        time_steps=64,
        approximation~,
      )
      let first = engine.price_vanilla_payoff(payoff, 1.0)
      let parameters = @models.CalibratedModel::params(model)
      parameters[5] = 0.3
      @models.CalibratedModel::set_params(model, parameters)
      let moved = engine.price_vanilla_payoff(payoff, 1.0)
      let reference = AnalyticRoughHestonEngine::new(
        @equity.RoughHestonModel::new(process, 0.3),
        time_steps=64,
        approximation~,
      )
      rough_absolute(
        moved,
        reference.price_vanilla_payoff(payoff, 1.0),
        1.0e-12,
      )
      assert_true((moved - first).abs() >= 1.0e-6)
    }
  })
}

///|
test "roughhestonmodel.cpp::testEquivalenceWithHestonModel" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.05, 0.02)
    for (sigma, rho) in [(0.5, -0.75), (0.5, 0.02), (0.1, -0.75)] {
      let process = market.process(v0=0.05, kappa=1.5, sigma~, rho~)
      let rough = AnalyticRoughHestonEngine::new(
        @equity.RoughHestonModel::new(process, 0.5),
        time_steps=512,
      )
      let classical = AnalyticHestonEngine::new(
        @equity.HestonModel::new(process),
        integration_order=192,
      )
      for u in [0.5, 1.0, 5.0, 10.0, 25.0, 50.0] {
        for t in [0.5, 2.0] {
          let z = rough_complex(u, imag=-0.5)
          rough_absolute(
            (rough.chf(z, t) - classical.chf(z, t)).abs(),
            0.0,
            1.0e-5,
          )
        }
      }
      for option_type in [@valuation.Call, @valuation.Put] {
        for strike in [80.0, 90.0, 100.0, 110.0, 125.0] {
          for months in [6, 12, 24] {
            let option = market.vanilla(
              @instruments.PlainVanillaPayoff::new(option_type, strike),
              months,
            )
            option.set_pricing_engine(rough)
            let calculated = @valuation.Instrument::npv(option)
            option.set_pricing_engine(classical)
            let expected = @valuation.Instrument::npv(option)
            rough_absolute(calculated, expected, 5.0e-4)
          }
        }
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testIntegrationAlgorithmConsistency" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.0)
    let model = market.model(0.1)
    let laguerre = AnalyticRoughHestonEngine::new(model)
    let lobatto = AnalyticRoughHestonEngine::with_integration(
      model,
      Integration::gauss_lobatto(1.0e-10, 1.0e-10, max_evaluations=100000),
    )
    for strike in [75.0, 100.0, 130.0] {
      for months in [3, 12] {
        let option = market.vanilla(
          @instruments.PlainVanillaPayoff::new(Call, strike),
          months,
        )
        option.set_pricing_engine(laguerre)
        let expected = @valuation.Instrument::npv(option)
        option.set_pricing_engine(lobatto)
        rough_absolute(@valuation.Instrument::npv(option), expected, 1.0e-6)
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testKnownReferenceValues" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.0)
    let engine = AnalyticRoughHestonEngine::new(
      market.model(0.1),
      time_steps=512,
    )
    // Independent NumPy/SciPy reference prices from the upstream test.
    for
      (t, strike, expected) in [
        (0.25, 75.0, 25.762400),
        (0.25, 100.0, 3.793313),
        (0.25, 130.0, 0.001586),
        (1.0, 75.0, 28.394103),
        (1.0, 100.0, 8.336634),
        (1.0, 130.0, 0.202295),
        (2.0, 75.0, 31.520600),
        (2.0, 100.0, 12.722717),
        (2.0, 130.0, 1.285820),
      ] {
      let calculated = engine.price_vanilla_payoff(
        @instruments.PlainVanillaPayoff::new(Call, strike),
        t,
      )
      rough_absolute(calculated, expected, 5.0e-4)
    }
  })
}

///|
test "roughhestonmodel.cpp::testPutCallParity" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.01)
    for hurst in [0.1, 0.3, 0.5] {
      let engine = AnalyticRoughHestonEngine::new(market.model(hurst))
      for strike in [70.0, 100.0, 130.0] {
        for t in [0.1, 1.0, 2.0] {
          let call = engine.price_vanilla_payoff(
            @instruments.PlainVanillaPayoff::new(Call, strike),
            t,
          )
          let put = engine.price_vanilla_payoff(
            @instruments.PlainVanillaPayoff::new(Put, strike),
            t,
          )
          let (forward, discount) = market.forward_and_discount(t)
          rough_absolute(call - put, (forward - strike) * discount, 1.0e-6)
        }
      }
    }
  })
}

///|
fn check_rough_call_bounds(
  hurst : Double,
  approximation : Approximation,
  strikes : ArrayView[Double],
) -> Unit raise {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.01)
    let engine = AnalyticRoughHestonEngine::new(
      market.model(hurst),
      approximation~,
    )
    let t = 1.0
    let (forward, discount) = market.forward_and_discount(t)
    let prices = []
    for strike in strikes {
      prices.push(
        engine.price_vanilla_payoff(
          @instruments.PlainVanillaPayoff::new(Call, strike),
          t,
        ),
      )
    }
    for i, strike in strikes {
      let lower = (forward - strike).max(0.0) * discount
      let upper = forward * discount
      assert_true(
        prices[i] >= lower - 1.0e-8 && prices[i] <= upper + 1.0e-8,
        msg="strike \{strike}, price \{prices[i]}",
      )
      if i > 0 {
        assert_true(
          prices[i] <= prices[i - 1] + 1.0e-8,
          msg="decreasing price at strike \{strike}",
        )
      }
      if i > 0 && i + 1 < strikes.length() {
        let second_difference = prices[i + 1] - 2.0 * prices[i] + prices[i - 1]
        assert_true(
          second_difference >= -1.0e-6,
          msg="convex price at strike \{strike}",
        )
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testMonotonicityAndBounds" {
  check_rough_call_bounds(0.15, AdamsPredictorCorrector, [
    60.0, 70.0, 80.0, 90.0, 100.0, 110.0, 120.0, 130.0, 140.0,
  ])
}

///|
test "roughhestonmodel.cpp::testPadeMonotonicityAndBounds" {
  check_rough_call_bounds(0.1, Pade, [
    70.0, 80.0, 90.0, 100.0, 110.0, 120.0, 130.0,
  ])
}

///|
test "roughhestonmodel.cpp::testInputValidation" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.0)
    let model = market.model(0.15)
    let no_steps = "at least one time step required"
    let invalid_alpha = "must be in (-1, 0)"
    let nonpositive_maturity = "maturity must be positive"
    rough_expect_requirement(
      fn() raise { AnalyticRoughHestonEngine::new(model, time_steps=0) },
      message=no_steps,
    )
    let integration = Integration::gauss_laguerre(integration_order=128)
    rough_expect_requirement(
      fn() raise {
        AnalyticRoughHestonEngine::with_integration(
          model,
          integration,
          time_steps=0,
        )
      },
      message=no_steps,
    )
    for alpha in [0.0, -1.0, 0.5] {
      rough_expect_requirement(
        fn() raise {
          AnalyticRoughHestonEngine::with_integration(
            model,
            integration,
            alpha~,
          )
        },
        message=invalid_alpha,
      )
    }
    let engine = AnalyticRoughHestonEngine::new(model)
    let payoff = @instruments.PlainVanillaPayoff::new(Call, 100.0)
    for maturity in [0.0, -1.0] {
      rough_expect_requirement(
        fn() raise { engine.price_vanilla_payoff(payoff, maturity) },
        message=nonpositive_maturity,
      )
    }
    let american = @options.VanillaOption::new(
      payoff,
      @valuation.AmericanExercise::new(
        market.today,
        market.today.add_period(@time.Period::new(1, Years)),
      ),
    )
    american.set_pricing_engine(engine)
    rough_expect_requirement(
      fn() raise { @valuation.Instrument::npv(american) },
      message="not an European option",
    )
  })
}

///|
fn rough_atm_skew(
  engine : AnalyticRoughHestonEngine,
  t : Double,
) -> Double raise {
  let dk = 0.02
  let iv = []
  for shift in [-dk, dk] {
    let strike = 100.0 * @core_math.exp(shift)
    let price = engine.price_vanilla_payoff(
      @instruments.PlainVanillaPayoff::new(Call, strike),
      t,
    )
    iv.push(
      @formulas.black_formula_implied_std_dev(Call, strike, 100.0, price) /
      t.sqrt(),
    )
  }
  (iv[1] - iv[0]) / (2.0 * dk)
}

///|
test "roughhestonmodel.cpp::testShortMaturitySkewExplosion" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.0, 0.0)
    let t1 = 0.1
    let t2 = 0.4
    let flat = AnalyticRoughHestonEngine::new(market.model(0.5), time_steps=512)
    let flat_ratio = rough_atm_skew(flat, t1) / rough_atm_skew(flat, t2)
    for hurst in [0.05, 0.1, 0.3] {
      let engine = AnalyticRoughHestonEngine::new(
        market.model(hurst),
        time_steps=512,
      )
      let ratio = rough_atm_skew(engine, t1) / rough_atm_skew(engine, t2)
      let expected = @core_math.pow(t1 / t2, hurst - 0.5)
      rough_absolute(ratio, expected, 0.15 * expected)
      assert_true(flat_ratio <= 0.5 * (ratio + 1.0))
    }
  })
}

///|
test "roughhestonmodel.cpp::testPadeRiccatiAsymptotics" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.0, 0.0)
    let kappa = 0.3
    let sigma = 0.4
    let rho = -0.7
    let imaginary_unit = rough_complex(0.0, imag=1.0)
    for hurst in [0.1, 0.3] {
      let a = hurst + 0.5
      let engine = AnalyticRoughHestonEngine::new(
        market.model(hurst),
        approximation=Pade,
      )
      for u in [0.5, 2.0, 5.0] {
        let z = rough_complex(u, imag=-0.5)
        let b1 = (z.mul_real(-0.5) * (z + imaginary_unit)).div_real(
          @distributions.GammaFunction::new().value(1.0 + a),
        )
        let t_short = 1.0e-7
        let ratio = engine
          .riccati_solution(z, t_short)
          .div_real(@core_math.pow(t_short, a))
        assert_true((ratio - b1).abs() / b1.abs() <= 1.0e-3)
        let w = rough_complex(kappa / sigma) - imaginary_unit * z.mul_real(rho)
        let root = (z * (z + imaginary_unit) + w * w).sqrt()
        let g0 = (w - root).div_real(sigma)
        let h_long = engine.riccati_solution(z, 1.0e8)
        assert_true((h_long - g0).abs() / g0.abs() <= 1.0e-3)
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testPadeTrivialContour" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.0, 0.0)
    for hurst in [0.05, 0.2, 0.4] {
      let engine = AnalyticRoughHestonEngine::new(
        market.model(hurst),
        approximation=Pade,
      )
      for z in [rough_complex(0.0), rough_complex(0.0, imag=-1.0)] {
        for t in [0.01, 1.0, 5.0] {
          rough_absolute(engine.riccati_solution(z, t).abs(), 0.0, 1.0e-10)
        }
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testPadeAgainstAdamsRiccati" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.0, 0.0)
    for hurst in [0.05, 0.1, 0.2] {
      for rho in [-0.7, 0.3] {
        let model = @equity.RoughHestonModel::new(market.process(rho~), hurst)
        let adams = AnalyticRoughHestonEngine::new(model, time_steps=1024)
        let pade = AnalyticRoughHestonEngine::new(model, approximation=Pade)
        let mut max_error = 0.0
        for u in [0.5, 1.0, 2.0, 5.0, 10.0, 20.0] {
          for t in [0.25, 1.0, 2.0] {
            let z = rough_complex(u, imag=-0.5)
            let reference = adams.riccati_solution(z, t)
            let approximate = pade.riccati_solution(z, t)
            max_error = max_error.max(
              (approximate - reference).abs() / reference.abs(),
            )
          }
        }
        assert_true(
          max_error <= 2.0e-2,
          msg="H \{hurst}, rho \{rho}, error \{max_error}",
        )
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testPadeAgainstAdamsPricing" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.01)
    for hurst in [0.05, 0.1, 0.2] {
      for rho in [-0.7, 0.3] {
        let model = @equity.RoughHestonModel::new(market.process(rho~), hurst)
        let adams = AnalyticRoughHestonEngine::new(model, time_steps=512)
        let pade = AnalyticRoughHestonEngine::new(model, approximation=Pade)
        for option_type in [@valuation.Call, @valuation.Put] {
          for strike in [80.0, 90.0, 100.0, 110.0, 120.0] {
            for t in [0.25, 1.0, 2.0] {
              let payoff = @instruments.PlainVanillaPayoff::new(
                option_type, strike,
              )
              rough_absolute(
                pade.price_vanilla_payoff(payoff, t),
                adams.price_vanilla_payoff(payoff, t),
                5.0e-2,
              )
            }
          }
        }
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testPadeHestonLimit" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.05, 0.02)
    let process = market.process(v0=0.05, kappa=1.5, sigma=0.5, rho=-0.75)
    let pade = AnalyticRoughHestonEngine::new(
      @equity.RoughHestonModel::new(process, 0.5),
      approximation=Pade,
    )
    let heston = AnalyticHestonEngine::new(
      @equity.HestonModel::new(process),
      integration_order=192,
    )
    for option_type in [@valuation.Call, @valuation.Put] {
      for strike in [80.0, 90.0, 100.0, 110.0, 125.0] {
        for months in [6, 12, 24] {
          let option = market.vanilla(
            @instruments.PlainVanillaPayoff::new(option_type, strike),
            months,
          )
          option.set_pricing_engine(pade)
          let calculated = @valuation.Instrument::npv(option)
          option.set_pricing_engine(heston)
          let expected = @valuation.Instrument::npv(option)
          rough_absolute(calculated, expected, 0.05.max(0.04 * expected))
        }
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testLiftedAgainstAdamsRiccati" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.0, 0.0)
    for hurst in [0.05, 0.1, 0.2] {
      for rho in [-0.7, 0.3] {
        let model = @equity.RoughHestonModel::new(market.process(rho~), hurst)
        let adams = AnalyticRoughHestonEngine::new(model, time_steps=1024)
        let contour = []
        for u in [0.5, 1.0, 2.0, 5.0, 10.0, 20.0] {
          for t in [0.25, 1.0, 2.0] {
            let z = rough_complex(u, imag=-0.5)
            contour.push((z, t, adams.riccati_solution(z, t)))
          }
        }
        let mut previous_error = @base.QL_MAX_REAL
        for n in [10, 40, 160] {
          let lifted = AnalyticRoughHestonEngine::new(
            model,
            time_steps=512,
            approximation=Lifted,
            n_factors=n,
          )
          let mut max_error = 0.0
          for (z, t, reference) in contour {
            let approximate = lifted.riccati_solution(z, t)
            max_error = max_error.max(
              (approximate - reference).abs() / reference.abs(),
            )
          }
          assert_true(
            max_error <= previous_error / 6.0,
            msg="H \{hurst}, rho \{rho}, factors \{n}, error \{max_error}, previous \{previous_error}",
          )
          previous_error = max_error
        }
        assert_true(
          previous_error <= 5.0e-3,
          msg="H \{hurst}, rho \{rho}, error \{previous_error}",
        )
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testLiftedHestonLimit" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.05, 0.02)
    let process = market.process(v0=0.05, kappa=1.5, sigma=0.5, rho=-0.75)
    let lifted = AnalyticRoughHestonEngine::new(
      @equity.RoughHestonModel::new(process, 0.5),
      approximation=Lifted,
    )
    let classical = AnalyticHestonEngine::new(
      @equity.HestonModel::new(process),
      integration_order=192,
    )
    for strike in [80.0, 90.0, 100.0, 110.0, 125.0] {
      for months in [6, 12, 24] {
        let maturity = market.today.add_period(
          @time.Period::new(months, Months),
        )
        let payoff = @instruments.PlainVanillaPayoff::new(Call, strike)
        let option = @options.VanillaOption::new(
          payoff,
          @valuation.EuropeanExercise::new(maturity),
        )
        option.set_pricing_engine(classical)
        let reference = @valuation.Instrument::npv(option)
        rough_absolute(
          lifted.price_vanilla_payoff_at_date(payoff, maturity),
          reference,
          5.0e-4,
        )
      }
    }
  })
}

///|
test "roughhestonmodel.cpp::testLiftedAgainstAdamsPricing" {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.03, 0.01)
    for hurst in [0.05, 0.1, 0.2] {
      for rho in [-0.7, 0.3] {
        let model = @equity.RoughHestonModel::new(market.process(rho~), hurst)
        let adams = AnalyticRoughHestonEngine::new(model, time_steps=1024)
        let references = []
        for strike in [80.0, 90.0, 100.0, 110.0, 120.0] {
          for t in [0.25, 1.0, 2.0] {
            let payoff = @instruments.PlainVanillaPayoff::new(Call, strike)
            references.push((payoff, t, adams.price_vanilla_payoff(payoff, t)))
          }
        }
        let mut previous_error = @base.QL_MAX_REAL
        for n in [10, 40, 160] {
          let lifted = AnalyticRoughHestonEngine::new(
            model,
            time_steps=512,
            approximation=Lifted,
            n_factors=n,
          )
          let mut max_error = 0.0
          for (payoff, t, reference) in references {
            let approximate = lifted.price_vanilla_payoff(payoff, t)
            max_error = max_error.max((approximate - reference).abs())
          }
          assert_true(
            max_error <= previous_error / 4.0,
            msg="H \{hurst}, rho \{rho}, factors \{n}, error \{max_error}, previous \{previous_error}",
          )
          previous_error = max_error
        }
        assert_true(
          previous_error <= 3.0e-3,
          msg="H \{hurst}, rho \{rho}, error \{previous_error}",
        )
      }
    }
  })
}

///|
fn check_rough_calibration(approximation : Approximation) -> Unit raise {
  @testkit.with_saved_settings(fn() raise {
    let market = RoughTestMarket::new(0.02, 0.0)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let hurst = 0.12
    let true_model = @equity.RoughHestonModel::new(
      market.process(v0=0.0225, kappa=0.6, sigma=0.35, rho=-0.65),
      hurst,
    )
    let true_engine = AnalyticRoughHestonEngine::new(
      true_model,
      integration_order=64,
      approximation~,
    )
    let helpers : Array[@equity.HestonModelHelper] = []
    for months in [3, 6, 12, 24] {
      let maturity = @time.Period::new(months, Months)
      let maturity_date = market.today.add_period(maturity)
      let t = market.dc.year_fraction(market.today, maturity_date)
      let df = @yield.YieldTermStructure::discount(
        market.risk_free.get(),
        maturity_date,
      )
      let dq = @yield.YieldTermStructure::discount(
        market.dividend.get(),
        maturity_date,
      )
      let forward = market.spot.get().value() * dq / df
      for strike in [80.0, 90.0, 100.0, 110.0, 120.0] {
        let payoff = @instruments.PlainVanillaPayoff::new(Call, strike)
        let price = true_engine.price_vanilla_payoff_at_date(
          payoff, maturity_date,
        )
        let implied_vol = @formulas.black_formula_implied_std_dev(
            Call,
            strike,
            forward,
            price,
            discount=df,
          ) /
          t.sqrt()
        helpers.push(
          @equity.HestonModelHelper::with_quote(
            maturity,
            calendar,
            market.spot,
            strike,
            @quotes.make_quote_handle(implied_vol),
            market.risk_free,
            market.dividend,
            error_type=ImpliedVolError,
          ),
        )
      }
    }
    let model = @equity.RoughHestonModel::new(
      market.process(kappa=1.0, theta=0.02, sigma=0.25, rho=-0.4),
      0.2,
    )
    let engine = AnalyticRoughHestonEngine::new(
      model,
      integration_order=64,
      approximation~,
    )
    let calibration_helpers : Array[&@models.CalibrationHelper] = []
    for helper in helpers {
      @models.BlackCalibrationHelper::set_pricing_engine(helper, Some(engine))
      calibration_helpers.push(helper)
    }
    let optimizer = @optimization.LevenbergMarquardt::new(
      epsfcn=1.0e-8,
      xtol=1.0e-8,
      gtol=1.0e-8,
    )
    @models.CalibratedModel::calibrate(
      model,
      calibration_helpers[:],
      optimizer,
      @optimization.EndCriteria::new(400, 40, 1.0e-8, 1.0e-8, 1.0e-8),
    )
    let mut sse = 0.0
    for helper in helpers {
      let error = @models.BlackCalibrationHelper::calibration_error(helper)
      sse += error * error
    }
    assert_true(sse <= 1.0e-8, msg="calibration sum of squared errors \{sse}")
    rough_absolute(model.hurst(), hurst, 0.02)
  })
}

///|
test "roughhestonmodel.cpp::testCalibration" {
  check_rough_calibration(AdamsPredictorCorrector)
}

///|
test "roughhestonmodel.cpp::testPadeCalibration" {
  check_rough_calibration(Pade)
}

///|
test "roughhestonmodel.cpp::testLiftedCalibration" {
  check_rough_calibration(Lifted)
}
