///|
test "FlatVolFactory creates a one-rate model through both entry points" {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    @time.Date::new(2025, 1, 1),
    0.03,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  let times = [0.25, 1.0]
  let vols = [0.2, 0.2]
  let factory = FlatVolFactory::new(0.5, 0.2, times, vols, handle, 0.0)
  times[0] = 0.75
  vols[0] = 0.9
  let evolution = @marketmodels.EvolutionDescription::new([0.5, 1.0])
  let direct = factory.create(evolution, 1)
  let erased : &@marketmodels.MarketModelFactory = factory
  let via_trait = erased.create(evolution, 1)
  for model in [direct, via_trait] {
    assert_eq(model.number_of_rates(), 1)
    assert_eq(model.number_of_steps(), 1)
    let root = model.pseudo_root(0)
    assert_eq(root.rows(), 1)
    assert_eq(root.columns(), 1)
    assert_true(
      (root[(0, 0)].abs() - 0.2 * (0.5 : Double).sqrt()).abs() < 1.0e-14,
    )
  }
  evolution.rate_times[0] = 0.4
  assert_eq(direct.evolution().rate_times(), [0.5, 1.0])
  let swap : &@marketmodels.MarketModel = FwdToCotSwapAdapter::new(direct)
  let forward : &@marketmodels.MarketModel = CotSwapToFwdAdapter::new(swap)
  for model in [direct, swap, forward] {
    let output = model.evolution()
    output.rate_times[0] = 0.3
    output.evolution_times[0] = 0.4
    assert_eq(model.evolution().rate_times(), [0.5, 1.0])
    assert_eq(model.evolution().evolution_times(), [0.5])
    let expected_root = model.pseudo_root(0)[(0, 0)]
    let root = model.pseudo_root(0)
    root[(0, 0)] = 99.0
    assert_eq(model.pseudo_root(0)[(0, 0)], expected_root)
    let rates = model.initial_rates()
    let expected_rate = rates[0]
    rates[0] = 99.0
    assert_eq(model.initial_rates()[0], expected_rate)
    let displacements = model.displacements()
    displacements[0] = 99.0
    assert_eq(model.displacements()[0], 0.0)
  }
}
