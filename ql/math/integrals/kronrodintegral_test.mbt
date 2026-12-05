///|
test "non-adaptive Gauss-Kronrod reuses samples across nested rules" {
  let quadrature = @integrals.GaussKronrodNonAdaptive::new(1.0e-10, 87, 0.1)
  quadrature.set_relative_accuracy(0.0)
  assert_eq(quadrature.relative_accuracy(), 0.0)
  let integrator : &@integrals.Integrator = quadrature
  for case in [(1.0, 21), (12.0, 43), (24.0, 87)] {
    let (frequency, evaluations) = case
    let mut calls = 0
    let result = integrator.call(
      x => {
        calls += 1
        @core_math.cos(frequency * x)
      },
      -1.0,
      1.0,
    )
    @testkit.assert_close_fraction(
      result,
      2.0 * @core_math.sin(frequency) / frequency,
      1.0e-12,
    )
    assert_eq(calls, evaluations)
    assert_eq(integrator.number_of_evaluations(), evaluations)
    assert_true(integrator.absolute_error().is_finite())
  }
}

///|
test "adaptive Gauss-Kronrod splits the interval and checks the budget" {
  let integrator : &@integrals.Integrator = @integrals.GaussKronrodAdaptive::new(
    1.0e-8,
    max_function_evaluations=45,
  )
  @testkit.assert_close_fraction(
    integrator.call(x => x.abs(), -1.0, 1.0),
    1.0,
    1.0e-14,
  )
  assert_eq(integrator.number_of_evaluations(), 45)
  integrator.set_max_evaluations(44)
  let result = Ok(integrator.call(x => x.abs(), -1.0, 1.0)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
  assert_eq(integrator.number_of_evaluations(), 15)
}
