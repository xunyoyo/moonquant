///|
test "PathPricer defaults its result type to Double" {
  let pricer : PathPricer[Double] = PathPricer::new(fn(path) { path + 1.0 })
  assert_eq(pricer.call(41.0), 42.0)
}
