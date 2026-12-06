///|
test "Cmaes configuration accessor returns an independent snapshot" {
  let optimizer = @optimization.Cmaes::new()
  let configuration = optimizer.configuration().with_sigma(1.0)
  assert_eq(configuration.sigma, 1.0)
  assert_eq(optimizer.configuration().sigma, 0.3)
}
