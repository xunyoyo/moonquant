// Ported from QuantLib v1.44 test-suite/distributions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
test "distributions.cpp::testInvCDFviaStochasticCollocation" {
  let inverse_cdf = @distributions.InverseNonCentralCumulativeChiSquareDistribution::new(
    3.0,
    1.0,
    max_evaluations=100,
    accuracy=1.0e-12,
  )
  let normal = @distributions.CumulativeNormalDistribution::new()
  let inverse_cdf_callback = (probability : Double) => {
    inverse_cdf.evaluate(probability)
  }
  let low_precision = @randomnumbers.StochasticCollocationInvCDF::new(
    inverse_cdf_callback, 10,
  )
  for x = -3.0; x < 3.0; x = x + 0.1 {
    let probability = normal.evaluate(x)
    let calculated_via_probability = low_precision.call(probability)
    let calculated_via_normal = low_precision.value(x)
    let expected = inverse_cdf.evaluate(probability)
    assert_true(
      (calculated_via_probability - calculated_via_normal).abs() <= 1.0e-6,
    )
    assert_true((calculated_via_normal - expected).abs() <= 1.0e-2)
  }
  let high_precision = @randomnumbers.StochasticCollocationInvCDF::new(
    inverse_cdf_callback,
    30,
    p_max=0.9999999,
  )
  for x = -4.0; x < 4.0; x = x + 0.1 {
    let expected = inverse_cdf.evaluate(normal.evaluate(x))
    let calculated = high_precision.call(normal.evaluate(x))
    assert_true((calculated - expected).abs() <= 1.0e-6)
  }
}

///|
test "distributions.cpp::testBinomialDistribution" {
  @testkit.assert_close_percent(
    @distributions.binomial_coefficient_ln(5UL, 2UL),
    @core_math.ln(10.0),
    1.0e-12,
  )
  assert_eq(@distributions.binomial_coefficient(5UL, 2UL), 10.0)
  assert_eq(@distributions.binomial_coefficient(5UL, 0UL), 1.0)
  assert_true(
    (Ok(@distributions.binomial_coefficient_ln(2UL, 3UL)) catch { e => Err(e) })
    is Err(@base.QlError::Requirement("n<k not allowed")),
  )
  let pmf = @distributions.BinomialDistribution::new(0.25, 4UL)
  @testkit.assert_close_percent(
    pmf.evaluate(0UL),
    0.75 * 0.75 * 0.75 * 0.75,
    1.0e-12,
  )
  @testkit.assert_close_percent(
    pmf.evaluate(2UL),
    6.0 * 0.25 * 0.25 * 0.75 * 0.75,
    1.0e-12,
  )
  assert_eq(pmf.evaluate(5UL), 0.0)
  assert_eq(
    @distributions.BinomialDistribution::new(0.0, 4UL).evaluate(0UL),
    1.0,
  )
  assert_eq(
    @distributions.BinomialDistribution::new(0.0, 4UL).evaluate(1UL),
    0.0,
  )
  assert_eq(
    @distributions.BinomialDistribution::new(1.0, 4UL).evaluate(3UL),
    0.0,
  )
  assert_eq(
    @distributions.BinomialDistribution::new(1.0, 4UL).evaluate(4UL),
    1.0,
  )
  assert_true(
    (Ok(@distributions.BinomialDistribution::new(-0.1, 4UL)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("negative p not allowed")),
  )
  assert_true(
    (Ok(@distributions.BinomialDistribution::new(1.1, 4UL)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("p>1.0 not allowed")),
  )
  let cdf = @distributions.CumulativeBinomialDistribution::new(0.25, 4UL)
  @testkit.assert_close_percent(
    cdf.evaluate(2UL),
    pmf.evaluate(0UL) + pmf.evaluate(1UL) + pmf.evaluate(2UL),
    1.0e-12,
  )
  assert_eq(cdf.evaluate(4UL), 1.0)
  assert_eq(
    @distributions.CumulativeBinomialDistribution::new(0.0, 4UL).evaluate(0UL),
    1.0,
  )
  assert_eq(
    @distributions.CumulativeBinomialDistribution::new(1.0, 4UL).evaluate(3UL),
    0.0,
  )
  assert_true(
    (Ok(@distributions.CumulativeBinomialDistribution::new(-0.1, 4UL)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("negative p not allowed")),
  )
  assert_true(
    (Ok(@distributions.CumulativeBinomialDistribution::new(1.1, 4UL)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("p>1.0 not allowed")),
  )
  let upper = @distributions.peizer_pratt_method2_inversion(1.0, 5UL)
  let lower = @distributions.peizer_pratt_method2_inversion(-1.0, 5UL)
  @testkit.assert_close_percent(upper + lower, 1.0, 1.0e-12)
  assert_eq(@distributions.peizer_pratt_method2_inversion(0.0, 5UL), 0.5)
  assert_true(
    (Ok(@distributions.peizer_pratt_method2_inversion(0.0, 4UL)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("n must be an odd number")),
  )
}

///|
test "distributions.cpp::testPoisson" {
  for mean = 0.0; mean <= 10.0; mean = mean + 0.5 {
    let pdf = @distributions.PoissonDistribution::new(mean)
    let mut expected = @core_math.exp(-mean)
    @testkit.assert_golden(pdf.evaluate(0UL), expected, atol=1.0e-16, rtol=0.0)
    let mut log_helper = -mean
    for i in 1..<25 {
      if mean == 0.0 {
        expected = 0.0
      } else {
        log_helper = log_helper +
          @core_math.ln(mean) -
          @core_math.ln(i.to_double())
        expected = @core_math.exp(log_helper)
      }
      @testkit.assert_golden(
        pdf.evaluate(i.to_uint64()),
        expected,
        atol=1.0e-13,
        rtol=0.0,
      )
    }
  }
}

///|
test "distributions.cpp::testCumulativePoisson" {
  for mean = 0.0; mean <= 10.0; mean = mean + 0.5 {
    let cdf = @distributions.CumulativePoissonDistribution::new(mean)
    let mut expected = @core_math.exp(-mean)
    @testkit.assert_golden(cdf.evaluate(0UL), expected, atol=1.0e-13, rtol=0.0)
    let mut log_helper = -mean
    for i in 1..<25 {
      if mean == 0.0 {
        expected = 1.0
      } else {
        log_helper = log_helper +
          @core_math.ln(mean) -
          @core_math.ln(i.to_double())
        expected += @core_math.exp(log_helper)
      }
      @testkit.assert_golden(
        cdf.evaluate(i.to_uint64()),
        expected,
        atol=1.0e-12,
        rtol=0.0,
      )
    }
  }
}

///|
test "distributions.cpp::testInverseCumulativePoisson" {
  let inverse = @distributions.InverseCumulativePoisson::new(lambda=1.0)
  let probabilities = [
    0.2, 0.5, 0.9, 0.98, 0.99, 0.999, 0.9999, 0.99995, 0.99999, 0.999999, 0.9999999,
    0.99999999,
  ]
  for i, probability in probabilities {
    assert_true(@math.close(inverse.evaluate(probability), i.to_double()))
  }
  assert_eq(inverse.evaluate(0.0), 0.0)
  assert_eq(inverse.evaluate(1.0), @base.QL_MAX_REAL)
  let inverse_four = @distributions.InverseCumulativePoisson::new(lambda=4.0)
  let mut previous = -1.0
  for probability in [0.1, 0.5, 0.9, 0.99] {
    let value = inverse_four.evaluate(probability)
    assert_true(value > previous)
    previous = value
  }
}

///|
test "distributions.cpp::testPoissonInvalidParameters" {
  let nan = 0x7ff8000000000000UL.reinterpret_as_double()
  for mean in [-1.0, nan] {
    assert_true(
      (Ok(@distributions.PoissonDistribution::new(mean)) catch { e => Err(e) })
      is Err(@base.QlError::Requirement("mu must be non negative")),
    )
  }
  for lambda in [0.0, -1.0] {
    assert_true(
      (Ok(@distributions.InverseCumulativePoisson::new(lambda~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement("lambda must be positive")),
    )
  }
  let inverse = @distributions.InverseCumulativePoisson::new()
  for probability in [-0.1, 1.1, nan] {
    assert_true(
      (Ok(inverse.evaluate(probability)) catch { e => Err(e) })
      is Err(
        @base.QlError::Requirement(
          "Inverse cumulative Poisson distribution is only defined on the interval [0,1]",
        ),
      ),
    )
  }
}

///|

///|
test "distributions.cpp::testInverseCumulativeNormal" {
  let inverse = @distributions.InverseCumulativeNormal::new()
  for probability in [0.0, 1.0, @base.QL_EPSILON, 1.0 - @base.QL_EPSILON] {
    assert_true(inverse.evaluate(probability).is_finite())
  }
  assert_true(inverse.evaluate(0.0) < 0.0)
  assert_true(inverse.evaluate(1.0) > 0.0)
  @testkit.assert_close_percent(inverse.evaluate(0.02425), -1.972961049, 1.0e-6)
  @testkit.assert_close_percent(inverse.evaluate(0.97575), 1.972961049, 1.0e-6)
  @testkit.assert_close_percent(
    inverse.evaluate(0.1),
    -inverse.evaluate(0.9),
    1.0e-12,
  )
  assert_eq(inverse.evaluate(-0.5 * @base.QL_EPSILON), @base.QL_MIN_REAL)
  for
    probability in [
      -2.0 * @base.QL_EPSILON,
      1.0 + 100.0 * @base.QL_EPSILON,
      -1.0e-8,
      1.0 + 1.0e-4,
    ] {
    assert_true(
      (Ok(inverse.evaluate(probability)) catch { e => Err(e) })
      is Err(@base.QlError::Failure(_)),
    )
  }
  let probabilities = [1.0e-6, 0.01, 0.1, 0.5, 0.9, 0.99, 1.0 - 1.0e-6]
  let nan = 0x7ff8000000000000UL.reinterpret_as_double()
  let mut previous = -@base.QL_MAX_REAL
  for probability in probabilities {
    let value = inverse.evaluate(probability)
    assert_true(value > previous)
    previous = value
  }
  let shifted = @distributions.InverseCumulativeNormal::new(
    average=3.0,
    sigma=2.0,
  )
  for probability in probabilities {
    @testkit.assert_close_percent(
      shifted.evaluate(probability),
      3.0 + 2.0 * inverse.evaluate(probability),
      1.0e-12,
    )
  }
  for sigma in [-1.0, nan] {
    assert_true(
      (Ok(@distributions.InverseCumulativeNormal::new(average=0.0, sigma~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
  }
}

///|
test "distributions.cpp::testMoroInverseCumulativeNormal" {
  let acklam = @distributions.InverseCumulativeNormal::new()
  let moro = @distributions.MoroInverseCumulativeNormal::new()
  let nan = 0x7ff8000000000000UL.reinterpret_as_double()
  for probability in [@base.QL_EPSILON, 1.0 - @base.QL_EPSILON] {
    assert_true(moro.evaluate(probability).is_finite())
  }
  for probability in [0.0, 1.0, -1.0e-8, 1.0 + 1.0e-8] {
    assert_true(
      (Ok(moro.evaluate(probability)) catch { e => Err(e) })
      is Err(@base.QlError::Requirement(_)),
    )
  }
  for probability in [0.08, 0.080001, 0.919999, 0.92] {
    let value = moro.evaluate(probability)
    assert_true(value.is_finite())
    @testkit.assert_close_percent(value, acklam.evaluate(probability), 1.0e-3)
  }
  @testkit.assert_golden(
    (moro.evaluate(0.080001) -
    moro.evaluate(0.08) -
    (acklam.evaluate(0.080001) - acklam.evaluate(0.08))).abs(),
    0.0,
    atol=1.0e-4,
    rtol=0.0,
  )
  @testkit.assert_golden(
    (moro.evaluate(0.92) -
    moro.evaluate(0.919999) -
    (acklam.evaluate(0.92) - acklam.evaluate(0.919999))).abs(),
    0.0,
    atol=1.0e-4,
    rtol=0.0,
  )
  for sigma in [-1.0, nan] {
    assert_true(
      (Ok(@distributions.MoroInverseCumulativeNormal::new(average=0.0, sigma~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
  }
}

///|
test "distributions.cpp::testMaddockNormalDistributions" {
  let inverse = @distributions.MaddockInverseCumulativeNormal::new()
  let cumulative = @distributions.MaddockCumulativeNormal::new()
  let probabilities = [
    1.0e-10,
    1.0e-6,
    0.01,
    0.1,
    0.5,
    0.9,
    0.99,
    1.0 - 1.0e-6,
    1.0 - 1.0e-10,
  ]
  let reference_quantiles = [
    -6.361340902404056, -4.753424308822899, -2.3263478740408408, -1.2815515655446004,
    0.0, 1.2815515655446004, 2.3263478740408408, 4.753424308817087, 6.361340889697422,
  ]
  for i, probability in probabilities {
    let quantile = inverse.evaluate(probability)
    @testkit.assert_close_percent(quantile, reference_quantiles[i], 1.0e-10)
    @testkit.assert_close_percent(
      cumulative.evaluate(quantile),
      probability,
      1.0e-10,
    )
  }
  let shifted_inverse = @distributions.MaddockInverseCumulativeNormal::new(
    average=3.0,
    sigma=2.0,
  )
  let shifted_cumulative = @distributions.MaddockCumulativeNormal::new(
    average=3.0,
    sigma=2.0,
  )
  for i, probability in probabilities {
    @testkit.assert_close_percent(
      shifted_inverse.evaluate(probability),
      3.0 + 2.0 * reference_quantiles[i],
      1.0e-10,
    )
    @testkit.assert_close_percent(
      shifted_cumulative.evaluate(3.0 + 2.0 * inverse.evaluate(probability)),
      probability,
      1.0e-10,
    )
  }
  for probability in [0.0, 1.0] {
    assert_true(
      (Ok(inverse.evaluate(probability)) catch { e => Err(e) })
      is Err(@base.QlError::Failure(_)),
    )
  }
  @testkit.assert_close_percent(cumulative.evaluate(0.0), 0.5, 1.0e-12)
  assert_true(cumulative.evaluate(-1.0) < 0.5)
  assert_true(cumulative.evaluate(1.0) > 0.5)
  let nan = 0x7ff8000000000000UL.reinterpret_as_double()
  for (average, sigma) in [(0.0, -1.0), (0.0, nan)] {
    assert_true(
      (Ok(@distributions.MaddockInverseCumulativeNormal::new(average~, sigma~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
    assert_true(
      (Ok(@distributions.MaddockCumulativeNormal::new(average~, sigma~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
  }
}

///|
test "distributions.cpp::testCumulativeNormal" {
  let cumulative = @distributions.CumulativeNormalDistribution::new()
  for x in [-20.0, -10.0, -6.0, -1.0, 0.0, 1.0, 6.0, 10.0, 20.0] {
    let value = cumulative.evaluate(x)
    assert_true(value >= 0.0 && value <= 1.0)
  }
  let inverse = @distributions.InverseCumulativeNormal::new()
  let cutoff = inverse.evaluate(1.0e-8)
  let boost_reference = @distributions.MaddockCumulativeNormal::new()
  for x in [cutoff - 1.0e-6, cutoff, cutoff + 1.0e-6] {
    @testkit.assert_golden(
      cumulative.evaluate(x),
      boost_reference.evaluate(x),
      atol=1.0e-14,
      rtol=0.0,
    )
  }
  for
    (x, expected) in [
      (-6.0, 9.865876450377012e-10),
      (-10.0, 7.619853024160526e-24),
      (-20.0, 2.7536241186063314e-89),
    ] {
    @testkit.assert_close_percent(cumulative.evaluate(x), expected, 1.0e-5)
  }
  let upper_points = [-20.0, -10.0, -6.0, -1.0, 0.0, 1.0, 6.0, 10.0, 20.0]
  let mut previous = 0.0
  for x in upper_points {
    let value = cumulative.evaluate(x)
    assert_true(value >= previous)
    previous = value
  }
  for x in [6.0, 10.0, 20.0] {
    @testkit.assert_golden(
      cumulative.evaluate(x),
      boost_reference.evaluate(x),
      atol=1.0e-14,
      rtol=0.0,
    )
  }
  let shifted_density = @distributions.NormalDistribution::new(
    average=3.0,
    sigma=2.0,
  )
  let shifted_cdf = @distributions.CumulativeNormalDistribution::new(
    average=3.0,
    sigma=2.0,
  )
  let standard_density = @distributions.NormalDistribution::new()
  for x in [1.0, 3.0, 5.0] {
    let standard = (x - 3.0) / 2.0
    @testkit.assert_close_percent(
      shifted_density.evaluate(x),
      standard_density.evaluate(standard) / 2.0,
      1.0e-12,
    )
    @testkit.assert_close_percent(
      shifted_cdf.evaluate(x),
      cumulative.evaluate(standard),
      1.0e-12,
    )
  }
  for sigma in [0.0, -1.0] {
    assert_true(
      (Ok(@distributions.NormalDistribution::new(average=0.0, sigma~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
    assert_true(
      (Ok(@distributions.CumulativeNormalDistribution::new(average=0.0, sigma~)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
  }
  let normal = @distributions.NormalDistribution::new()
  for extreme in [@base.QL_MAX_REAL, -@base.QL_MAX_REAL] {
    assert_eq(normal.derivative(extreme), 0.0)
  }
}

///|
test "distributions.cpp::testCumulativeNormalTail" {
  let error_function = @math.ErrorFunction::new()
  for x in [6.0, 6.5, 7.0, 10.0, 28.0, 100.0] {
    assert_eq(error_function.evaluate(x), 1.0)
    assert_eq(error_function.evaluate(-x), -1.0)
  }
  let mut previous = error_function.evaluate(5.5)
  for i in 1..<=1000 {
    let value = error_function.evaluate(5.5 + i.to_double() * 0.001)
    assert_true(value >= previous && value <= 1.0)
    previous = value
  }
  let cumulative = @distributions.CumulativeNormalDistribution::new()
  for z in [8.5, 9.0, 10.0, 20.0, 40.0] {
    assert_eq(cumulative.evaluate(z), 1.0)
  }
  previous = cumulative.evaluate(7.0)
  for i in 1..<=3000 {
    let value = cumulative.evaluate(7.0 + i.to_double() * 0.001)
    assert_true(value >= previous && value <= 1.0)
    previous = value
  }
}

///|
test "distributions.cpp::testCumulativeChiSquareDistribution" {
  let chi_square = @distributions.CumulativeChiSquareDistribution::new(2.0)
  assert_eq(chi_square.evaluate(-1.0), 0.0)
  assert_eq(chi_square.evaluate(0.0), 0.0)
  @testkit.assert_close_percent(
    chi_square.evaluate(2.0),
    1.0 - @core_math.exp(-1.0),
    1.0e-5,
  )
  let noncentral = @distributions.NonCentralCumulativeChiSquareDistribution::new(
    4.0, 1.0,
  )
  assert_eq(noncentral.evaluate(0.0), 0.0)
  assert_eq(noncentral.evaluate(-1.0), 0.0)
}

///|
test "distributions.cpp::testSankaranApproximation" {
  let degrees = [2.0, 2.0, 2.0, 4.0, 4.0]
  let noncentralities = [1.0, 2.0, 3.0]
  for df in degrees {
    for ncp in noncentralities {
      let distribution = @distributions.NonCentralCumulativeChiSquareDistribution::new(
        df, ncp,
      )
      let approximation = @distributions.NonCentralCumulativeChiSquareSankaranApprox::new(
        df, ncp,
      )
      for x = 0.25; x < 10.0; x = x + 0.1 {
        @testkit.assert_golden(
          approximation.evaluate(x),
          distribution.evaluate(x),
          atol=0.01,
          rtol=0.0,
        )
      }
    }
  }
}

///|
test "distributions.cpp::testStudentDistribution" {
  let cauchy = @distributions.StudentDistribution::new(1)
  @testkit.assert_close_percent(cauchy.evaluate(0.0), 1.0 / @base.M_PI, 1.0e-10)
  @testkit.assert_close_percent(cauchy.evaluate(1.0), 0.5 / @base.M_PI, 1.0e-10)
  let student = @distributions.StudentDistribution::new(5)
  @testkit.assert_close_percent(
    student.evaluate(-1.0),
    student.evaluate(1.0),
    1.0e-12,
  )
  let cumulative = @distributions.CumulativeStudentDistribution::new(5)
  @testkit.assert_close_percent(cumulative.evaluate(0.0), 0.5, 1.0e-12)
  @testkit.assert_close_percent(
    cumulative.evaluate(-1.0),
    1.0 - cumulative.evaluate(1.0),
    1.0e-12,
  )
  assert_true(
    (Ok(@distributions.StudentDistribution::new(0)) catch { e => Err(e) })
    is Err(@base.QlError::Requirement("invalid parameter for t-distribution")),
  )
  assert_true(
    (Ok(@distributions.CumulativeStudentDistribution::new(0)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("invalid parameter for t-distribution")),
  )
}

///|
test "distributions.cpp::testBivariateCumulativeStudentInvalidParameters" {
  assert_true(
    (Ok(@distributions.BivariateCumulativeStudentDistribution::new(0U, 0.0)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement("degrees of freedom must be positive")),
  )
  for
    rho in [
      -1.1,
      1.1,
      0x7ff8000000000000UL.reinterpret_as_double(),
      @base.QL_MAX_REAL,
      -@base.QL_MAX_REAL,
    ] {
    assert_true(
      (Ok(@distributions.BivariateCumulativeStudentDistribution::new(1U, rho)) catch {
        e => Err(e)
      })
      is Err(@base.QlError::Requirement(_)),
    )
  }
}

///|
test "distributions.cpp::testBivariateCumulativeStudentBoundaryContinuity" {
  let n = 5
  let univariate = @distributions.CumulativeStudentDistribution::new(n)
  let positive = @distributions.BivariateCumulativeStudentDistribution::new(
    n.reinterpret_as_uint(),
    1.0,
  )
  let negative = @distributions.BivariateCumulativeStudentDistribution::new(
    n.reinterpret_as_uint(),
    -1.0,
  )
  let symmetric = @distributions.BivariateCumulativeStudentDistribution::new(
    n.reinterpret_as_uint(),
    0.5,
  )
  let points = [-2.0, -0.25, 0.0, 1.5]
  for x in points {
    for y in points {
      @testkit.assert_golden(
        positive.evaluate(x, y),
        univariate.evaluate(if x < y { x } else { y }),
        atol=1.0e-10,
        rtol=0.0,
      )
      let expected = if x < -y {
        0.0
      } else {
        univariate.evaluate(x) - univariate.evaluate(-y)
      }
      @testkit.assert_golden(
        negative.evaluate(x, y),
        expected,
        atol=1.0e-10,
        rtol=0.0,
      )
    }
  }
  @testkit.assert_golden(
    symmetric.evaluate(0.75, -1.25),
    symmetric.evaluate(-1.25, 0.75),
    atol=1.0e-10,
    rtol=0.0,
  )
  let epsilon = 1.0e-7
  @testkit.assert_golden(
    positive.evaluate(1.0, 1.0 + epsilon),
    positive.evaluate(1.0, 1.0 - epsilon),
    atol=1.0e-6,
    rtol=0.0,
  )
  @testkit.assert_golden(
    negative.evaluate(1.0, -1.0 + epsilon),
    negative.evaluate(1.0, -1.0 + 2.0 * epsilon),
    atol=1.0e-6,
    rtol=0.0,
  )
  @testkit.assert_golden(
    negative.evaluate(1.0, -1.0 - epsilon),
    negative.evaluate(1.0, -1.0 - 2.0 * epsilon),
    atol=1.0e-6,
    rtol=0.0,
  )
}

///|
test "distributions.cpp::testInverseCumulativeStudent" {
  let probabilities = [
    1.0e-12,
    1.0e-9,
    1.0e-6,
    1.0e-4,
    0.001,
    0.01,
    0.10,
    0.25,
    0.50,
    0.75,
    0.90,
    0.99,
    0.999,
    1.0 - 1.0e-4,
    1.0 - 1.0e-6,
    1.0 - 1.0e-9,
    1.0 - 1.0e-12,
  ]
  let cauchy = @distributions.InverseCumulativeStudent::new(1)
  for probability in probabilities {
    let expected = if probability < 0.5 {
      -1.0 / @core_math.tan(@base.M_PI * probability)
    } else if probability > 0.5 {
      1.0 / @core_math.tan(@base.M_PI * (1.0 - probability))
    } else {
      0.0
    }
    let tolerance = 1.0e-10 *
      (if expected.abs() > 1.0 { expected.abs() } else { 1.0 })
    @testkit.assert_golden(
      cauchy.evaluate(probability),
      expected,
      atol=tolerance,
      rtol=0.0,
    )
  }
  let student_two = @distributions.InverseCumulativeStudent::new(2)
  for probability in probabilities {
    let expected = (2.0 * probability - 1.0) /
      (2.0 * probability * (1.0 - probability)).sqrt()
    let tolerance = 1.0e-12 *
      (if expected.abs() > 1.0 { expected.abs() } else { 1.0 })
    @testkit.assert_golden(
      student_two.evaluate(probability),
      expected,
      atol=tolerance,
      rtol=0.0,
    )
  }
  let inverse_four = @distributions.InverseCumulativeStudent::new(4)
  assert_eq(inverse_four.evaluate(0.0), @base.QL_MIN_REAL)
  assert_eq(inverse_four.evaluate(1.0), @base.QL_MAX_REAL)
  for probability in [-0.1, 1.1] {
    assert_true(
      (Ok(inverse_four.evaluate(probability)) catch { e => Err(e) })
      is Err(@base.QlError::Failure(_)),
    )
  }
  let degrees = [3, 4, 5, 10, 30, 100]
  let round_trip_probabilities = [
    1.0e-10,
    1.0e-8,
    1.0e-6,
    1.0e-4,
    0.001,
    0.01,
    0.10,
    0.25,
    0.50,
    0.75,
    0.90,
    0.99,
    0.999,
    1.0 - 1.0e-4,
    1.0 - 1.0e-6,
    1.0 - 1.0e-8,
    1.0 - 1.0e-10,
  ]
  let symmetry_probabilities = [1.0e-8, 1.0e-6, 1.0e-4, 0.001, 0.01, 0.10, 0.25]
  for n in degrees {
    let inverse = @distributions.InverseCumulativeStudent::new(n)
    let cdf = @distributions.CumulativeStudentDistribution::new(n)
    let mut previous = @base.QL_MIN_REAL
    for probability in round_trip_probabilities {
      let value = inverse.evaluate(probability)
      assert_true(value > previous)
      previous = value
      @testkit.assert_golden(
        cdf.evaluate(value),
        probability,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
    for probability in symmetry_probabilities {
      let lower = inverse.evaluate(probability)
      let upper = inverse.evaluate(1.0 - probability)
      let tolerance = 1.0e-8 *
        (if lower.abs() > upper.abs() { lower.abs() } else { upper.abs() })
      @testkit.assert_golden(lower + upper, 0.0, atol=tolerance, rtol=0.0)
    }
  }
}

///|
test "distributions.cpp::testNormal" {
  let average = 1.0
  let sigma = 2.0
  let density = @distributions.NormalDistribution::new(average~, sigma~)
  let cumulative = @distributions.CumulativeNormalDistribution::new(
    average~,
    sigma~,
  )
  let inverse = @distributions.InverseCumulativeNormal::new(average~, sigma~)
  let maddock_inverse = @distributions.MaddockInverseCumulativeNormal::new(
    average~,
    sigma~,
  )
  assert_eq(@distributions.InverseCumulativeNormal::new().evaluate(0.5), 0.0)
  let x_min = average - 6.0 * sigma
  let x_max = average + 6.0 * sigma
  let count = 100001
  let step = (x_max - x_min) / (count - 1).to_double()
  let mut density_error_sum = 0.0
  let mut inverse_roundtrip_error_sum = 0.0
  let mut maddock_roundtrip_error_sum = 0.0
  let mut cumulative_derivative_error_sum = 0.0
  let mut density_derivative_error_sum = 0.0
  let mut density_first = 0.0
  let mut density_last = 0.0
  let mut inverse_first = 0.0
  let mut inverse_last = 0.0
  let mut maddock_first = 0.0
  let mut maddock_last = 0.0
  let mut cumulative_derivative_first = 0.0
  let mut cumulative_derivative_last = 0.0
  let mut density_derivative_first = 0.0
  let mut density_derivative_last = 0.0
  for i in 0..<count {
    let x = x_min + step * i.to_double()
    let delta = x - average
    let expected_density = @core_math.exp(
        -delta * delta / (2.0 * sigma * sigma),
      ) /
      (sigma * (2.0 * @base.M_PI).sqrt())
    let expected_density_derivative = -delta *
      @core_math.exp(-delta * delta / (2.0 * sigma * sigma)) /
      (sigma * sigma * sigma * (2.0 * @base.M_PI).sqrt())
    let actual_density = density.evaluate(x)
    let actual_cumulative = cumulative.evaluate(x)
    let inverse_error = inverse.evaluate(actual_cumulative) - x
    let maddock_error = maddock_inverse.evaluate(actual_cumulative) - x
    let cumulative_derivative_error = cumulative.derivative(x) -
      expected_density
    let density_derivative_error = density.derivative(x) -
      expected_density_derivative
    density_error_sum += (actual_density - expected_density) *
      (actual_density - expected_density)
    inverse_roundtrip_error_sum += inverse_error * inverse_error
    maddock_roundtrip_error_sum += maddock_error * maddock_error
    cumulative_derivative_error_sum += cumulative_derivative_error *
      cumulative_derivative_error
    density_derivative_error_sum += density_derivative_error *
      density_derivative_error
    if i == 0 {
      density_first = (actual_density - expected_density) *
        (actual_density - expected_density)
      inverse_first = inverse_error * inverse_error
      maddock_first = maddock_error * maddock_error
      cumulative_derivative_first = cumulative_derivative_error *
        cumulative_derivative_error
      density_derivative_first = density_derivative_error *
        density_derivative_error
    }
    if i == count - 1 {
      density_last = (actual_density - expected_density) *
        (actual_density - expected_density)
      inverse_last = inverse_error * inverse_error
      maddock_last = maddock_error * maddock_error
      cumulative_derivative_last = cumulative_derivative_error *
        cumulative_derivative_error
      density_derivative_last = density_derivative_error *
        density_derivative_error
    }
  }
  let density_norm = (step *
  (density_error_sum - 0.5 * density_first - 0.5 * density_last)).sqrt()
  let inverse_norm = (step *
  (inverse_roundtrip_error_sum - 0.5 * inverse_first - 0.5 * inverse_last)).sqrt()
  let maddock_norm = (step *
  (maddock_roundtrip_error_sum - 0.5 * maddock_first - 0.5 * maddock_last)).sqrt()
  let cumulative_derivative_norm = (step *
  (
    cumulative_derivative_error_sum -
    0.5 * cumulative_derivative_first -
    0.5 * cumulative_derivative_last
  )).sqrt()
  let density_derivative_norm = (step *
  (
    density_derivative_error_sum -
    0.5 * density_derivative_first -
    0.5 * density_derivative_last
  )).sqrt()
  assert_true(density_norm <= 1.0e-16)
  assert_true(inverse_norm <= 1.0e-7)
  assert_true(maddock_norm <= 1.0e-7)
  assert_true(cumulative_derivative_norm <= 1.0e-16)
  assert_true(density_derivative_norm <= 1.0e-16)
}

///|
test "distributions.cpp::testBivariate" {
  let cases = [
    (0.0, 0.0, 0.0, 0.250000),
    (0.0, 0.0, -0.5, 0.166667),
    (0.0, 0.0, 0.5, 1.0 / 3.0),
    (0.0, -0.5, 0.0, 0.154269),
    (0.0, -0.5, -0.5, 0.081660),
    (0.0, -0.5, 0.5, 0.226878),
    (0.0, 0.5, 0.0, 0.345731),
    (0.0, 0.5, -0.5, 0.273122),
    (0.0, 0.5, 0.5, 0.418340),
    (-0.5, 0.0, 0.0, 0.154269),
    (-0.5, 0.0, -0.5, 0.081660),
    (-0.5, 0.0, 0.5, 0.226878),
    (-0.5, -0.5, 0.0, 0.095195),
    (-0.5, -0.5, -0.5, 0.036298),
    (-0.5, -0.5, 0.5, 0.163319),
    (-0.5, 0.5, 0.0, 0.213342),
    (-0.5, 0.5, -0.5, 0.145218),
    (-0.5, 0.5, 0.5, 0.272239),
    (0.5, 0.0, 0.0, 0.345731),
    (0.5, 0.0, -0.5, 0.273122),
    (0.5, 0.0, 0.5, 0.418340),
    (0.5, -0.5, 0.0, 0.213342),
    (0.5, -0.5, -0.5, 0.145218),
    (0.5, -0.5, 0.5, 0.272239),
    (0.5, 0.5, 0.0, 0.478120),
    (0.5, 0.5, -0.5, 0.419223),
    (0.5, 0.5, 0.5, 0.546244),
    (0.0, 0.0, 0.5.sqrt(), 3.0 / 8.0),
    (0.0, 30.0, -1.0, 0.5),
    (0.0, 30.0, 0.0, 0.5),
    (0.0, 30.0, 1.0, 0.5),
    (30.0, 30.0, -1.0, 1.0),
    (30.0, 30.0, 0.0, 1.0),
    (30.0, 30.0, 1.0, 1.0),
    (-30.0, -1.0, -1.0, 0.0),
    (-30.0, 0.0, -1.0, 0.0),
    (-30.0, 1.0, -1.0, 0.0),
    (-30.0, -1.0, 0.0, 0.0),
    (-30.0, 0.0, 0.0, 0.0),
    (-30.0, 1.0, 0.0, 0.0),
    (-30.0, -1.0, 1.0, 0.0),
    (-30.0, 0.0, 1.0, 0.0),
    (-30.0, 1.0, 1.0, 0.0),
  ]
  for (a, b, rho, expected) in cases {
    let dr78 = @integrals.BivariateCumulativeNormalDistributionDr78::new(rho)
    assert_true((dr78.call(a, b) - expected).abs() < 1.0e-6)
    let west = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(rho)
    assert_true((west.call(a, b) - expected).abs() < 1.0e-6)
  }
  for
    rho_magnitude in [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 0.99999] {
    for sign in [-1.0, 1.0] {
      let rho = sign * rho_magnitude
      let expected = 0.25 + @core_math.asin(rho) / (2.0 * @base.M_PI)
      let dr78 = @integrals.BivariateCumulativeNormalDistributionDr78::new(rho)
      let west = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
        rho,
      )
      assert_true((dr78.call(0.0, 0.0) - expected).abs() < 1.0e-6)
      assert_true((west.call(0.0, 0.0) - expected).abs() < 1.0e-15)
    }
  }
  let dr78 = @integrals.BivariateCumulativeNormalDistributionDr78::new(-0.999)
  let mut y = 6.9
  for _ in 0..<10 {
    let previous = dr78.call(-6.9, y)
    y += 1.0e-5
    assert_true(previous <= dr78.call(-6.9, y))
  }
  let west = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(-0.999)
  for increment in [1.0e-6, 1.0e-8] {
    y = 6.9
    for _ in 0..<10 {
      let previous = west.call(-6.9, y)
      y += increment
      assert_true(previous <= west.call(-6.9, y))
    }
  }
}

///|
test "distributions.cpp::testBivariateCumulativeStudent" {
  let xs = [
    0.00, 0.50, 1.00, 1.50, 2.00, 2.50, 3.00, 4.00, 5.00, 6.00, 7.00, 8.00, 9.00,
    10.00,
  ]
  let degrees = [
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 15, 20, 25, 30, 60, 90, 120, 150, 300, 600,
  ]
  let expected_positive = [
    0.33333, 0.50000, 0.63497, 0.72338, 0.78063, 0.81943, 0.84704, 0.88332, 0.90590,
    0.92124, 0.93231, 0.94066, 0.94719, 0.95243, 0.33333, 0.52017, 0.68114, 0.78925,
    0.85607, 0.89754, 0.92417, 0.95433, 0.96978, 0.97862, 0.98411, 0.98774, 0.99026,
    0.99208, 0.33333, 0.52818, 0.70018, 0.81702, 0.88720, 0.92812, 0.95238, 0.97667,
    0.98712, 0.99222, 0.99497, 0.99657, 0.99756, 0.99821, 0.33333, 0.53245, 0.71052,
    0.83231, 0.90402, 0.94394, 0.96612, 0.98616, 0.99353, 0.99664, 0.99810, 0.99885,
    0.99927, 0.99951, 0.33333, 0.53510, 0.71701, 0.84196, 0.91449, 0.95344, 0.97397,
    0.99095, 0.99637, 0.99836, 0.99918, 0.99956, 0.99975, 0.99985, 0.33333, 0.53689,
    0.72146, 0.84862, 0.92163, 0.95972, 0.97893, 0.99365, 0.99779, 0.99913, 0.99962,
    0.99982, 0.99990, 0.99995, 0.33333, 0.53819, 0.72470, 0.85348, 0.92679, 0.96415,
    0.98230, 0.99531, 0.99857, 0.99950, 0.99981, 0.99992, 0.99996, 0.99998, 0.33333,
    0.53917, 0.72716, 0.85719, 0.93070, 0.96743, 0.98470, 0.99639, 0.99903, 0.99970,
    0.99990, 0.99996, 0.99998, 0.99999, 0.33333, 0.53994, 0.72909, 0.86011, 0.93375,
    0.96995, 0.98650, 0.99713, 0.99931, 0.99981, 0.99994, 0.99998, 0.99999, 1.00000,
    0.33333, 0.54056, 0.73065, 0.86247, 0.93621, 0.97194, 0.98788, 0.99766, 0.99950,
    0.99988, 0.99996, 0.99999, 1.00000, 1.00000, 0.33333, 0.54243, 0.73540, 0.86968,
    0.94362, 0.97774, 0.99168, 0.99890, 0.99985, 0.99998, 1.00000, 1.00000, 1.00000,
    1.00000, 0.33333, 0.54338, 0.73781, 0.87336, 0.94735, 0.98053, 0.99337, 0.99932,
    0.99993, 0.99999, 1.00000, 1.00000, 1.00000, 1.00000, 0.33333, 0.54395, 0.73927,
    0.87560, 0.94959, 0.98216, 0.99430, 0.99952, 0.99996, 1.00000, 1.00000, 1.00000,
    1.00000, 1.00000, 0.33333, 0.54433, 0.74025, 0.87709, 0.95108, 0.98322, 0.99489,
    0.99963, 0.99998, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 0.33333, 0.54528,
    0.74271, 0.88087, 0.95482, 0.98580, 0.99623, 0.99983, 0.99999, 1.00000, 1.00000,
    1.00000, 1.00000, 1.00000, 0.33333, 0.54560, 0.74354, 0.88215, 0.95607, 0.98663,
    0.99664, 0.99987, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 0.33333,
    0.54576, 0.74396, 0.88279, 0.95669, 0.98704, 0.99683, 0.99989, 1.00000, 1.00000,
    1.00000, 1.00000, 1.00000, 1.00000, 0.33333, 0.54586, 0.74420, 0.88317, 0.95706,
    0.98729, 0.99695, 0.99990, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000,
    0.33333, 0.54605, 0.74470, 0.88394, 0.95781, 0.98777, 0.99717, 0.99992, 1.00000,
    1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 0.33333, 0.54615, 0.74495, 0.88432,
    0.95818, 0.98801, 0.99728, 0.99993, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000,
    1.00000,
  ]
  let expected_negative = [
    0.16667, 0.36554, 0.54022, 0.65333, 0.72582, 0.77465, 0.80928, 0.85466, 0.88284,
    0.90196, 0.91575, 0.92616, 0.93429, 0.94081, 0.16667, 0.38889, 0.59968, 0.73892,
    0.82320, 0.87479, 0.90763, 0.94458, 0.96339, 0.97412, 0.98078, 0.98518, 0.98823,
    0.99044, 0.16667, 0.39817, 0.62478, 0.77566, 0.86365, 0.91391, 0.94330, 0.97241,
    0.98483, 0.99086, 0.99410, 0.99598, 0.99714, 0.99790, 0.16667, 0.40313, 0.63863,
    0.79605, 0.88547, 0.93396, 0.96043, 0.98400, 0.99256, 0.99614, 0.99782, 0.99868,
    0.99916, 0.99944, 0.16667, 0.40620, 0.64740, 0.80900, 0.89902, 0.94588, 0.97007,
    0.98972, 0.99591, 0.99816, 0.99909, 0.99951, 0.99972, 0.99983, 0.16667, 0.40829,
    0.65345, 0.81794, 0.90820, 0.95368, 0.97607, 0.99290, 0.99755, 0.99904, 0.99958,
    0.99980, 0.99989, 0.99994, 0.16667, 0.40980, 0.65788, 0.82449, 0.91482, 0.95914,
    0.98010, 0.99482, 0.99844, 0.99946, 0.99979, 0.99991, 0.99996, 0.99998, 0.16667,
    0.41095, 0.66126, 0.82948, 0.91981, 0.96314, 0.98295, 0.99605, 0.99895, 0.99968,
    0.99989, 0.99996, 0.99998, 0.99999, 0.16667, 0.41185, 0.66393, 0.83342, 0.92369,
    0.96619, 0.98506, 0.99689, 0.99926, 0.99980, 0.99994, 0.99998, 0.99999, 1.00000,
    0.16667, 0.41257, 0.66608, 0.83661, 0.92681, 0.96859, 0.98667, 0.99748, 0.99946,
    0.99987, 0.99996, 0.99999, 1.00000, 1.00000, 0.16667, 0.41476, 0.67268, 0.84633,
    0.93614, 0.97550, 0.99103, 0.99884, 0.99984, 0.99998, 1.00000, 1.00000, 1.00000,
    1.00000, 0.16667, 0.41586, 0.67605, 0.85129, 0.94078, 0.97877, 0.99292, 0.99930,
    0.99993, 0.99999, 1.00000, 1.00000, 1.00000, 1.00000, 0.16667, 0.41653, 0.67810,
    0.85430, 0.94356, 0.98066, 0.99396, 0.99950, 0.99996, 1.00000, 1.00000, 1.00000,
    1.00000, 1.00000, 0.16667, 0.41698, 0.67947, 0.85632, 0.94540, 0.98189, 0.99461,
    0.99962, 0.99998, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 0.16667, 0.41810,
    0.68294, 0.86141, 0.94998, 0.98483, 0.99607, 0.99982, 0.99999, 1.00000, 1.00000,
    1.00000, 1.00000, 1.00000, 0.16667, 0.41847, 0.68411, 0.86312, 0.95149, 0.98577,
    0.99651, 0.99987, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 0.16667,
    0.41866, 0.68470, 0.86398, 0.95225, 0.98623, 0.99672, 0.99989, 1.00000, 1.00000,
    1.00000, 1.00000, 1.00000, 1.00000, 0.16667, 0.41877, 0.68505, 0.86449, 0.95270,
    0.98650, 0.99684, 0.99990, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000,
    0.16667, 0.41900, 0.68576, 0.86552, 0.95360, 0.98705, 0.99707, 0.99992, 1.00000,
    1.00000, 1.00000, 1.00000, 1.00000, 1.00000, 0.16667, 0.41911, 0.68612, 0.86604,
    0.95405, 0.98731, 0.99719, 0.99993, 1.00000, 1.00000, 1.00000, 1.00000, 1.00000,
    1.00000,
  ]
  for i, n in degrees {
    let positive = @distributions.BivariateCumulativeStudentDistribution::new(
      n.reinterpret_as_uint(),
      0.5,
    )
    let negative = @distributions.BivariateCumulativeStudentDistribution::new(
      n.reinterpret_as_uint(),
      -0.5,
    )
    for j, x in xs {
      @testkit.assert_golden(
        positive.evaluate(x, x),
        expected_positive[i * xs.length() + j],
        atol=1.0e-5,
        rtol=0.0,
      )
      @testkit.assert_golden(
        negative.evaluate(x, x),
        expected_negative[i * xs.length() + j],
        atol=1.0e-5,
        rtol=0.0,
      )
    }
  }
  let cases : Array[(Int32, Double, Double, Double, Double)] = [
    (2, -1.0, 5.0, 8.0, 0.973491),
    (2, 1.0, -2.0, 8.0, 0.091752),
    (2, 1.0, 5.25, -9.5, 0.005450),
    (3, -0.5, -5.0, -5.0, 0.000220),
    (4, -1.0, -8.0, 7.5, 0.0),
    (4, 0.5, -5.5, 10.0, 0.002655),
    (4, 1.0, -5.0, 6.0, 0.003745),
    (4, 1.0, 6.0, 5.5, 0.997336),
    (5, -0.5, -7.0, -6.25, 0.000004),
    (5, -0.5, 3.75, -7.25, 0.000166),
    (5, -0.5, 7.75, -1.25, 0.133073),
    (6, 0.0, 7.5, 3.25, 0.991149),
    (7, -0.5, -1.0, -8.5, 0.000001),
    (7, -1.0, -4.25, -4.0, 0.0),
    (7, 0.0, 0.5, -2.25, 0.018819),
    (8, -1.0, 8.25, 1.75, 0.940866),
    (8, 0.0, 2.25, 4.75, 0.972105),
    (9, -0.5, -4.0, 8.25, 0.001550),
    (9, -1.0, -1.25, -8.75, 0.0),
    (9, -1.0, 5.75, -6.0, 0.0),
    (9, 0.5, -6.5, -9.5, 0.000001),
    (9, 1.0, -2.0, 9.25, 0.038276),
    (10, -1.0, -0.5, 6.0, 0.313881),
    (10, 0.5, 0.0, 9.25, 0.5),
    (10, 0.5, 6.75, -2.25, 0.024090),
    (10, 1.0, -1.75, -1.0, 0.055341),
    (15, 0.0, -1.25, -4.75, 0.000029),
    (15, 0.0, -2.0, -1.5, 0.003411),
    (15, 0.5, 3.0, -3.25, 0.002691),
    (20, -0.5, 2.0, -1.25, 0.098333),
    (20, -1.0, 3.0, 8.0, 0.996462),
    (20, 0.0, -7.5, 1.5, 0.0),
    (20, 0.5, 1.25, 9.75, 0.887136),
    (25, -1.0, -4.25, 5.0, 0.000111),
    (25, 0.5, 9.5, -1.5, 0.073069),
    (25, 1.0, -6.5, -3.25, 0.0),
    (30, -1.0, -7.75, 10.0, 0.0),
    (30, 1.0, 0.5, 9.5, 0.689638),
    (60, -1.0, -3.5, -8.25, 0.0),
    (60, -1.0, 4.25, 0.75, 0.771869),
    (60, -1.0, 5.75, 3.75, 0.9998),
    (60, 0.5, -4.5, 8.25, 0.000016),
    (60, 1.0, 6.5, -4.0, 0.000088),
    (90, -0.5, -3.75, -2.75, 0.0),
    (90, 0.5, 8.75, -7.0, 0.0),
    (120, 0.0, -3.5, -9.25, 0.0),
    (120, 0.0, -8.25, 5.0, 0.0),
    (120, 1.0, -0.75, 3.75, 0.227361),
    (120, 1.0, -3.5, -8.0, 0.0),
    (150, 0.0, 10.0, -1.75, 0.041082),
    (300, -0.5, -6.0, 3.75, 0.0),
    (300, -0.5, 3.5, -4.5, 0.000004),
    (300, 0.0, 6.5, -5.0, 0.0),
    (600, -0.5, 9.25, 1.5, 0.93293),
    (600, -1.0, -9.25, 1.5, 0.0),
    (600, 0.5, -5.0, 8.0, 0.0),
    (600, 1.0, -2.75, -9.0, 0.0),
    (1000, -0.5, -2.5, 0.25, 0.000589),
    (1000, -0.5, 3.0, 1.0, 0.839842),
    (2000, -1.0, 9.0, -4.75, 0.000001),
    (2000, 0.5, 9.75, 7.25, 1.0),
    (2000, 1.0, 0.75, -9.0, 0.0),
    (5000, -0.5, 9.75, 5.5, 1.0),
    (5000, -1.0, 6.0, 1.0, 0.841321),
    (5000, 1.0, 4.0, -7.75, 0.0),
    (10000, 0.5, 1.5, 6.0, 0.933177),
  ]
  for (n, rho, x, y, expected) in cases {
    let distribution = @distributions.BivariateCumulativeStudentDistribution::new(
      n.reinterpret_as_uint(),
      rho,
    )
    @testkit.assert_golden(
      distribution.evaluate(x, y),
      expected,
      atol=1.0e-6,
      rtol=0.0,
    )
  }
}

///|
test "distributions.cpp::testBivariateCumulativeStudentVsBivariate" {
  let n = 10000U
  for rho = -1.0; rho < 1.01; rho = rho + 0.25 {
    let student = @distributions.BivariateCumulativeStudentDistribution::new(
      n, rho,
    )
    let normal = @integrals.BivariateCumulativeNormalDistributionWe04DP::new(
      rho,
    )
    let mut total_difference = 0.0
    let mut count = 0
    for x = -10.0; x < 10.1; x = x + 0.5 {
      for y = -10.0; y < 10.1; y = y + 0.5 {
        let difference = (student.evaluate(x, y) - normal.call(x, y)).abs()
        assert_true(difference <= 4.0e-5)
        total_difference += difference
        count += 1
      }
    }
    assert_true(total_difference / count.to_double() <= 3.0e-6)
  }
}
