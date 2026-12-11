// Ported from QuantLib v1.44 test-suite/interpolations.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Peter Caspers

///|
test "interpolations.cpp::testNoArbSabrInterpolation" {
  let strikes = Array::makei(31, i => 0.03 + 0.002 * i.to_double())
  let vols = [
    0.773729077752926, 0.763916242454194, 0.754773878663612, 0.746222305031368, 0.738193023523582,
    0.730629785825930, 0.723484825471685, 0.716716812668892, 0.710290301049393, 0.704174528906769,
    0.698342635400901, 0.692771033345972, 0.687438902593476, 0.682327777297265, 0.677421206991904,
    0.672704476238547, 0.668164371832768, 0.663788984329375, 0.659567547226380, 0.655490294349232,
    0.651548341349061, 0.647733583657137, 0.644038608699086, 0.640456620061898, 0.636981371712714,
    0.633607110719560, 0.630328527192861, 0.627140710386248, 0.624039110072250, 0.621019502453590,
    0.618077959983455,
  ]
  let expiry = 1.0
  let forward = 0.039
  let alpha = 0.2
  let beta = 0.6
  let nu = 0.02
  let rho = 0.01
  let section = NoArbSabrSmileSection::with_exercise_time(expiry, forward, [
    alpha, beta, nu, rho,
  ])
  for i in 0..<strikes.length() {
    @testkit.assert_golden(
      @vol_base.SmileSection::volatility(section, strikes[i]),
      vols[i],
      atol=1.0e-12,
      rtol=0.0,
    )
  }

  let beta_guess = 0.5
  let alpha_guess = 0.2 / @core_math.pow(forward, beta_guess - 1.0)
  let nu_guess = 0.4.sqrt()
  let rho_guess = 0.0
  let calibration_tolerance = 5.0e-6
  let optimizer = @optimization.LevenbergMarquardt::new(
    epsfcn=1.0e-8,
    xtol=1.0e-8,
    gtol=1.0e-8,
  )
  let criteria = @optimization.EndCriteria::new(
    100000, 100, 1.0e-8, 1.0e-8, 1.0e-8,
  )
  for vega_weighted in [true, false] {
    for alpha_fixed in [true, false] {
      for nu_fixed in [true, false] {
        for rho_fixed in [true, false] {
          let interpolation = NoArbSabrInterpolation::new(
            strikes,
            vols,
            expiry,
            @ref.Ref(forward),
            if alpha_fixed {
              alpha
            } else {
              alpha_guess
            },
            beta,
            if nu_fixed {
              nu
            } else {
              nu_guess
            },
            if rho_fixed {
              rho
            } else {
              rho_guess
            },
            alpha_fixed,
            true,
            nu_fixed,
            rho_fixed,
            vega_weighted~,
            end_criteria=criteria,
            optimization_method=optimizer,
            error_accept=1.0e-10,
          )
          interpolation.update()
          @testkit.assert_golden(
            interpolation.alpha(),
            alpha,
            atol=calibration_tolerance,
            rtol=0.0,
          )
          @testkit.assert_golden(
            interpolation.beta(),
            beta,
            atol=calibration_tolerance,
            rtol=0.0,
          )
          @testkit.assert_golden(
            interpolation.nu(),
            nu,
            atol=calibration_tolerance,
            rtol=0.0,
          )
          @testkit.assert_golden(
            interpolation.rho(),
            rho,
            atol=calibration_tolerance,
            rtol=0.0,
          )
        }
      }
    }
  }
}

///|
fn assert_quantlib_close(
  actual : Double,
  expected : Double,
  n : Double,
) -> Unit raise {
  if actual == expected {
    return
  }
  let difference = (actual - expected).abs()
  let tolerance = n * @base.QL_EPSILON
  let close = if actual == 0.0 || expected == 0.0 {
    difference < tolerance * tolerance
  } else {
    difference <= tolerance * actual.abs() &&
    difference <= tolerance * expected.abs()
  }
  assert_true(close, msg="QuantLib close comparison failed")
}

///|
test "interpolations.cpp::testTransformations" {
  let size = 25.0
  let n = 100000.0
  let fixed = [false, false, false, false]
  let params = @linear_algebra.QlArray::new(4)
  let forward = 0.03
  let halton = @randomnumbers.HaltonRsg::new(
    4,
    seed=42UL,
    random_start=false,
    random_shift=false,
  )
  let sabr = @parametric.SABRSpecs::new()
  let noarb = NoArbSabrSpecs::new()
  for _ in 0..<1000000 {
    let sample = @randomnumbers.UniformRsg::next_sequence(halton).value
    let x = @linear_algebra.QlArray::new(4)
    for j in 0..<4 {
      x[j] = 2.0 * size * sample[j] - size
    }

    let sabr_y = @parametric.XABRModel::direct(sabr, x, fixed, params, forward)
    @parametric.validate_sabr_parameters(
      sabr_y[0],
      sabr_y[1],
      sabr_y[2],
      sabr_y[3],
    )
    let sabr_inverse = @parametric.XABRModel::inverse(
      sabr, sabr_y, fixed, params, forward,
    )
    let sabr_roundtrip = @parametric.XABRModel::direct(
      sabr, sabr_inverse, fixed, params, forward,
    )
    for j in 0..<4 {
      assert_quantlib_close(sabr_roundtrip[j], sabr_y[j], n)
    }

    let noarb_y = @parametric.XABRModel::direct(
      noarb, x, fixed, params, forward,
    )
    let alpha = noarb_y[0]
    let beta = noarb_y[1]
    let nu = noarb_y[2]
    let rho = noarb_y[3]
    @base.ql_require(beta >= 0.01 && beta <= 0.99, "beta out of bounds")
    let sigma_i = alpha * @core_math.pow(forward, beta - 1.0)
    @base.ql_require(sigma_i >= 0.05 && sigma_i <= 1.0, "sigmaI out of bounds")
    @base.ql_require(nu >= 0.01 && nu <= 0.80, "nu out of bounds")
    @base.ql_require(rho >= -0.99 && rho <= 0.99, "rho out of bounds")
    let noarb_inverse = @parametric.XABRModel::inverse(
      noarb, noarb_y, fixed, params, forward,
    )
    let noarb_roundtrip = @parametric.XABRModel::direct(
      noarb, noarb_inverse, fixed, params, forward,
    )
    for j in 0..<4 {
      assert_quantlib_close(noarb_roundtrip[j], noarb_y[j], n)
    }
  }
}
