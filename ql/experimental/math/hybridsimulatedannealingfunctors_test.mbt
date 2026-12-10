// Ported from QuantLib v1.44 ql/experimental/math/hybridsimulatedannealingfunctors.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Andres Hernandez

///|
test "Seeded Gaussian samplers use the same draws for each proposal transform" {
  let current = @linear_algebra.QlArray::new(4, fill=1.0)
  let temperature = @linear_algebra.QlArray::new(4, fill=1.0)
  let gaussian = @linear_algebra.QlArray::new(4)
  let lognormal = @linear_algebra.QlArray::new(4)
  let lower = @linear_algebra.QlArray::new(4, fill=0.75)
  let upper = @linear_algebra.QlArray::new(4, fill=1.25)
  let ring = @linear_algebra.QlArray::new(4)
  let mirror = @linear_algebra.QlArray::new(4)
  @math.SamplerGaussian::new(seed=0).call(gaussian, current, temperature)
  @math.SamplerLogNormal::new(seed=0).call(lognormal, current, temperature)
  @math.SamplerRingGaussian::new(lower, upper, seed=0).call(
    ring, current, temperature,
  )
  @math.SamplerMirrorGaussian::new(lower, upper, seed=0).call(
    mirror, current, temperature,
  )
  for i in 0..<4 {
    @testkit.assert_golden(
      lognormal[i],
      @core_math.exp(gaussian[i] - current[i]),
      atol=1.0e-14,
      rtol=0.0,
    )
    assert_true(ring[i] >= lower[i] && ring[i] <= upper[i])
    assert_true(mirror[i] >= lower[i] && mirror[i] <= upper[i])
  }
}

///|
test "Bounded Gaussian samplers read only the bounds for the current point" {
  let lower = @linear_algebra.QlArray::from_iter([0.0, 2.0].iter())
  let upper = @linear_algebra.QlArray::from_iter([1.0, 1.0].iter())
  let current = @linear_algebra.QlArray::new(1, fill=0.5)
  let temperature = @linear_algebra.QlArray::new(1)
  let ring = @linear_algebra.QlArray::new(1)
  let mirror = @linear_algebra.QlArray::new(1)
  @math.SamplerRingGaussian::new(lower, upper, seed=0).call(
    ring, current, temperature,
  )
  @math.SamplerMirrorGaussian::new(lower, upper, seed=0).call(
    mirror, current, temperature,
  )
  assert_eq(ring[0], 0.5)
  assert_eq(mirror[0], 0.5)
}

///|
test "Annealing temperature schedules retain their per-coordinate cooling rates" {
  let current = @linear_algebra.QlArray::new(2, fill=4.0)
  let steps = @linear_algebra.QlArray::from_iter([4.0, 16.0].iter())
  let result = @linear_algebra.QlArray::new(2)
  @math.TemperatureBoltzmann::new(4.0, 2).call(result, current, steps)
  @testkit.assert_golden(
    result[0],
    4.0 / @core_math.ln(4.0),
    atol=1.0e-14,
    rtol=0.0,
  )
  @math.TemperatureCauchy::new(4.0, 2).call(result, current, steps)
  assert_eq(result[1], 0.25)
  @math.TemperatureCauchy1D::new(4.0, 2).call(result, current, steps)
  assert_eq(result[1], 1.0)
  @math.TemperatureExponential::new(4.0, 2, power=0.5).call(
    result, current, steps,
  )
  assert_eq(result[0], 0.25)
  @math.TemperatureVeryFastAnnealing::new(4.0, 0.5, 16.0, 2).call(
    result, current, steps,
  )
  @testkit.assert_golden(result[1], 0.5, atol=1.0e-14, rtol=0.0)
}

///|
test "Reannealing samples Problem along each axis and rescales the steps" {
  let current = @linear_algebra.QlArray::from_iter([1.0, 1.0].iter())
  let cost = @optimization.SimpleCostFunction::new(point => {
    @linear_algebra.QlArray::new(1, fill=point[0] + 2.0 * point[1])
  })
  let problem = @optimization.Problem::new(
    cost,
    @optimization.NoConstraint::new(),
    initial_value=current,
  )
  let reanneal = @math.ReannealingFiniteDifferences::new(2.0, 2, step_size=0.25)
  reanneal.set_problem(problem)
  let steps = @linear_algebra.QlArray::new(2)
  let temperature = @linear_algebra.QlArray::new(2, fill=1.0)
  reanneal.call(steps, current, 3.0, temperature)
  @testkit.assert_golden(
    steps[0],
    @core_math.pow(@core_math.ln(4.0), 2.0),
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(
    steps[1],
    @core_math.pow(@core_math.ln(2.0), 2.0),
    atol=1.0e-14,
    rtol=0.0,
  )
  assert_eq(problem.function_evaluation(), 2)
}
