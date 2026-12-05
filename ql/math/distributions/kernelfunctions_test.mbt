// Ported from QuantLib v1.44 ql/math/kernelfunctions.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
test "Gaussian kernel matches scaled normal functions" {
  let kernel = @distributions.GaussianKernel::new(1.0, 2.0)
  let scale = @base.M_SQRT2 * @base.M_SQRTPI
  let density = @distributions.NormalDistribution::new(average=1.0, sigma=2.0)
  let cumulative = @distributions.CumulativeNormalDistribution::new(
    average=1.0,
    sigma=2.0,
  )
  let x = 3.0
  @testkit.assert_close_fraction(
    kernel.evaluate(x),
    density.evaluate(x) * scale,
    1.0e-15,
  )
  @testkit.assert_close_fraction(
    kernel.derivative(x),
    density.derivative(x) * scale,
    1.0e-15,
  )
  @testkit.assert_close_fraction(
    kernel.primitive(x),
    cumulative.evaluate(x) * scale,
    1.0e-15,
  )
  let as_trait : &@distributions.KernelFunction = kernel
  assert_eq(as_trait.evaluate(x), kernel.evaluate(x))
}

///|
test "Gaussian kernel rejects nonpositive sigma" {
  assert_true(
    (Ok(@distributions.GaussianKernel::new(0.0, 0.0)) catch { e => Err(e) })
    is Err(@base.QlError::Requirement(_)),
  )
}
