// Ported from QuantLib v1.44 test-suite/gaussianquadratures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2016 Klaus Spanderen

///|
fn check_quadrature(
  rule : @integrals.GaussianQuadrature,
  f : (Double) -> Double raise,
  expected : Double,
) -> Unit raise {
  @testkit.assert_golden(rule.call(f), expected, atol=1.0e-4, rtol=0.0)
}

///|
fn inverse_exp(x : Double) -> Double {
  @core_math.exp(-x)
}

///|
fn x_inverse_exp(x : Double) -> Double {
  x * @core_math.exp(-x)
}

///|
fn check_jacobi(rule : @integrals.GaussianQuadrature) -> Unit raise {
  let normal = @distributions.NormalDistribution::new()
  let cumulative = @distributions.CumulativeNormalDistribution::new()
  check_quadrature(rule, _ => 1.0, 2.0)
  check_quadrature(rule, x => x, 0.0)
  check_quadrature(rule, x => x * x, 2.0 / 3.0)
  check_quadrature(rule, x => @core_math.sin(x), 0.0)
  check_quadrature(
    rule,
    x => @core_math.cos(x),
    @core_math.sin(1.0) - @core_math.sin(-1.0),
  )
  check_quadrature(
    rule,
    x => normal.evaluate(x),
    cumulative.evaluate(1.0) - cumulative.evaluate(-1.0),
  )
}

///|
test "gaussianquadratures.cpp::testJacobi" {
  check_jacobi(
    @integrals.QuadratureRule::rule(
      @integrals.GaussLegendreIntegration::new(16),
    ),
  )
  check_jacobi(
    @integrals.QuadratureRule::rule(
      @integrals.GaussChebyshevIntegration::new(130),
    ),
  )
  check_jacobi(
    @integrals.QuadratureRule::rule(
      @integrals.GaussChebyshev2ndIntegration::new(130),
    ),
  )
  check_jacobi(
    @integrals.QuadratureRule::rule(
      @integrals.GaussGegenbauerIntegration::new(50, 0.55),
    ),
  )
}

///|
fn check_laguerre(rule : @integrals.GaussianQuadrature) -> Unit raise {
  let normal = @distributions.NormalDistribution::new()
  check_quadrature(rule, x => inverse_exp(x), 1.0)
  check_quadrature(rule, x => x_inverse_exp(x), 1.0)
  check_quadrature(rule, x => normal.evaluate(x), 0.5)
}

///|
test "gaussianquadratures.cpp::testLaguerre" {
  check_laguerre(
    @integrals.QuadratureRule::rule(
      @integrals.GaussLaguerreIntegration::new(16),
    ),
  )
  check_laguerre(
    @integrals.QuadratureRule::rule(
      @integrals.GaussLaguerreIntegration::new(150, s=0.01),
    ),
  )
  let first = @integrals.QuadratureRule::rule(
    @integrals.GaussLaguerreIntegration::new(16, s=1.0),
  )
  check_quadrature(first, x => x_inverse_exp(x), 1.0)
  let second = @integrals.QuadratureRule::rule(
    @integrals.GaussLaguerreIntegration::new(32, s=0.9),
  )
  check_quadrature(second, x => x_inverse_exp(x), 1.0)
}

///|
test "gaussianquadratures.cpp::testLaguerreLargeOrder" {
  for n = 184; n <= 400; n = n + 8 {
    let rule = @integrals.QuadratureRule::rule(
      @integrals.GaussLaguerreIntegration::new(n),
    )
    let value = rule.call(x => inverse_exp(x))
    assert_true(
      value.is_finite(),
      msg="non-finite Laguerre result at order \{n}",
    )
    check_quadrature(rule, x => inverse_exp(x), 1.0)
  }
}

///|
test "gaussianquadratures.cpp::testHermite" {
  let normal = @distributions.NormalDistribution::new()
  let first = @integrals.QuadratureRule::rule(
    @integrals.GaussHermiteIntegration::new(16),
  )
  check_quadrature(first, x => normal.evaluate(x), 1.0)
  let second = @integrals.QuadratureRule::rule(
    @integrals.GaussHermiteIntegration::new(16, mu=0.5),
  )
  check_quadrature(second, x => x * normal.evaluate(x), 0.0)
  let third = @integrals.QuadratureRule::rule(
    @integrals.GaussHermiteIntegration::new(64, mu=0.9),
  )
  check_quadrature(third, x => x * x * normal.evaluate(x), 1.0)
}

///|
test "gaussianquadratures.cpp::testHyperbolic" {
  let rule = @integrals.QuadratureRule::rule(
    @integrals.GaussHyperbolicIntegration::new(16),
  )
  check_quadrature(rule, x => 1.0 / @core_math.cosh(x), @base.M_PI)
  check_quadrature(rule, x => x / @core_math.cosh(x), 0.0)
}

///|
fn check_tabulated(
  f : (Double) -> Double raise,
  expected : Double,
) -> Unit raise {
  let quad = @integrals.TabulatedGaussLegendre::new()
  for order in [6, 7, 12, 20] {
    quad.set_order(order)
    @testkit.assert_golden(quad.call(f), expected, atol=1.0e-13, rtol=0.0)
  }
}

///|
test "gaussianquadratures.cpp::testTabulated" {
  check_tabulated(x => x, 0.0)
  check_tabulated(x => x * x, 2.0 / 3.0)
  check_tabulated(x => x * x * x, 0.0)
  check_tabulated(x => x * x * x * x, 2.0 / 5.0)
}

///|
test "gaussianquadratures.cpp::testMomentBasedGaussianPolynomial" {
  let laguerre = @integrals.GaussLaguerrePolynomial::new()
  // The upstream multiprecision branch is disabled by default.
  let moment_based = @integrals.MomentBasedGaussianPolynomial::new(
    n => @distributions.Factorial::get(n.reinterpret_as_uint()),
    x => inverse_exp(x),
  )
  for i in 0..<10 {
    let alpha = @integrals.GaussianOrthogonalPolynomial::alpha(moment_based, i)
    let beta = @integrals.GaussianOrthogonalPolynomial::beta(moment_based, i)
    @testkit.assert_golden(
      alpha,
      @integrals.GaussianOrthogonalPolynomial::alpha(laguerre, i),
      atol=1.0e-12,
      rtol=0.0,
    )
    let expected_beta = @integrals.GaussianOrthogonalPolynomial::beta(
      laguerre, i,
    )
    if i > 0 {
      @testkit.assert_golden(beta, expected_beta, atol=1.0e-12, rtol=0.0)
    }
  }
}

///|
test "gaussianquadratures.cpp::testGaussLaguerreCosinePolynomial" {
  let cosine = @integrals.GaussianQuadrature::new(
    16,
    @integrals.GaussLaguerreCosinePolynomial::new(0.2),
  )
  check_quadrature(cosine, x => inverse_exp(x), 1.0)
  check_quadrature(cosine, x => x_inverse_exp(x), 1.0)
  let sine = @integrals.GaussianQuadrature::new(
    16,
    @integrals.GaussLaguerreSinePolynomial::new(0.2),
  )
  check_quadrature(sine, x => inverse_exp(x), 1.0)
  check_quadrature(sine, x => x_inverse_exp(x), 1.0)
}

///|
test "gaussianquadratures.cpp::testNonCentralChiSquared" {
  let first = @integrals.GaussianQuadrature::new(
    2,
    @math.GaussNonCentralChiSquaredPolynomial::new(4.0, 1.0),
  )
  // Independent PDF for nu=4, lambda=1, using the modified Bessel representation.
  check_quadrature(
    first,
    x => {
      let root = x.sqrt()
      let density = 0.5 *
        @core_math.exp(-(x + 1.0) / 2.0) *
        root *
        @distributions.modified_bessel_function_i(1.0, root)
      x * x * density
    },
    37.0,
  )
  let second = @integrals.GaussianQuadrature::new(
    14,
    @math.GaussNonCentralChiSquaredPolynomial::new(1.0, 1.0),
  )
  let normal = @distributions.NormalDistribution::new()
  // Independent PDF for nu=1, lambda=1, from squaring a shifted normal variable.
  check_quadrature(
    second,
    x => {
      let root = x.sqrt()
      let density = (normal.evaluate(root - 1.0) + normal.evaluate(root + 1.0)) /
        (2.0 * root)
      x * @core_math.sin(0.1 * x) * @core_math.exp(0.3 * x) * density
    },
    17.408092,
  )
}

///|
test "gaussianquadratures.cpp::testNonCentralChiSquaredSumOfNodes" {
  let expected = [
    47.53491786730293, 70.6103295419633383, 98.0593406849441607, 129.853401537905341,
    165.96963582663912, 206.389183233992043,
  ]
  let polynomial = @math.GaussNonCentralChiSquaredPolynomial::new(4.0, 1.0)
  for n in 4..<10 {
    let nodes = @integrals.GaussianQuadrature::new(n, polynomial).x()
    let mut sum = 0.0
    for x in nodes.iter() {
      sum += x
    }
    @testkit.assert_golden(sum, expected[n - 4], atol=1.0e-5, rtol=0.0)
  }
}

///|
fn hermite_quadrature(
  order : Int32,
) -> @integrals.GaussianQuadrature raise @base.QlError {
  @integrals.QuadratureRule::rule(
    @integrals.GaussHermiteIntegration::new(order),
  )
}

///|
fn gaussian_test_matrix(
  n : Int32,
  rng : @randomnumbers.MersenneTwisterUniformRng,
) -> @linear_algebra.Matrix raise @base.QlError {
  let matrix = @linear_algebra.Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      matrix[(i, j)] = if i == j { (i + 1).to_double() } else { rng.nextReal() }
    }
  }
  matrix
}

///|
fn gaussian_test_squared_norm(point : Array[Double]) -> Double {
  let mut norm = 0.0
  for x in point {
    norm += x * x
  }
  norm
}

///|
fn gaussian_test_quadratic_form(
  matrix : @linear_algebra.Matrix,
  point : Array[Double],
) -> Double raise @base.QlError {
  let x = @linear_algebra.QlArray::from_iter(point.iter())
  x.dot_product(matrix.mul_vector(x))
}

///|
test "gaussianquadratures.cpp::testMultiDimensionalGaussIntegration" {
  let tight_tolerance = 1.0e4 * @base.QL_EPSILON
  for n in 1..<5 {
    let orders = Array::makei(n, i => i + 1)
    let quad = @integrals.MultiDimGaussianIntegration::new(
      orders[:],
      hermite_quadrature,
    )
    let calculated = quad.call(point => {
      @core_math.exp(-gaussian_test_squared_norm(point))
    })
    let expected = @core_math.pow(@base.M_PI, n.to_double()).sqrt()
    @testkit.assert_golden(calculated, expected, atol=tight_tolerance, rtol=0.0)
  }

  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234)
  let orders = [20, 28, 16, 22]
  let tolerances = [1.0e-8, 1.0e-6, 1.0e-2, 5.0e-2]
  for n in 1..<5 {
    let a = gaussian_test_matrix(n, rng)
    let covariance = a.mul_checked(@linear_algebra.transpose(a))
    let inverse = @linear_algebra.inverse(covariance)
    let expected = @linear_algebra.determinant(
      inverse.mul_scalar(@base.M_TWOPI),
    ).sqrt()
    let quad = @integrals.MultiDimGaussianIntegration::new(
      orders[:n],
      hermite_quadrature,
    )
    let calculated = quad.call(point => {
      @core_math.exp(-0.5 * gaussian_test_quadratic_form(covariance, point))
    })
    @testkit.assert_golden(
      calculated,
      expected,
      atol=tolerances[n - 1],
      rtol=0.0,
    )
  }

  let a = gaussian_test_matrix(3, rng)
  let transpose = @linear_algebra.transpose(a)
  let covariance = a.mul_checked(transpose)
  let inverse = @linear_algebra.inverse(covariance)
  let normalizer = @linear_algebra.determinant(
    inverse.mul_scalar(@base.M_TWOPI),
  ).sqrt()
  let quad_high = @integrals.MultiDimGaussianIntegration::new(
    [22, 18, 26],
    hermite_quadrature,
  )
  let quad_two = @integrals.MultiDimGaussianIntegration::new(
    [2, 2, 2],
    hermite_quadrature,
  )
  for i in 0..<3 {
    for j in 0..<3 {
      let expected = normalizer * inverse[(i, j)]
      let calculated = quad_high.call(point => {
        point[i] *
        point[j] *
        @core_math.exp(-0.5 * gaussian_test_quadratic_form(covariance, point))
      })
      @testkit.assert_golden(calculated, expected, atol=1.0e-4, rtol=0.0)
      let transform = @linear_algebra.inverse(transpose).mul_scalar(
        @base.M_SQRT2,
      )
      let transformed = quad_two.call(point => {
        let f = transform.mul_vector(
          @linear_algebra.QlArray::from_iter(point.iter()),
        )
        f[i] * f[j] * @core_math.exp(-gaussian_test_squared_norm(point))
      })
      let calculated = transformed * @linear_algebra.determinant(transform)
      @testkit.assert_golden(
        calculated,
        expected,
        atol=tight_tolerance,
        rtol=0.0,
      )
    }
  }
}

///|
test "gaussianquadratures.cpp::testHighOrderWeightsStayFinite" {
  for n in [200, 300, 400, 500] {
    let laguerre = @integrals.GaussLaguerreIntegration::new(n)
    let l = @integrals.QuadratureRule::call(laguerre, x => @core_math.exp(-x))
    assert_true(l.is_finite(), msg="non-finite Laguerre result at order \{n}")
    @testkit.assert_golden(l, 1.0, atol=1.0e-12, rtol=0.0)
    let hermite = @integrals.GaussHermiteIntegration::new(n)
    let h = @integrals.QuadratureRule::call(hermite, x => @core_math.exp(-x * x))
    assert_true(h.is_finite(), msg="non-finite Hermite result at order \{n}")
    @testkit.assert_golden(h, @base.M_PI.sqrt(), atol=1.0e-12, rtol=0.0)
    let hyperbolic = @integrals.GaussHyperbolicIntegration::new(n)
    let y = @integrals.QuadratureRule::call(hyperbolic, x => {
      1.0 / @core_math.cosh(x)
    })
    assert_true(y.is_finite(), msg="non-finite hyperbolic result at order \{n}")
    @testkit.assert_golden(y, @base.M_PI, atol=1.0e-12, rtol=0.0)
  }
}
