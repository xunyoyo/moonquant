///|
struct TwoRateModel {
  base : @marketmodels.MarketModelBase
  evolution : @marketmodels.EvolutionDescription
  roots : Array[@linear_algebra.Matrix]
}

///|
fn two_rate_model() -> TwoRateModel raise @base.QlError {
  {
    base: @marketmodels.MarketModelBase::new(),
    evolution: @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5]),
    roots: [
      @linear_algebra.Matrix::from_rows([[0.2], [0.3]]),
      @linear_algebra.Matrix::from_rows([[0.0], [0.4]]),
    ],
  }
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn base(self) {
  self.base
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn evolution(self) {
  self.evolution
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn initial_rates(_) {
  [0.04, 0.06]
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn displacements(_) {
  [0.01, 0.02]
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn number_of_rates(_) {
  2
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn number_of_factors(_) {
  1
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn number_of_steps(_) {
  2
}

///|
impl @marketmodels.MarketModel for TwoRateModel with fn pseudo_root(self, step) {
  self.roots[step]
}

///|
struct ScriptedBrownian {
  steps : Int32
  mut step : Int32
}

///|
impl @marketmodels.BrownianGenerator for ScriptedBrownian with fn number_of_factors(
  _,
) {
  1
}

///|
impl @marketmodels.BrownianGenerator for ScriptedBrownian with fn number_of_steps(
  self,
) {
  self.steps
}

///|
impl @marketmodels.BrownianGenerator for ScriptedBrownian with fn next_path(
  self,
) {
  self.step = 0
  0.75
}

///|
impl @marketmodels.BrownianGenerator for ScriptedBrownian with fn next_step(
  self,
  brownians,
) {
  @base.ql_require(self.step < self.steps, "fixture path exhausted")
  brownians[0] = if self.step == 0 { 0.5 } else { -0.25 }
  self.step += 1
  0.8
}

///|
struct ScriptedFactory {
  mut steps : Int32
}

///|
impl @marketmodels.BrownianGeneratorFactory for ScriptedFactory with fn create(
  self,
  factors,
  steps,
) {
  @base.ql_require(factors == 1, "unexpected factor count")
  self.steps = steps
  let generator : ScriptedBrownian = { steps, step: 0, }
  generator
}

///|
fn terminal_forward_drift(last_forward : Double) -> Double {
  -0.06 * 0.5 * (last_forward + 0.02) / (1.0 + 0.5 * last_forward)
}

///|
test "forward evolvers apply their own terminal drift on a weighted path" {
  let model = two_rate_model()
  let factory : ScriptedFactory = { steps: 0, }
  let euler = @evolvers.LogNormalFwdRateEuler::new(model, factory, [2, 2])
  let balland = @evolvers.LogNormalFwdRateBalland::new(model, factory, [2, 2])
  let iballand = @evolvers.LogNormalFwdRateiBalland::new(model, factory, [2, 2])
  let ipc = @evolvers.LogNormalFwdRateIpc::new(model, factory, [2, 2])
  euler.set_forwards([0.04, 0.06])
  balland.set_forwards([0.04, 0.06])
  iballand.set_forwards([0.04, 0.06])
  ipc.set_forwards([0.04, 0.06])
  let last_forward = 0.08 * @math.exp(0.3 * 0.5 - 0.5 * 0.3 * 0.3) - 0.02
  let drift_initial = terminal_forward_drift(0.06)
  let drift_blended = terminal_forward_drift((0.06 * last_forward).sqrt())
  let drift_ipc = (drift_initial + terminal_forward_drift(last_forward)) / 2.0
  let cases : Array[(&@marketmodels.MarketModelEvolver, Double)] = [
    (euler, drift_initial),
    (balland, drift_blended),
    (iballand, drift_blended),
    (ipc, drift_ipc),
  ]
  for pair in cases {
    let (evolver, drift) = pair
    assert_eq(evolver.current_step(), 0)
    assert_eq(evolver.start_new_path(), 0.75)
    assert_eq(evolver.advance_step(), 0.8)
    assert_eq(evolver.current_step(), 1)
    let state = evolver.current_state()
    let first_forward = 0.05 * @math.exp(drift + 0.2 * 0.5 - 0.5 * 0.2 * 0.2) -
      0.01
    @testkit.assert_close_fraction(
      state.forward_rate(0),
      first_forward,
      1.0e-12,
    )
    @testkit.assert_close_fraction(state.forward_rate(1), last_forward, 1.0e-12)

    assert_eq(evolver.advance_step(), 0.8)
    assert_eq(evolver.current_step(), 2)
    let state = evolver.current_state()
    let second_forward = (last_forward + 0.02) *
      @math.exp(0.4 * -0.25 - 0.5 * 0.4 * 0.4) -
      0.02
    @testkit.assert_close_fraction(
      state.forward_rate(0),
      first_forward,
      1.0e-12,
    )
    @testkit.assert_close_fraction(
      state.forward_rate(1),
      second_forward,
      1.0e-12,
    )

    assert_eq(evolver.start_new_path(), 0.75)
    assert_eq(evolver.advance_step(), 0.8)
    @testkit.assert_close_fraction(
      evolver.current_state().forward_rate(0),
      first_forward,
      1.0e-12,
    )
  }
  let snapshot = euler.brownians_this_step()
  assert_eq(snapshot, [0.5])
  snapshot[0] = 9.0
  assert_eq(euler.brownians_this_step(), [0.5])
}

///|
test "Euler uses the replacement state at a nonzero initial step" {
  let model = two_rate_model()
  let factory : ScriptedFactory = { steps: 0, }
  let numeraires = [2, 2]
  let evolver = @evolvers.LogNormalFwdRateEuler::new(
    model,
    factory,
    numeraires,
    initial_step=1,
  )
  assert_eq(factory.steps, 1)
  numeraires[1] = 1
  let snapshot = evolver.numeraires()
  assert_eq(snapshot, [2, 2])
  snapshot[1] = 1
  assert_eq(evolver.numeraires(), [2, 2])
  let initial = @curvestates.LMMCurveState::new(model.evolution.rate_times())
  initial.set_on_forward_rates([0.04, 0.1])
  evolver.set_initial_state(initial)
  assert_eq(evolver.start_new_path(), 0.75)
  assert_eq(evolver.current_step(), 1)
  assert_eq(evolver.advance_step(), 0.8)
  let expected = 0.12 * @math.exp(0.4 * 0.5 - 0.5 * 0.4 * 0.4) - 0.02
  @testkit.assert_close_fraction(
    evolver.current_state().forward_rate(1),
    expected,
    1.0e-12,
  )
}

///|
test "iterative terminal-measure evolvers reject a compatible nonterminal numeraire" {
  let model = two_rate_model()
  let factory : ScriptedFactory = { steps: 0, }
  for
    outcome in [
      try
        Ok(@evolvers.LogNormalFwdRateiBalland::new(model, factory, [1, 2]))
      catch {
        error => Err(error)
      } noraise {
        _ => Ok(())
      },
      try Ok(@evolvers.LogNormalFwdRateIpc::new(model, factory, [1, 2])) catch {
        error => Err(error)
      } noraise {
        _ => Ok(())
      },
    ] {
    match outcome {
      Err(@base.QlError::Requirement(message)) =>
        assert_true(message.has_prefix("terminal measure required"))
      _ => fail("expected terminal-measure requirement")
    }
  }
  assert_eq(factory.steps, 0)
}
