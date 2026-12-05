///|
test "Gauss-Lobatto preserves the rounded node on a cancelling cubic" {
  let integrator : &@integrals.Integrator = @integrals.GaussLobattoIntegral::new(
    100, 1.0e-8,
  )
  let mut calls = 0
  let result = integrator.call(
    x => {
      calls += 1
      x * x * x - 111.75
    },
    -7.0,
    10.0,
  )
  assert_eq(result, 0.0)
  assert_eq(calls, 20)
  assert_eq(integrator.number_of_evaluations(), 20)
}
