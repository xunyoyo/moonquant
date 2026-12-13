///|
fn test_slv_leverage(
  heston : @heston_hybrid.HestonProcess,
) -> @equityfx.LocalConstantVol raise {
  let curve = heston.risk_free_rate().get()
  @equityfx.LocalConstantVol::new(
    @curvebase.TermStructure::reference_date(curve),
    1.25,
    @curvebase.TermStructure::day_counter(curve),
  )
}

///|
test "Heston SLV delegates state and observes the Heston process" {
  let heston = test_heston_process(@heston_hybrid.BroadieKayaExactSchemeLobatto)
  let leverage = test_slv_leverage(heston)
  let slv = @heston_hybrid.HestonSLVProcess::new(heston, leverage)
  let process : &@processes.StochasticProcess = slv
  assert_eq(process.size(), 2)
  assert_eq(process.factors(), 2)
  assert_eq(slv.mixing_factor(), 1.0)
  assert_eq(slv.sigma(), heston.sigma())
  let node = @observe.Observable::node(slv)
  let revision = node.verify()
  @observe.Observable::node(leverage).touch()
  assert_eq(node.verify(), revision)
  heston.s0().link_to(Some(@quotes.SimpleQuote::new(Some(105.0))))
  assert_true(node.verify() > revision)
  let initial = process.initial_values()
  assert_eq(initial.at(0), 105.0)
  assert_eq(initial.at(1), heston.v0())
  let dx = @linear_algebra.QlArray::from_iter([0.1, 0.04].iter())
  let applied = process.apply(initial, dx)
  assert_eq(applied.at(0), 105.0 * @math.exp(0.1))
  assert_eq(applied.at(1), 0.08)
  let date = @time.Date::new(2026, 7, 1)
  assert_eq(
    process.time(date),
    @processes.StochasticProcess::time(heston, date),
  )
  let updated_revision = node.verify()
  process.update()
  assert_true(node.verify() > updated_revision)
}

///|
test "Heston SLV scales variance diffusion and floors equity diffusion" {
  let heston = test_heston_process(@heston_hybrid.QuadraticExponential)
  let process : &@processes.StochasticProcess = @heston_hybrid.HestonSLVProcess::new(
    heston,
    test_slv_leverage(heston),
    mixing_factor=0.75,
  )
  let state = @linear_algebra.QlArray::from_iter([100.0, 0.09].iter())
  let drift = process.drift(0.25, state)
  let diffusion = process.diffusion(0.25, state)
  let equity_vol = 0.3 * 1.25
  let variance_vol = 0.75 * 0.3 * 0.3
  assert_true(
    (drift.at(0) - (0.03 - 0.5 * equity_vol * equity_vol)).abs() < 1.0e-10,
  )
  assert_true((drift.at(1) - 2.0 * (0.04 - 0.09)).abs() < 1.0e-14)
  assert_eq(diffusion.at((0, 0)), equity_vol)
  assert_eq(diffusion.at((0, 1)), 0.0)
  assert_eq(diffusion.at((1, 0)), -0.7 * variance_vol)
  assert_eq(diffusion.at((1, 1)), (1.0 - 0.7 * 0.7).sqrt() * variance_vol)
  state.set(1, 0.0)
  let zero = process.diffusion(0.25, state)
  assert_eq(zero.at((0, 0)), 1.0e-8)
  assert_eq(zero.at((1, 0)), 0.0)
  assert_eq(zero.at((1, 1)), 0.0)
}

///|
test "Heston SLV evolves through both quadratic-exponential branches" {
  let heston = test_heston_process(@heston_hybrid.QuadraticExponential)
  let leverage = test_slv_leverage(heston)
  let state = @linear_algebra.QlArray::from_iter([100.0, 0.04].iter())
  // Reference values from the v1.44 formulas with a flat forward spread of 0.03.
  let cases = [
    (0.75, -0.2, 103.62205137048205, 0.03449902302757407),
    (3.0, 0.0, 106.02630648256014, 0.0),
    (3.0, 1.0, 94.40946590634812, 0.0923232998321017),
  ]
  for entry in cases {
    let (mixing_factor, variance_shock, spot, variance) = entry
    let process : &@processes.StochasticProcess = @heston_hybrid.HestonSLVProcess::new(
      heston,
      leverage,
      mixing_factor~,
    )
    let shocks = @linear_algebra.QlArray::from_iter(
      [0.1, variance_shock].iter(),
    )
    let evolved = process.evolve(0.25, state, 0.25, shocks)
    assert_true((evolved.at(0) - spot).abs() < 1.0e-10)
    assert_true((evolved.at(1) - variance).abs() < 1.0e-14)
  }
}
