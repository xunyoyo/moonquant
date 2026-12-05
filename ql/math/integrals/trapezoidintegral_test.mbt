///|
test "trapezoid policies retain their refinement factors and minimum iterations" {
  let default_policy = @integrals.Default::new()
  let midpoint_policy = @integrals.MidPoint::new()
  assert_eq(
    @integrals.TrapezoidIntegrationPolicy::nb_evaluations(default_policy),
    2,
  )
  assert_eq(
    @integrals.TrapezoidIntegrationPolicy::nb_evaluations(midpoint_policy),
    3,
  )
  let default_rule : &@integrals.Integrator = @integrals.TrapezoidIntegral::new(
    1.0e-8, 7, default_policy,
  )
  let midpoint_rule : &@integrals.Integrator = @integrals.TrapezoidIntegral::new(
    1.0e-8, 7, midpoint_policy,
  )
  for case in [(default_rule, 65), (midpoint_rule, 730)] {
    let (integrator, evaluations) = case
    @testkit.assert_close_fraction(
      integrator.call(x => 1.0 + 2.0 * x, 0.0, 1.0),
      2.0,
      1.0e-14,
    )
    assert_eq(integrator.number_of_evaluations(), evaluations)
  }
  default_rule.set_max_evaluations(6)
  let result = Ok(default_rule.call(_ => 1.0, 0.0, 1.0)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure(_)))
  assert_eq(default_rule.number_of_evaluations(), 33)
}
