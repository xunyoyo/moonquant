// Ported from QuantLib v1.44 test-suite/g2process.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Junjie Guo

///|
fn with_g2_evaluation_date(body : () -> Unit raise) -> Unit raise {
  @testkit.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 15)))
    body()
  })
}

///|
fn g2_flat_curve(
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
    0,
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
    rate,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn reference_phi(
  curve : @observe.Handle[&@yield.YieldTermStructure],
  t : Double,
  a : Double,
  sigma : Double,
  b : Double,
  eta : Double,
  rho : Double,
) -> Double raise {
  let forward = @yield.YieldTermStructure::forward_rate_times(
    curve.get(),
    t,
    t,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let temp1 = sigma * (1.0 - @math.exp(-a * t)) / a
  let temp2 = eta * (1.0 - @math.exp(-b * t)) / b
  0.5 * temp1 * temp1 + 0.5 * temp2 * temp2 + rho * temp1 * temp2 + forward
}

///|
test "g2process.cpp::testG2ProcessDriftIncludesTermStructure" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.1, 0.01, 0.2, 0.013, -0.5)
    let param_only = @rates.G2Process::new(a, sigma, b, eta, rho)
    let with_curve = @rates.G2Process::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=g2_flat_curve(0.04),
    )
    let t = 1.5
    let z = @linear_algebra.QlArray::from_iter([0.002, -0.003].iter())
    let d1 = @processes.StochasticProcess::drift(param_only, t, z)
    let d2 = @processes.StochasticProcess::drift(with_curve, t, z)
    @testkit.assert_golden(d1[1], d2[1], atol=1.0e-12, rtol=0.0)

    let h = 1.0e-4
    let phi_t = with_curve.phi(t)
    let phi_th = with_curve.phi(t + h)
    let expected_delta = a * phi_t + (phi_th - phi_t) / h
    @testkit.assert_golden(
      d2[0] - d1[0],
      expected_delta,
      atol=1.0e-10,
      rtol=0.0,
    )

    let diff1 = @processes.StochasticProcess::diffusion(param_only, t, z)
    let diff2 = @processes.StochasticProcess::diffusion(with_curve, t, z)
    for i in 0..<2 {
      for j in 0..<2 {
        @testkit.assert_golden(
          diff1[(i, j)],
          diff2[(i, j)],
          atol=1.0e-14,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "g2process.cpp::testG2ProcessPhiAndShortRate" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.1, 0.01, 0.2, 0.013, -0.5)
    let curve = g2_flat_curve(0.03)
    let process = @rates.G2Process::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=curve,
    )
    let tol = 1.0e-12
    for t in [0.25, 1.0, 5.0, 10.0] {
      @testkit.assert_golden(
        process.phi(t),
        reference_phi(curve, t, a, sigma, b, eta, rho),
        atol=tol,
        rtol=0.0,
      )
    }
    for z1 in [-0.01, 0.0, 0.005] {
      for z2 in [-0.002, 0.0, 0.004] {
        @testkit.assert_golden(
          process.shortRate(1.0, z1, z2),
          z1 + z2,
          atol=tol,
          rtol=0.0,
        )
      }
    }

    let iv = @processes.StochasticProcess::initial_values(process)
    let expected_r0 = reference_phi(curve, 0.0, a, sigma, b, eta, rho)
    @testkit.assert_golden(iv[0] + iv[1], expected_r0, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(process.x0(), expected_r0, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(process.y0(), 0.0, atol=1.0e-14, rtol=0.0)
  })
}

///|
test "g2process.cpp::testG2ProcessPhiMatchesG2Model" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.12, 0.011, 0.17, 0.009, -0.3)
    let curve = g2_flat_curve(0.025)
    let process = @rates.G2Process::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=curve,
    )
    let model = @twofactormodels.G2::new(curve, a~, sigma~, b~, eta~, rho~)
    // The non-optional dynamics result enforces BOOST_REQUIRE(dyn).
    let dynamics : &@shortrate.TwoFactorShortRateDynamics = model.dynamics()
    for t in [0.1, 0.5, 2.0, 7.5, 20.0] {
      let from_model = dynamics.short_rate(t, 0.0, 0.0)
      @testkit.assert_golden(process.phi(t), from_model, atol=1.0e-12, rtol=0.0)
    }
  })
}

///|
test "g2process.cpp::testG2ProcessExpectationConsistentWithCurve" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.1, 0.01, 0.2, 0.013, -0.4)
    let curve = g2_flat_curve(0.035)
    let process = @rates.G2Process::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=curve,
    )
    let iv = @processes.StochasticProcess::initial_values(process)
    for t in [0.1, 0.5, 2.0, 5.0, 10.0] {
      let expected_state = @processes.StochasticProcess::expectation(
        process, 0.0, iv, t,
      )
      @testkit.assert_golden(
        expected_state[0] + expected_state[1],
        process.phi(t),
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  })
}

///|
test "g2process.cpp::testG2ProcessPhiRequiresTermStructure" {
  let process = @rates.G2Process::new(0.1, 0.01, 0.2, 0.013, -0.5)
  assert_true(process.termStructure().empty())
  let result = Ok(process.phi(1.0)) catch { error => Err(error) }
  assert_true(
    result
    is Err(@base.QlError::Requirement("no term structure given to G2Process")),
  )

  let _ = process.shortRate(1.0, 0.01, 0.01)
  @testkit.assert_golden(
    process.shortRate(1.0, 0.01, 0.02),
    0.03,
    atol=1.0e-14,
    rtol=0.0,
  )
  let iv = @processes.StochasticProcess::initial_values(process)
  @testkit.assert_golden(iv[0], 0.0, atol=1.0e-14, rtol=0.0)
  @testkit.assert_golden(iv[1], 0.0, atol=1.0e-14, rtol=0.0)
}

///|
test "g2process.cpp::testG2ProcessObservesTermStructure" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.1, 0.01, 0.2, 0.013, -0.5)
    let rate = @quotes.SimpleQuote::new(Some(0.02))
    let flat_forward : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days(
      0,
      @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
      @quotes.quote_handle(rate),
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let curve = @observe.Handle::new(curve => @observe.Observable::node(curve))
    curve.link_to(Some(flat_forward))
    let process = @rates.G2Process::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=curve,
    )

    let t = 2.0
    let before = process.phi(t)
    rate.set_value(0.05)
    let after = process.phi(t)
    @testkit.assert_golden(after - before, 0.03, atol=1.0e-10, rtol=0.0)
  })
}

///|
test "g2process.cpp::testG2ProcessPathGeneratorMatchesCurve" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.1, 0.01, 0.2, 0.013, -0.3)
    let curve = g2_flat_curve(0.03)
    let process = @rates.G2Process::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=curve,
    )
    let horizon = 5.0
    let steps = 50
    let grid = @lattice.TimeGrid::new(horizon, steps)
    let dimension = @processes.StochasticProcess::factors(process) * steps
    let rsg = @randomnumbers.pseudo_random().make_sequence_generator(
      dimension,
      seed=42,
    )
    let generator = @montecarlo.MultiPathGenerator::new(
      process,
      grid,
      rsg,
      brownian_bridge=false,
    )

    let n_paths = 20000
    let sum_r = FixedArray::make(steps + 1, 0.0)
    for _ in 0..<n_paths {
      let mp = generator.next().value
      for i in 0..<=steps {
        sum_r[i] += mp[0][i] + mp[1][i]
      }
    }
    for i in 0..<=steps {
      let mean_r = sum_r[i] / n_paths.to_double()
      @testkit.assert_golden(
        mean_r,
        process.phi(grid[i]),
        atol=5.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "g2process.cpp::testG2ForwardProcessPhiAndShortRate" {
  with_g2_evaluation_date(fn() raise {
    let (a, sigma, b, eta, rho) = (0.1, 0.01, 0.2, 0.013, -0.5)
    let curve = g2_flat_curve(0.035)
    let fwd = @rates.G2ForwardProcess::new(
      a,
      sigma,
      b,
      eta,
      rho,
      term_structure=curve,
    )
    let tol = 1.0e-12
    for t in [0.25, 1.0, 5.0] {
      @testkit.assert_golden(
        fwd.phi(t),
        reference_phi(curve, t, a, sigma, b, eta, rho),
        atol=tol,
        rtol=0.0,
      )
      @testkit.assert_golden(
        fwd.shortRate(t, 0.002, -0.001),
        0.001,
        atol=tol,
        rtol=0.0,
      )
    }

    let param_only = @rates.G2ForwardProcess::new(a, sigma, b, eta, rho)
    assert_true(param_only.termStructure().empty())
    let result = Ok(param_only.phi(1.0)) catch { error => Err(error) }
    assert_true(
      result
      is Err(@base.QlError::Requirement("no term structure given to G2Process")),
    )
    let _ = param_only.shortRate(1.0, 0.01, 0.01)
  })
}
