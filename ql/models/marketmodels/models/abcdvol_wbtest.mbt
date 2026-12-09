///|
test "AbcdVol integrates across correlation boundaries and fixing times" {
  let rate_times = [1.0, 2.0, 3.0]
  let evolution = @marketmodels.EvolutionDescription::new(rate_times, evolution_times=[
    0.75, 1.5, 2.0,
  ])
  let corr : &@marketmodels.PiecewiseConstantCorrelation = @correlations.ExponentialForwardCorrelation::new(
    rate_times,
    gamma=0.5,
    times=[0.25, 0.75, 1.0, 1.5, 2.0],
  )
  let model : &@marketmodels.MarketModel = AbcdVol::new(
    0.0,
    0.0,
    1.0,
    0.25,
    [1.0, 2.0],
    corr,
    evolution,
    2,
    [0.03, 0.04],
    [0.01, 0.02],
  )
  let cross_scale = 0.25 * 0.5
  let expected_cross = [
    cross_scale *
    (0.25 * corr.correlation(0)[(0, 1)] + 0.5 * corr.correlation(1)[(0, 1)]),
    cross_scale * 0.25 * corr.correlation(2)[(0, 1)],
    0.0,
  ]
  let expected_first_variance = [0.75 * 0.0625, 0.25 * 0.0625, 0.0]
  let expected_second_variance = [0.75 * 0.25, 0.75 * 0.25, 0.5 * 0.25]
  assert_eq(model.number_of_steps(), 3)
  for step in 0..<model.number_of_steps() {
    let root = model.pseudo_root(step)
    assert_eq(root.rows(), 2)
    assert_eq(root.columns(), 2)
    let covariance = model.covariance(step)
    assert_true(
      (covariance[(0, 0)] - expected_first_variance[step]).abs() < 1.0e-14,
    )
    assert_true((covariance[(0, 1)] - expected_cross[step]).abs() < 1.0e-14)
    assert_true(
      (covariance[(1, 1)] - expected_second_variance[step]).abs() < 1.0e-14,
    )
  }
}
