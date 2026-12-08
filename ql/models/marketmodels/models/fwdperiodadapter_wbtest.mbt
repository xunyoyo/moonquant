///|
fn period_test_model(
  steps : ArrayView[Double],
) -> &@marketmodels.MarketModel raise @base.QlError {
  let rate_times = [0.5, 1.0, 1.5, 2.0, 2.5]
  let evolution = @marketmodels.EvolutionDescription::new(
    rate_times,
    evolution_times=steps,
  )
  let correlation = @correlations.ExponentialForwardCorrelation::new(rate_times)
  FlatVol::new(
    [0.2, 0.2, 0.2, 0.2],
    correlation,
    evolution,
    4,
    [0.03, 0.03, 0.03, 0.03],
    [0.01, 0.01, 0.01, 0.01],
  )
}

///|
test "FwdPeriodAdapter accumulates default displacements across periods" {
  let source = period_test_model([])
  let adapter = FwdPeriodAdapter::new(source, 2, 0, [])
  let explicit = FwdPeriodAdapter::new(source, 2, 0, [0.01, 0.02])
  assert_eq(@marketmodels.MarketModel::displacements(adapter), [0.01, 0.02])
  assert_true(
    @marketmodels.MarketModel::pseudo_root(adapter, 0) ==
    @marketmodels.MarketModel::pseudo_root(explicit, 0),
  )
  let output = @marketmodels.MarketModel::evolution(adapter)
  output.rate_times[0] = 0.25
  assert_eq(@marketmodels.MarketModel::evolution(adapter).rate_times(), [
    0.5, 1.5, 2.5,
  ])
}

///|
test "FwdPeriodAdapter has zero pseudo-roots when truncation removes every step" {
  let source = period_test_model([2.0])
  let adapter : &@marketmodels.MarketModel = FwdPeriodAdapter::new(
    source,
    2,
    0,
    [],
  )
  assert_eq(adapter.number_of_steps(), 0)
  assert_eq(adapter.evolution().evolution_times(), [0.5, 1.5])
  let result = Ok(adapter.pseudo_root(0)) catch { error => Err(error) }
  assert_true(result is Err(@base.Requirement(_)))
}
