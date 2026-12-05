// Supplemental tests for half-infinite quadrature and interval dispatch.

///|
test "exp-sinh integrates directly over the positive half-line" {
  let quadrature = @integrals.ExpSinhIntegral::new()
  let integrator : &@integrals.Integrator = quadrature
  let mut calls = 0
  let density : (Double) -> Double raise = fn(x) raise {
    assert_true(x > 0.0 && x.is_finite())
    calls += 1
    x * @core_math.exp(-x)
  }
  @testkit.assert_close_fraction(quadrature.integrate(density), 1.0, 1.0e-8)
  assert_true(calls > 0)
  assert_eq(integrator.number_of_evaluations(), calls)
  assert_true(integrator.absolute_error().is_finite())
  let direct_calls = calls
  calls = 0
  @testkit.assert_close_fraction(
    integrator.call(density, 0.0, @base.QL_MAX_REAL),
    1.0,
    1.0e-8,
  )
  assert_eq(calls, direct_calls)
  assert_eq(integrator.number_of_evaluations(), direct_calls)
  assert_eq(quadrature.integrate(_ => 0.0), 0.0)
  assert_eq(integrator.absolute_error(), 0.0)
  assert_true(integrator.number_of_evaluations() < calls)
}

///|
test "exp-sinh shifts and reflects half-infinite intervals" {
  let integrator : &@integrals.Integrator = @integrals.ExpSinhIntegral::new()
  for endpoint in [@double.infinity, @base.QL_MAX_REAL] {
    let mut calls = 0
    let right : (Double) -> Double raise = fn(x) raise {
      assert_true(x >= 1.0 && x.is_finite())
      calls += 1
      let distance = x - 1.0
      distance * @core_math.exp(-distance)
    }
    let left : (Double) -> Double raise = fn(x) raise {
      assert_true(x <= 1.0 && x.is_finite())
      calls += 1
      let distance = 1.0 - x
      distance * @core_math.exp(-distance)
    }
    let right_result = integrator.call(right, 1.0, endpoint)
    @testkit.assert_close_fraction(right_result, 1.0, 1.0e-8)
    assert_true(calls > 0)
    assert_eq(integrator.number_of_evaluations(), calls)
    calls = 0
    let left_result = integrator.call(left, -endpoint, 1.0)
    @testkit.assert_close_fraction(left_result, 1.0, 1.0e-8)
    assert_true(calls > 0)
    assert_eq(integrator.number_of_evaluations(), calls)
    calls = 0
    assert_eq(integrator.call(right, endpoint, 1.0), -right_result)
    assert_eq(integrator.number_of_evaluations(), calls)
    calls = 0
    assert_eq(integrator.call(left, 1.0, -endpoint), -left_result)
    assert_eq(integrator.number_of_evaluations(), calls)
  }
}

///|
test "exp-sinh rejects bounds outside the half-line quadrature domain" {
  let integrator : &@integrals.Integrator = @integrals.ExpSinhIntegral::new()
  let mut calls = 0
  let integrand : (Double) -> Double raise = fn(_) {
    calls += 1
    1.0
  }
  for
    bounds in [
      (0.0, 1.0),
      (@double.neg_infinity, @double.infinity),
      (@base.QL_MIN_REAL, @base.QL_MAX_REAL),
      (@double.not_a_number, @double.infinity),
    ] {
    let (a, b) = bounds
    let result = Ok(integrator.call(integrand, a, b)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::Requirement(_)))
    assert_eq(integrator.number_of_evaluations(), 0)
  }
  assert_eq(calls, 0)
}
