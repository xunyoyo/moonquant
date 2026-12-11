///|
test "extended Ornstein-Uhlenbeck integrates a linear mean level" {
  let speed = 0.7
  let sigma = 0.3
  let x = 0.9
  let t = 0.4
  let dt = 0.8
  let level = fn(t) { 0.2 + 0.5 * t }
  let decay = @core_math.exp(-speed * dt)
  let midpoint_mean = x * decay + level(t + dt / 2.0) * (1.0 - decay)
  // The mean satisfies m' = speed * (level - m). For a linear level,
  // subtracting level - slope / speed leaves a homogeneous equation.
  let particular_start = level(t) - 0.5 / speed
  let exact_mean = level(t + dt) - 0.5 / speed + (x - particular_start) * decay
  let cases : Array[
    (@processes.ExtendedOrnsteinUhlenbeckDiscretization, Double),
  ] = [
    (MidPoint, midpoint_mean),
    (Trapezodial, exact_mean),
    (GaussLobatto, exact_mean),
  ]
  for entry in cases {
    let (scheme, expected_mean) = entry
    let process = @processes.ExtendedOrnsteinUhlenbeckProcess::new(
      speed,
      sigma,
      x,
      t => level(t),
      discretization=scheme,
      integration_accuracy=1.0e-10,
    )
    assert_eq(process.speed(), speed)
    assert_eq(process.volatility(), sigma)
    let erased : &@stochastic.StochasticProcess1D = process
    assert_eq(erased.x0(), x)
    assert_eq(erased.diffusion(t, x), sigma)
    @testkit.assert_golden(
      erased.drift(t, x),
      speed * (level(t) - x),
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      erased.expectation(t, x, dt),
      expected_mean,
      atol=1.0e-12,
      rtol=0.0,
    )
    let variance = sigma * sigma / (2.0 * speed) * (1.0 - decay * decay)
    @testkit.assert_golden(
      erased.variance(t, x, dt),
      variance,
      atol=1.0e-14,
      rtol=0.0,
    )
    @testkit.assert_golden(
      erased.std_deviation(t, x, dt),
      variance.sqrt(),
      atol=1.0e-14,
      rtol=0.0,
    )
  }
}
