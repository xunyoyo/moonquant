// Supplemental tests for transformed quadrature and integrator diagnostics.

///|
test "tanh-sinh resolves an integrable endpoint singularity" {
  let integrator : &@integrals.Integrator = @integrals.TanhSinhIntegral::new()
  let mut calls = 0
  let integrand : (Double) -> Double raise = fn(x) raise {
    assert_true(x > 0.0 && x < 1.0)
    calls += 1
    1.0 / x.sqrt()
  }
  let value = integrator.call(integrand, 0.0, 1.0)
  @testkit.assert_close_fraction(value, 2.0, 1.0e-8)
  assert_true(calls > 0)
  assert_eq(integrator.number_of_evaluations(), calls)
  assert_true(integrator.absolute_error().is_finite())
  calls = 0
  assert_eq(integrator.call(integrand, 1.0, 0.0), -value)
  assert_eq(integrator.number_of_evaluations(), calls)
  assert_eq(integrator.call(integrand, 0.0, 0.0), 0.0)
  assert_eq(integrator.number_of_evaluations(), 0)
}

///|
test "tanh-sinh integrates over infinite intervals" {
  let integrator : &@integrals.Integrator = @integrals.TanhSinhIntegral::new()
  let right = integrator.call(
    x => @core_math.exp(1.0 - x),
    1.0,
    @base.QL_MAX_REAL,
  )
  let left = integrator.call(
    x => @core_math.exp(x - 1.0),
    @double.neg_infinity,
    1.0,
  )
  let whole = integrator.call(
    x => 1.0 / (1.0 + x * x),
    @base.QL_MIN_REAL,
    @double.infinity,
  )
  @testkit.assert_close_fraction(right, 1.0, 1.0e-8)
  @testkit.assert_close_fraction(left, 1.0, 1.0e-8)
  @testkit.assert_close_fraction(whole, @base.M_PI, 1.0e-8)
}

///|
test "tanh-sinh reaches the fourth refinement for a narrow peak" {
  let integrator : &@integrals.Integrator = @integrals.TanhSinhIntegral::new()
  let value = integrator.call(
    x => {
      let offset = (x - 0.55) / 0.001
      1.0 + 1000.0 * @core_math.exp(-(offset * offset))
    },
    0.0,
    1.0,
  )
  @testkit.assert_close_fraction(value, 2.7724538509, 1.0e-8)
}

///|
test "tanh-sinh reports finite-interval error on the normalized interval" {
  let integrator : &@integrals.Integrator = @integrals.TanhSinhIntegral::new(
    relative_tolerance=1.0e-6,
  )
  integrator.set_absolute_accuracy(1.0e-7)
  let value = integrator.call(
    x => {
      let offset = x / 128.0 - 0.55
      1.0 / (1.0 + 1000.0 * (offset * offset))
    },
    0.0,
    128.0,
  )
  let scale = 1000.0.sqrt()
  let expected = 128.0 /
    scale *
    (@core_math.atan(0.45 * scale) + @core_math.atan(0.55 * scale))
  @testkit.assert_close_fraction(value, expected, 1.0e-6)
  @testkit.assert_close_fraction(integrator.absolute_error(), 2.97e-8, 1.0e-2)
  assert_true(integrator.integration_success())
}

///|
test "tanh-sinh preserves the callback error and the attempted evaluation count" {
  let integrator : &@integrals.Integrator = @integrals.TanhSinhIntegral::new()
  let result = Ok(
    integrator.call(_ => @base.ql_fail("sample failed"), 0.0, 1.0),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure("sample failed")))
  assert_eq(integrator.number_of_evaluations(), 1)
  assert_true(integrator.absolute_error().is_nan())
}
