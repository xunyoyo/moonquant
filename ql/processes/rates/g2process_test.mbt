///|
test "G2 processes expose correlated two-factor dynamics" {
  let state = @linear_algebra.QlArray::from_iter([0.2, -0.1].iter())
  let process = G2Process::new(0.1, 0.01, 0.3, 0.02, 0.25)
  assert_eq(@processes.StochasticProcess::size(process), 2)
  assert_eq(process.x0(), 0.0)
  assert_eq(process.y0(), 0.0)
  let drift = @processes.StochasticProcess::drift(process, 0.5, state)
  assert_true((drift[0] + 0.02).abs() < 1.0e-14)
  assert_true((drift[1] - 0.03).abs() < 1.0e-14)
  let diffusion = @processes.StochasticProcess::diffusion(process, 0.5, state)
  assert_eq(diffusion[(0, 0)], 0.01)
  assert_eq(diffusion[(0, 1)], 0.0)
  assert_eq(diffusion[(1, 0)], 0.0025)
  assert_true(
    (diffusion[(1, 1)] - 0.02 * (1.0 - 0.25 * 0.25).sqrt()).abs() < 1.0e-15,
  )
  let forward = G2ForwardProcess::new(0.1, 0.01, 0.3, 0.02, 0.25)
  assert_eq(@processes.StochasticProcess::size(forward), 2)
  let expected = @processes.StochasticProcess::expectation(
    forward, 0.0, state, 0.0,
  )
  assert_eq(expected[0], state[0])
  assert_eq(expected[1], state[1])
}
