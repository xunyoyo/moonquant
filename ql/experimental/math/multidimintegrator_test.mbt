// Ported from QuantLib v1.44 test-suite/integrals.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2015 Peter Caspers

///|
test "integrals.cpp::testTwoDimensionalIntegration" {
  let first : &@integrals.Integrator = @integrals.TrapezoidIntegral::new(
    1.0e-6,
    1000,
    @integrals.Default::new(),
  )
  let second : &@integrals.Integrator = @integrals.TrapezoidIntegral::new(
    1.0e-6,
    1000,
    @integrals.Default::new(),
  )
  let result = @integrals.TwoDimensionalIntegral::new(first, second).call(
    (x, y) => x * y,
    (0.0, 0.0),
    (1.0, 2.0),
  )
  @testkit.assert_golden(result, 1.0, atol=1.0e-6, rtol=0.0)
  let translated = @math.MultidimIntegral::new([first, second]).call(
    point => point[0] * point[1],
    [0.0, 0.0],
    [1.0, 2.0],
  )
  @testkit.assert_golden(translated, 1.0, atol=1.0e-6, rtol=0.0)
}

///|
test "MultidimIntegral recursively binds all dimensions" {
  let integrator : &@integrals.Integrator = @integrals.SegmentIntegral::new(1)
  let integral = MultidimIntegral::new([integrator, integrator, integrator])
  assert_eq(integral.call(_ => 1.0, [0.0, 0.0, 0.0], [2.0, 3.0, 4.0]), 24.0)
}

///|
test "MultidimIntegral rejects a zero-dimensional call" {
  let integral = @math.MultidimIntegral::new([])
  let result = Ok(integral.call(_ => 1.0, [], [])) catch { error => Err(error) }
  assert_true(result is Err(@base.QlError::Requirement(_)))
}
