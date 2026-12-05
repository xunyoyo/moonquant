///|
test "Filon integrates a constant amplitude for either oscillatory factor" {
  let sine : &@integrals.Integrator = @integrals.FilonIntegral::new(
    Sine,
    1.0,
    2,
  )
  let cosine : &@integrals.Integrator = @integrals.FilonIntegral::new(
    Cosine,
    1.0,
    2,
  )
  let endpoint = 1.5707963267948966
  assert_true((sine.call(_ => 1.0, 0.0, endpoint) - 1.0).abs() < 1.0e-14)
  assert_true((cosine.call(_ => 1.0, endpoint, 0.0) + 1.0).abs() < 1.0e-14)
  assert_eq(sine.number_of_evaluations(), 0)
}
