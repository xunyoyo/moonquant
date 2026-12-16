// Ported from QuantLib v1.44 test-suite/riskneutraldensitycalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Johannes Göttker-Schnetmann
// Copyright (C) 2015, 2016 Klaus Spanderen
// Copyright (C) 2026 Yassine Idyiahia

///|
test "riskneutraldensitycalculator.cpp::testDensityAgainstOptionPrices" {
  let today = @time.Date::new(2016, 10, 3)
  let r = rnd_curve(today, 0.075)
  let q = rnd_curve(today, 0.04)
  let bsm = rnd_bsm(today, @quotes.make_quote_handle(100.0), r, q, 0.27)
  for t in [0.5, 1.0, 2.0] {
    let sd = 0.27 * t.sqrt()
    let df = r.get().discount_time(t)
    let fwd = 100.0 * q.get().discount_time(t) / df
    for k in [75.0, 100.0, 150.0] {
      let x = @math.ln(k)
      let tol = 10.0 * @base.QL_EPSILON.sqrt()
      let delta = k * @base.QL_EPSILON.sqrt()
      fn sensitivity(k : Double) -> Double raise {
        @formulas.BlackCalculator::new(Put, k, fwd, sd, discount=df).strike_sensitivity()
      }
      rnd_abs(bsm.cdf(x, t), sensitivity(k) / df, tol)
      rnd_abs(
        bsm.pdf(x, t),
        k /
        df *
        (sensitivity(k + delta) - sensitivity(k - delta)) /
        (2.0 * delta),
        tol,
      )
    }
  }
}

///|
test "riskneutraldensitycalculator.cpp::testBSMagainstHestonRND" {
  let today = @time.Date::new(2016, 10, 3)
  let r = rnd_curve(today, 0.155)
  let q = rnd_curve(today, 0.0721)
  let spot = @quotes.make_quote_handle(10.0)
  let v = 0.27
  let bsm = rnd_bsm(today, spot, r, q, v)
  let heston = @models.HestonRNDCalculator::new(
    @heston.HestonProcess::new(r, q, spot, v * v, 1.0, v * v, 0.0001, -0.75),
    integration_eps=1.0e-8,
  )
  for t in [0.5, 1.0, 2.0] {
    for k in [7.5, 10.0, 15.0] {
      let x = @math.ln(k)
      rnd_abs(heston.pdf(x, t), bsm.pdf(x, t), 1.0e-4)
      rnd_abs(heston.cdf(x, t), bsm.cdf(x, t), 1.0e-4)
    }
    for p in [1.0e-6, 0.01, 0.5, 0.99, 1.0 - 1.0e-6] {
      rnd_abs(heston.invcdf(p, t), bsm.invcdf(p, t), 1.0e-3)
    }
  }
}

///|
test "riskneutraldensitycalculator.cpp::testCEVCDF" {
  // The v1.44 loop starts at index one.
  let betas = [0.45, 1.25]
  for i in 1..<betas.length() {
    let calc = @models.CEVRNDCalculator::new(2.1, 0.1, betas[i])
    for x = 1.3; x < 3.1; x = x + 0.1 {
      rnd_abs(calc.invcdf(calc.cdf(x, 0.75), 0.75), x, 1.0e-6)
    }
  }
}

///|
test "riskneutraldensitycalculator.cpp::testMassAtZeroCEVProcessRND" {
  let f0 = 100.0
  let t = 2.75
  for (alpha, beta) in [(0.1, 1.6), (0.01, 2.0), (10.0, 0.35), (50.0, 0.1)] {
    let calc = @models.CEVRNDCalculator::new(f0, alpha, beta)
    let ax = 15.0 * t.sqrt() * alpha * @math.pow(f0, beta)
    let intg : &@integrals.Integrator = @integrals.GaussLobattoIntegral::new(
      1000, 1.0e-8,
    )
    let mass = intg.call(
        x => calc.pdf(x, t),
        (f0 - ax).max(@base.QL_EPSILON),
        f0 + ax,
      ) +
      calc.massAtZero(t)
    rnd_abs(mass, 1.0, 1.0e-4)
  }
}

///|
test "riskneutraldensitycalculator.cpp::testSquareRootProcessRND" {
  for
    (v0, kappa, theta, sigma) in [
      (0.17, 1.0, 0.09, 0.5),
      (1.0, 0.6, 0.1, 0.75),
      (0.005, 0.6, 0.1, 0.05),
    ] {
    let calc = @densities.SquareRootProcessRNDCalculator::new(
      v0, kappa, theta, sigma,
    )
    let t = 0.75
    let infinity = 60.0 / kappa
    let tol = 1.0e-10
    let intg : &@integrals.Integrator = @integrals.GaussLobattoIntegral::new(
      10000,
      0.01 * tol,
    )
    let mut v = 1.0e-5
    while v < 1.0 {
      let cdf = calc.cdf(v, t)
      let expected = intg.call(x => calc.pdf(x, t), 0.0, v)
      rnd_abs(cdf, expected, tol)
      if expected < 1.0 - 1.0e-6 && expected > 1.0e-6 {
        rnd_abs(calc.invcdf(cdf, t), v, tol)
      }
      rnd_abs(calc.pdf(v, infinity), calc.stationary_pdf(v), tol)
      rnd_abs(calc.cdf(v, infinity), calc.stationary_cdf(v), tol)
      v += if v < theta { 0.005 } else { 0.1 }
    }
    for q = 1.0e-5; q < 1.0; q = q + 0.001 {
      rnd_abs(calc.invcdf(q, infinity), calc.stationary_invcdf(q), tol)
    }
  }
}
