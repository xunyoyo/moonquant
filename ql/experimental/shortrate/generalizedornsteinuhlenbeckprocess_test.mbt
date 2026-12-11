// Supplemental tests for the QuantLib v1.44 process formulas.

///|
test "time-dependent coefficients are sampled at the start of each step" {
  let process = @shortrate.GeneralizedOrnsteinUhlenbeckProcess::new(
    t => t / 2.0,
    t => t / 4.0,
    x0=0.25,
    level=0.5,
  )
  assert_eq(process.x0(), 0.25)
  assert_eq(process.level(), 0.5)
  assert_eq(process.speed(2.0), 1.0)
  assert_eq(process.volatility(2.0), 0.5)
  assert_eq(process.drift(2.0, 0.75), -0.25)
  assert_eq(process.diffusion(2.0, 0.75), 0.5)

  let view : &@processes.StochasticProcess1D = process
  let expected_mean = 0.6516326649281584
  let expected_variance = 0.07901506985356971
  let expected_std_deviation = expected_variance.sqrt()
  assert_eq(view.x0(), 0.25)
  @testkit.assert_close_fraction(
    process.expectation(2.0, 0.75, 0.5),
    expected_mean,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    view.variance(2.0, 0.75, 0.5),
    expected_variance,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    process.std_deviation(2.0, 0.75, 0.5),
    expected_std_deviation,
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    view.evolve(2.0, 0.75, 0.5, -0.5),
    expected_mean - 0.5 * expected_std_deviation,
    1.0e-14,
  )
}

///|
test "variance uses a signed speed threshold and samples both callbacks in order" {
  let evaluations : Array[(String, Double)] = []
  let process = @shortrate.GeneralizedOrnsteinUhlenbeckProcess::new(
    t => {
      evaluations.push(("speed", t))
      t
    },
    t => {
      evaluations.push(("volatility", t))
      -0.5
    },
  )
  assert_eq(process.x0(), 0.0)
  assert_eq(process.level(), 0.0)
  assert_true(evaluations.is_empty())
  assert_eq(process.variance(-1.0, 5.0, 2.0), 0.5)
  assert_eq(evaluations, [("speed", -1.0), ("volatility", -1.0)])

  let threshold = @base.QL_EPSILON.sqrt()
  // With a sufficiently long step, the formulas differ even near the threshold.
  let dt = 33554432.0
  assert_eq(process.variance(threshold / 2.0, 0.0, dt), 8388608.0)
  @testkit.assert_close_fraction(
    process.variance(threshold, 0.0, dt) / 8388608.0,
    0.6321205588285577,
    1.0e-14,
  )
}

///|
test "constructor validates initial data before the level" {
  let invalid_initial = Ok(
    @shortrate.GeneralizedOrnsteinUhlenbeckProcess::new(
      _ => 1.0,
      _ => 1.0,
      x0=-1.0,
      level=-1.0,
    ),
  ) catch {
    error => Err(error)
  }
  let invalid_level = Ok(
    @shortrate.GeneralizedOrnsteinUhlenbeckProcess::new(
      _ => 1.0,
      _ => 1.0,
      level=-1.0,
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    invalid_initial is Err(@base.Requirement("negative initial data given")),
  )
  assert_true(invalid_level is Err(@base.Requirement("negative level given")))
}

///|
test "variance propagates a failing speed callback before evaluating volatility" {
  let volatility_calls = Ref(0)
  let process = @shortrate.GeneralizedOrnsteinUhlenbeckProcess::new(
    _ => @base.ql_fail("unavailable speed"),
    _ => {
      volatility_calls.val += 1
      0.5
    },
  )
  let result = Ok(process.variance(1.0, 0.0, 0.0)) catch { error => Err(error) }
  assert_true(result is Err(@base.Failure("unavailable speed")))
  assert_eq(volatility_calls.val, 0)
}
