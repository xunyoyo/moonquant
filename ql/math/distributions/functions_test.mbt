// Ported from QuantLib v1.44 test-suite/functions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "functions.cpp::testFactorial" {
  let mut expected = 1.0
  assert_eq(@distributions.Factorial::get(0U), expected)
  for i = 1; i < 171; i = i + 1 {
    expected *= i.to_double()
    let calculated = @distributions.Factorial::get(i.to_uint())
    assert_true((calculated - expected).abs() / expected <= 1.0e-9)
  }
}

///|
test "functions.cpp::testGammaFunction" {
  let gamma = @distributions.GammaFunction::new()
  let first = gamma.log_value(1.0)
  assert_true(first.abs() <= 1.0e-15)
  let mut expected = 0.0
  for i = 2; i < 9000; i = i + 1 {
    expected += @core_math.ln(i.to_double())
    let calculated = gamma.log_value((i + 1).to_double())
    assert_true((calculated - expected).abs() / expected <= 1.0e-9)
  }
}

///|
test "functions.cpp::testGammaValues" {
  let tasks = [
    (0.0001, 9999.422883231624, 1.0e3),
    (1.2, 0.9181687423997607, 1.0e3),
    (7.3, 1271.4236336639089586, 1.0e3),
    (-1.1, 9.7148063829028946, 1.0e3),
    (-4.001, -41.6040228304425312, 1.0e3),
    (-4.999, -8.347576090315059, 1.0e3),
    (-19.000001, 8.220610833201313e-12, 1.0e8),
    (-19.5, 5.811045977502255e-18, 1.0e3),
    (-21.000001, 1.957288098276488e-14, 1.0e8),
    (-21.5, 1.318444918321553e-20, 1.0e6),
  ]
  let gamma = @distributions.GammaFunction::new()
  for (x, expected, tol) in tasks {
    let calculated = gamma.value(x)
    assert_true(
      (calculated - expected).abs() <= tol * @base.QL_EPSILON * expected.abs(),
    )
  }
}

///|
test "functions.cpp::testCumulativeGammaDistribution" {
  let exponential = @distributions.CumulativeGammaDistribution::new(1.0)
  assert_eq(exponential.evaluate(-1.0), 0.0)
  assert_eq(exponential.evaluate(0.0), 0.0)
  @testkit.assert_close_fraction(
    exponential.evaluate(0.5),
    1.0 - @core_math.exp(-0.5),
    1.0e-7,
  )
  @testkit.assert_close_fraction(
    exponential.evaluate(2.0),
    1.0 - @core_math.exp(-2.0),
    1.0e-7,
  )
  let shape_two = @distributions.CumulativeGammaDistribution::new(2.0)
  @testkit.assert_close_fraction(
    shape_two.evaluate(1.0),
    1.0 - 2.0 * @core_math.exp(-1.0),
    1.0e-7,
  )
  @testkit.assert_close_fraction(
    shape_two.evaluate(4.0),
    1.0 - 5.0 * @core_math.exp(-4.0),
    1.0e-7,
  )
  match
    (Ok(@distributions.CumulativeGammaDistribution::new(0.0)) catch {
      e => Err(e)
    }) {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "invalid parameter for gamma distribution")
    _ => assert_true(false)
  }
  match
    (Ok(@distributions.CumulativeGammaDistribution::new(-1.0)) catch {
      e => Err(e)
    }) {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "invalid parameter for gamma distribution")
    _ => assert_true(false)
  }
  match
    (Ok(@distributions.GammaFunction::new().log_value(0.0)) catch {
      e => Err(e)
    }) {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "positive argument required")
    _ => assert_true(false)
  }
}

///|
test "beta and incomplete gamma functions" {
  @testkit.assert_close_fraction(
    @distributions.beta_function(2.0, 3.0),
    1.0 / 12.0,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    @distributions.incomplete_beta_function(2.0, 3.0, 0.5),
    0.6875,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    @distributions.incomplete_gamma_function(1.0, 0.5),
    1.0 - @core_math.exp(-0.5),
    1.0e-13,
  )
  @testkit.assert_close_fraction(
    @distributions.incomplete_gamma_function(2.0, 4.0),
    1.0 - 5.0 * @core_math.exp(-4.0),
    1.0e-13,
  )
}

///|
test "functions.cpp::testModifiedBesselFunctions" {
  @testkit.assert_close_fraction(
    @distributions.modified_bessel_function_i(-5.0000000005, 0.1),
    -0.03837601065221382,
    1.0e-7,
  )
  for
    (nu, x, expected_i, expected_k) in [
      (-1.3, 2.0, 1.2079888436539505, 0.1608243636110430),
      (1.3, 2.0, 1.2908192151358788, 0.1608243636110430),
      (0.001, 2.0, 2.2794705965773794, 0.1138938963603362),
      (1.2, 0.5, 0.1768918783499572, 2.1086579232338192),
      (2.3, 0.1, 0.00037954958988425198, 572.096866928290183),
      (-2.3, 1.1, 1.07222017902746969, 1.88152553684107371),
      (-10.0001, 1.1, 13857.7715614282552, 69288858.9474423379),
    ] {
    let tol_i = 5.0e4 * @base.QL_EPSILON * expected_i.abs()
    let tol_k = 5.0e4 *
      @base.QL_EPSILON *
      expected_k.abs().max(expected_i.abs())
    assert_true(
      (@distributions.modified_bessel_function_i(nu, x) - expected_i).abs() <=
      tol_i,
    )
    assert_true(
      (@distributions.modified_bessel_function_k(nu, x) - expected_k).abs() <=
      tol_k,
    )
  }
  for
    (nu, re, im, expected_i_re, expected_i_im, expected_k_re, expected_k_im) in [
      (-1.3, 2.0, 0.0, 1.2079888436539505, 0.0, 0.1608243636110430, 0.0),
      (
        1.2, 1.5, 0.3, 0.7891550871263575, 0.2721408731632123, 0.275126507673411,
        -0.1316314405663727,
      ),
      (
        1.2, -1.5, 0.0, -0.6650597524355781, -0.4831941938091643, -0.251112360556051,
        -2.400130904230102,
      ),
      (
        -11.2, 1.5, 0.3, 12780719.20252659, 16401053.26770633, -34155172.65672453,
        -43830147.36759921,
      ),
      (
        1.2, -1.5, 2.0, -0.3869803778520574, 0.9756701796853728, -3.111629716783005,
        0.6307859871879062,
      ),
      (
        1.2, 0.0, 9.9999, -0.03507838078252647, 0.1079601550451466, -0.05979939995451453,
        0.3929814473878203,
      ),
      (
        1.2, 0.0, 10.1, -0.02782046891519293, 0.08562259917678558, -0.02035685034691133,
        0.3949834389686676,
      ),
      (
        1.2, 0.0, 12.1, 0.07092110620741207, -0.2182727210128104, 0.3368505862966958,
        -0.1299038064313366,
      ),
      (
        1.2, 0.0, 14.1, -0.03014378676768797, 0.09277303628303372, -0.237531022649052,
        -0.2351923034581644,
      ),
      (
        1.2, 0.0, 16.1, -0.03823210284792657, 0.1176663135266562, -0.1091239402448228,
        0.2930535651966139,
      ),
      (
        1.2, 0.0, 18.1, 0.05626742394733754, -0.173173324361983, 0.2941636588154642,
        -0.02023355577954348,
      ),
      (
        1.2, 0.0, 180.1, -0.001230682086826484, 0.003787649998122361, 0.02284509628723454,
        0.09055419580980778,
      ),
      (
        1.2, 0.0, 21.0, -0.04746415965014021, 0.1460796627610969, -0.2693825171336859,
        -0.04830804448126782,
      ),
      (1.2, 10.0, 0.0, 2609.784936867044, 0.0, 1.904394919838336e-5, 0.0),
      (1.2, 14.0, 0.0, 122690.4873454286, 0.0, 2.902060692576643e-7, 0.0),
      (
        1.2, 20.0, 10.0, -37452017.91168936, -13917587.22151363, -3.821534367487143e-10,
        4.083211255351664e-10,
      ),
      (
        1.2, 9.0, 9.0, -621.7335051293694, 618.1455736670332, -4.480795479964915e-5,
        -3.489034389148745e-8,
      ),
    ] {
    let z = @ql_math.Complex::new(re, imag=im)
    let expected_i = @ql_math.Complex::new(expected_i_re, imag=expected_i_im)
    let expected_k = @ql_math.Complex::new(expected_k_re, imag=expected_k_im)
    let calculated_i = @distributions.modified_bessel_function_i_complex(nu, z)
    let calculated_k = @distributions.modified_bessel_function_k_complex(nu, z)
    assert_true(
      (expected_i - calculated_i).abs() <=
      5.0e4 * @base.QL_EPSILON * expected_i.abs(),
    )
    if expected_k.abs() > 1.0e-4 {
      assert_true(
        (expected_k - calculated_k).abs() <=
        1.0e6 * @base.QL_EPSILON * expected_k.abs(),
      )
    }
  }
}

///|
test "functions.cpp::testModifiedBesselFunctionsRegressionCases" {
  for
    (nu, x, expected_i, expected_k) in [
      (0.0, 2.0, 2.279585302336067, 0.1138938727495334),
      (1.0, 2.0, 1.590636854637329, 0.1398658818165224),
      (2.0, 2.0, 0.6889484476987382, 0.2537597545660559),
      (5.0, 2.0, 0.009825679323131702, 9.431049100596468),
      (0.5, 13.0, 48951.57328321644, 7.857058697340969e-07),
      (0.5, 14.0, 128223.8446632749, 2.785307663176792e-07),
      (2.3, 20.0, 38035457.61215977, 6.531642087006757e-10),
      (1.2, 30.0, 762821352844.8658, 2.183426121339329e-14),
    ] {
    assert_true(
      (@distributions.modified_bessel_function_i(nu, x) - expected_i).abs() <=
      5.0e4 * @base.QL_EPSILON * expected_i.abs(),
    )
    assert_true(
      (@distributions.modified_bessel_function_k(nu, x) - expected_k).abs() <=
      5.0e4 * @base.QL_EPSILON * expected_k.abs(),
    )
  }
}

///|
test "functions.cpp::testWeightedModifiedBesselFunctions" {
  for nu_step = 0; nu_step <= 20; nu_step = nu_step + 1 {
    let nu = -5.0 + nu_step.to_double() * 0.5
    for x_step = 0; x_step <= 29; x_step = x_step + 1 {
      let x = 0.1 + x_step.to_double() * 0.5
      let expected_i = @distributions.modified_bessel_function_i(nu, x) *
        @core_math.exp(-x)
      let expected_k = @distributions.modified_bessel_function_k(nu, x) *
        @core_math.exp(-x)
      let tol_i = 1.0e3 *
        @base.QL_EPSILON *
        expected_i.abs() *
        @core_math.exp(x)
      let tol_k = 1.0e3 *
        @base.QL_EPSILON *
        expected_k.abs() *
        @core_math.exp(x)
      assert_true(
        (@distributions.modified_bessel_function_i_exponentially_weighted(nu, x) -
        expected_i).abs() <=
        tol_i.max(@base.QL_EPSILON),
      )
      assert_true(
        (@distributions.modified_bessel_function_k_exponentially_weighted(nu, x) -
        expected_k).abs() <=
        tol_k.max(@base.QL_EPSILON),
      )
    }
  }
  for nu_step = 0; nu_step <= 20; nu_step = nu_step + 1 {
    let nu = -5.0 + nu_step.to_double() * 0.5
    for x_step = 0; x_step <= 20; x_step = x_step + 1 {
      let x = -5.0 + x_step.to_double() * 0.5
      for y_step = 0; y_step <= 20; y_step = y_step + 1 {
        let y = -5.0 + y_step.to_double() * 0.5
        let z = @ql_math.Complex::new(x, imag=y)
        let calculated_i = @distributions.modified_bessel_function_i_exponentially_weighted_complex(
          nu, z,
        )
        let expected_i = @distributions.modified_bessel_function_i_complex(
            nu, z,
          ) *
          @ql_math.Complex::new(-z.real(), imag=-z.imag()).exp()
        let calculated_k = @distributions.modified_bessel_function_k_exponentially_weighted_complex(
          nu, z,
        )
        let expected_k = @distributions.modified_bessel_function_k_complex(
            nu, z,
          ) *
          @ql_math.Complex::new(-z.real(), imag=-z.imag()).exp()
        let tol_i = (1.0e3 * @base.QL_EPSILON * calculated_i.abs()).max(
          @base.QL_EPSILON,
        )
        let tol_k = (1.0e3 * @base.QL_EPSILON * calculated_k.abs()).max(
          @base.QL_EPSILON,
        )
        assert_false((calculated_i - expected_i).abs() > tol_i)
        assert_false((expected_k - calculated_k).abs() > tol_k)
      }
    }
  }
}

///|
test "functions.cpp::testExpm1" {
  let z = @ql_math.Complex::new(1.2, imag=0.5)
  let calculated = @ql_math.expm1(z) - (z.exp() - @ql_math.Complex::new(1.0))
  assert_true(calculated.abs() <= 10.0 * @base.QL_EPSILON)
  let small = @ql_math.expm1(@ql_math.Complex::new(5.0e-6, imag=5.0e-5))
  @testkit.assert_close_fraction(
    small.real(),
    4.998762493771078e-06,
    2.2e-14.max(100.0 * @base.QL_EPSILON),
  )
  @testkit.assert_close_fraction(
    small.imag(),
    5.000024997979157e-05,
    2.2e-14.max(100.0 * @base.QL_EPSILON),
  )
}

///|
test "functions.cpp::testLog1p" {
  let z = @ql_math.Complex::new(1.2, imag=0.57)
  let calculated = @ql_math.log1p(z) -
    @ql_math.Complex::new(1.0 + z.real(), imag=z.imag()).log()
  assert_true(calculated.abs() <= 10.0 * @base.QL_EPSILON)
  let small = @ql_math.log1p(@ql_math.Complex::new(5.0e-6, imag=5.0e-5))
  @testkit.assert_close_fraction(
    small.real(),
    5.0012374875401984e-06,
    2.2e-14.max(100.0 * @base.QL_EPSILON),
  )
  @testkit.assert_close_fraction(
    small.imag(),
    4.999974995958395e-05,
    2.2e-14.max(100.0 * @base.QL_EPSILON),
  )
}
