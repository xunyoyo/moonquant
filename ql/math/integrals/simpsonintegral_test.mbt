///|
test "Simpson extrapolation refines through the sixth iteration" {
  let integral : &@integrals.Integrator = @integrals.SimpsonIntegral::new(
    1.0e-12, 7,
  )
  let cubic : (Double) -> Double raise = x => x * x * x
  assert_eq(integral.call(cubic, 1.0, 0.0), -0.25)
  assert_eq(integral.number_of_evaluations(), 65)
  integral.set_max_evaluations(6)
  let result = Ok(integral.call(cubic, 0.0, 1.0)) catch { error => Err(error) }
  assert_true(
    result is Err(@base.QlError::Failure("max number of iterations reached")),
  )
  assert_eq(integral.number_of_evaluations(), 33)
}
