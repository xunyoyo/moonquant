///|
fn upper_bound_test_strategy(
  initial : Int32,
) -> @montecarlo.ExerciseStrategy[&@marketmodels.CurveState] {
  let step = Ref(initial)
  @montecarlo.ExerciseStrategy::new(
    exercise_times=() => [0.5, 1.0],
    relevant_times=() => [0.5, 1.0],
    reset=() => step.val = 0,
    next_step=_ => step.val += 1,
    exercise=_ => step.val == 1,
    clone=() => upper_bound_test_strategy(step.val),
  )
}

///|
priv struct UpperBoundTestEvolver {
  state : &@marketmodels.CurveState
}

///|
impl @marketmodels.MarketModelEvolver for UpperBoundTestEvolver with fn numeraires(
  _,
) {
  [2, 2]
}

///|
impl @marketmodels.MarketModelEvolver for UpperBoundTestEvolver with fn start_new_path(
  _,
) {
  1.0
}

///|
impl @marketmodels.MarketModelEvolver for UpperBoundTestEvolver with fn advance_step(
  _,
) {
  1.0
}

///|
impl @marketmodels.MarketModelEvolver for UpperBoundTestEvolver with fn current_step(
  _,
) {
  0
}

///|
impl @marketmodels.MarketModelEvolver for UpperBoundTestEvolver with fn current_state(
  self,
) {
  self.state
}

///|
impl @marketmodels.MarketModelEvolver for UpperBoundTestEvolver with fn set_initial_state(
  _,
  _,
) {
  ()
}

///|
test "upper bound saves and exercises the hedge advanced by the composite" {
  let times = [0.5, 1.0, 1.5]
  let cs = @curvestates.LMMCurveState::new(times)
  cs.set_on_forward_rates([0.04, 0.05])
  let state : &@marketmodels.CurveState = cs
  let evolver = UpperBoundTestEvolver::{ state, }
  let swap = MultiStepSwap::new(times, [0.5, 0.5], [0.5, 0.5], [1.0, 1.5], 0.04)
  let rebate = @callability.NothingExerciseValue::new(times)
  let engine = UpperBoundEngine::new(
    evolver,
    [],
    swap,
    rebate,
    swap,
    rebate,
    upper_bound_test_strategy(0),
    0.95,
  )
  let item = @products.MarketModelComposite::item(engine.composite, 4)
  guard as_decorated_hedge(item) is Some(hedge) else {
    fail("composite item 4 must publish its DecoratedHedge")
  }
  assert_true(physical_equal(engine.callable_hedge, hedge))
  assert_true(as_decorated_hedge(swap) is None)
  assert_false(hedge.exercise(state))
  hedge.disable_callability()
  @marketmodels.MarketModelMultiProduct::reset(engine.composite)
  ignore(
    @marketmodels.MarketModelMultiProduct::next_time_step(
      engine.composite,
      state,
      engine.number_cash_flows_this_step,
      engine.cash_flows_generated,
    ),
  )
  engine.callable_hedge.save()
  assert_eq(engine.callable_hedge.last_saved_step, 1)
  assert_eq(engine.callable_hedge.saved_states[0].forward_rates(), [0.04, 0.05])
  assert_true(engine.callable_hedge.exercise(state))
  let replay = engine.callable_hedge.clone()
  replay.reset()
  guard as_decorated_hedge(replay) is Some(inner) else {
    fail("inner path hedge must retain its saved state")
  }
  assert_eq(inner.saved_states.length(), 1)
  assert_true(inner.exercise(state))
}
