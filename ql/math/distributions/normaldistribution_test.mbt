// Ported from QuantLib v1.44 ql/math/distributions/normaldistribution.hpp.
// Ported from QuantLib v1.44 ql/math/distributions/normaldistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2008 StatPro Italia srl
// Copyright (C) 2010 Kakhkhor Abdijalilov

///|
test "normal density, cumulative probability, and derivatives" {
  let density = @distributions.GaussianDistribution::new(average=1.0, sigma=2.0)
  let cumulative = @distributions.CumulativeNormalDistribution::new(
    average=1.0,
    sigma=2.0,
  )
  @testkit.assert_close_fraction(
    density.evaluate(3.0),
    0.12098536225957168,
    1.0e-15,
  )
  @testkit.assert_close_fraction(
    density.derivative(3.0),
    -0.06049268112978584,
    1.0e-15,
  )
  @testkit.assert_close_fraction(
    cumulative.evaluate(3.0),
    0.8413447460685429,
    1.0e-15,
  )
  @testkit.assert_close_fraction(
    cumulative.derivative(3.0),
    density.evaluate(3.0),
    1.0e-15,
  )
  assert_eq(density.evaluate(100.0), 0.0)
  assert_eq(density.derivative(100.0), 0.0)
  let standard = @distributions.CumulativeNormalDistribution::new()
  @testkit.assert_close_fraction(
    standard.evaluate(-10.0),
    7.619853024160526e-24,
    2.0e-15,
  )
}

///|
test "Acklam and Moro inverse normal regions and endpoints" {
  let acklam = @distributions.InvCumulativeNormalDistribution::new()
  let moro = @distributions.MoroInverseCumulativeNormal::new()
  for
    (p, expected) in [
      (0.01, -2.3263478740408408),
      (0.25, -0.6744897501960817),
      (0.99, 2.3263478740408408),
    ] {
    let value = acklam.evaluate(p)
    assert_eq(value, @distributions.InverseCumulativeNormal::standard_value(p))
    @testkit.assert_close_fraction(value, expected, 1.15e-9)
    @testkit.assert_close_fraction(moro.evaluate(p), expected, 2.0e-8)
  }
  assert_eq(acklam.evaluate(0.0), @base.QL_MIN_REAL)
  assert_eq(acklam.evaluate(1.0), @base.QL_MAX_REAL)
  assert_true(
    (Ok(acklam.evaluate(-1.0e-8)) catch { e => Err(e) })
    is Err(@base.QlError::Failure(_)),
  )
  assert_true(
    (Ok(moro.evaluate(0.0)) catch { e => Err(e) })
    is Err(@base.QlError::Requirement(_)),
  )
}

///|
test "Maddock quantile retains precision near the median" {
  let inverse = @distributions.MaddockInverseCumulativeNormal::new()
  // Reference values from Python 3.14 statistics.NormalDist.inv_cdf.
  for
    (p, expected) in [
      (0.49999999, -2.506628273311623e-8),
      (0.50000001, 2.506628287226205e-8),
      (0.49999999999999994, -1.3914582123358833e-16),
      (0.5000000000000001, 2.7829164246717666e-16),
    ] {
    @testkit.assert_close_fraction(inverse.evaluate(p), expected, 1.0e-15)
  }
  assert_eq(inverse.evaluate(0.5), 0.0)
}

///|
test "Maddock normal tails and parameter checks" {
  let inverse = @distributions.MaddockInverseCumulativeNormal::new()
  let cumulative = @distributions.MaddockCumulativeNormal::new()
  let shifted = @distributions.MaddockInverseCumulativeNormal::new(
    average=3.0,
    sigma=2.0,
  )
  assert_eq(shifted.evaluate(0.5), 3.0)
  let z = inverse.evaluate(1.0e-10)
  @testkit.assert_close_fraction(z, -6.361340902404057, 2.0e-15)
  @testkit.assert_close_fraction(
    shifted.evaluate(1.0e-10),
    3.0 + 2.0 * z,
    2.0e-15,
  )
  @testkit.assert_close_fraction(cumulative.evaluate(z), 1.0e-10, 1.0e-14)
  @testkit.assert_close_fraction(
    inverse.evaluate(1.0e-300),
    -37.0470962993612,
    2.0e-15,
  )
  let smallest = 1UL.reinterpret_as_double()
  @testkit.assert_close_fraction(
    inverse.evaluate(smallest),
    -38.467405617144344,
    2.0e-15,
  )
  assert_true(
    (Ok(inverse.evaluate(0.0)) catch { e => Err(e) })
    is Err(@base.QlError::Failure(_)),
  )
  assert_true(
    (Ok(inverse.evaluate(1.0)) catch { e => Err(e) })
    is Err(@base.QlError::Failure(_)),
  )
  let nan = 0x7ff8000000000000UL.reinterpret_as_double()
  assert_true(
    (Ok(cumulative.evaluate(nan)) catch { e => Err(e) })
    is Err(@base.QlError::Requirement(_)),
  )
  assert_true(
    (Ok(@distributions.MaddockCumulativeNormal::new(sigma=0.0)) catch {
      e => Err(e)
    })
    is Err(@base.QlError::Requirement(_)),
  )
}
