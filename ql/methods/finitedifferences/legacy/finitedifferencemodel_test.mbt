///|
priv struct RateEvolver {
  mut rate : Double
  mut dt : Double
  history : Array[Double]
}

///|
test "evolver snapshots isolate mutable fields for both constructors" {
  for from_operator in [false, true] {
    let project = fn(e : RateEvolver) {
      RateEvolver::{ rate: e.rate, dt: e.dt, history: e.history.copy(), }
    }
    let set_step : (RateEvolver, Double) -> RateEvolver raise = (e, dt) => {
      e.dt = dt
      e
    }
    let step : (RateEvolver, Ref[Double], Double) -> RateEvolver raise = (
      e,
      state,
      _,
    ) => {
      state.val = state.val - e.rate * e.dt
      e.history.push(state.val)
      e
    }
    let model = if from_operator {
      @legacy.FiniteDifferenceModel::from_operator(
        1.0,
        [],
        fn(rate, history) { { rate, dt: 0.0, history, } },
        project,
        set_step,
        step,
      )
    } else {
      @legacy.FiniteDifferenceModel::new(
        { rate: 1.0, dt: 0.0, history: [], },
        project,
        set_step,
        step,
      )
    }
    let old_view = model.evolver()
    old_view.rate = 5.0
    old_view.history.push(99.0)
    let state = Ref(10.0)
    model.rollback(state, 1.0, 0.0, 1)
    assert_eq(state.val, 9.0)
    let view = model.evolver()
    assert_eq(view.rate, 1.0)
    assert_eq(view.dt, 1.0)
    assert_eq(view.history, [9.0])
    assert_eq(old_view.history, [99.0])
  }
}

///|
priv suberror RollbackFailure {
  At(Double)
}

///|
type PairState = (Double, Double)

///|
fn doubling_model(
  stops : Array[Double],
) -> @legacy.FiniteDifferenceModel[Double, PairState, Double] {
  @legacy.FiniteDifferenceModel::new(
    0.0,
    dt => dt,
    (_old, dt) => dt,
    fn(dt, state, _) {
      let (x, y) = state.val
      state.val = (2.0 * x, 2.0 * y)
      dt
    },
    stopping_times=stops,
  )
}

///|
test "throwing conditions retain tuple updates at each rollback point" {
  let cases : Array[(Array[Double], Int32, Double, PairState)] = [
    ([], 2, 0.5, (2.0, 4.0)),
    ([1.0], 1, 1.0, (1.0, 2.0)),
    ([0.75], 1, 0.75, (2.0, 4.0)),
    ([0.75], 1, 0.0, (4.0, 8.0)),
  ]
  for (stops, steps, target, expected) in cases {
    for update_first in [false, true] {
      let state = Ref((1.0, 2.0))
      let outcome = Ok(
        doubling_model(stops).rollback(state, 1.0, 0.0, steps, condition=(s, t) => {
          if t == target {
            if update_first {
              let (x, y) = s.val
              s.val = (y, x)
            }
            raise At(t)
          }
        }),
      ) catch {
        e => Err(e)
      }
      guard outcome is Err(At(t)) else { fail("expected condition failure") }
      assert_eq(t, target)
      let (x, y) = expected
      assert_eq(state.val, if update_first { (y, x) } else { expected })
    }
  }
}

///|
test "both rollback entries retain earlier updates when a later evolver call fails" {
  for with_boundaries in [false, true] {
    for fail_on_reset in [false, true] {
      let steps_done = Ref(0)
      let stops = if fail_on_reset { [0.5] } else { [] }
      let model = @legacy.FiniteDifferenceModel::new(
        0.0,
        dt => dt,
        (_, dt) => {
          if fail_on_reset && steps_done.val == 1 {
            raise At(dt)
          }
          dt
        },
        (dt, state : Ref[PairState], now) => {
          if steps_done.val == 1 {
            raise At(now)
          }
          steps_done.val += 1
          let (x, y) = state.val
          state.val = (2.0 * x, 2.0 * y)
          dt
        },
        stopping_times=stops,
      )
      let state = Ref((1.0, 2.0))
      let outcome = Ok(
        if with_boundaries {
          model.rollback_with_boundaries(state, 1.0, 0.0, 2, (), (_, _, _) => ())
        } else {
          model.rollback(state, 1.0, 0.0, 2)
        },
      ) catch {
        e => Err(e)
      }
      guard outcome is Err(At(t)) else { fail("expected evolver failure") }
      assert_eq(t, 0.5)
      assert_eq(steps_done.val, 1)
      assert_eq(state.val, (2.0, 4.0))
    }
  }
}

///|
test "boundary and condition writes remain visible in callback order" {
  for fail_in_boundary in [false, true] {
    let state = Ref((1.0, 2.0))
    let outcome = Ok(
      doubling_model([]).rollback_with_boundaries(
        state,
        1.0,
        0.0,
        1,
        3.0,
        (b, s, t) => {
          let (x, y) = s.val
          s.val = (x + b, y + b)
          if fail_in_boundary {
            raise At(t)
          }
        },
        condition=(s, t) => {
          let (x, y) = s.val
          s.val = (y, x)
          raise At(t)
        },
      ),
    ) catch {
      e => Err(e)
    }
    guard outcome is Err(At(t)) else { fail("expected callback failure") }
    assert_eq(t, 0.0)
    assert_eq(state.val, if fail_in_boundary { (5.0, 7.0) } else { (7.0, 5.0) })
  }
}

///|
test "rollback visits unique stops in order and restores the nominal step" {
  let stops = [0.25, 1.0, 0.75, 0.25, 0.0]
  let model = doubling_model(stops)
  stops.clear()
  let times = []
  let state = Ref((1.0, 2.0))
  model.rollback(state, 1.0, 0.0, 1, condition=(s, t) => {
    times.push(t)
    let (x, y) = s.val
    s.val = (x + 1.0, y)
  })
  assert_eq(times, [1.0, 0.75, 0.25, 0.0])
  assert_eq(state.val, (23.0, 16.0))
  assert_eq(model.evolver(), 1.0)
}

///|
test "evolver projection returns an independent QlArray grid for both constructors" {
  for from_operator in [false, true] {
    let grid = @linear_algebra.QlArray::new(2, fill=1.0)
    let project = fn(e : (@linear_algebra.QlArray, Double)) {
      let (grid, _) = e
      grid.copy()
    }
    let set_step = fn(e : (@linear_algebra.QlArray, Double), dt : Double) {
      let (grid, _) = e
      (grid, dt)
    }
    let step = fn(
      e : (@linear_algebra.QlArray, Double),
      state : Ref[Double],
      _ : Double,
    ) {
      let (grid, dt) = e
      state.val = state.val - grid[0] * dt
      grid[1] = state.val
      e
    }
    let model = if from_operator {
      @legacy.FiniteDifferenceModel::from_operator(
        grid,
        (),
        fn(grid, _) { (grid, 0.0) },
        project,
        (e, dt) => set_step(e, dt),
        (e, state, time) => step(e, state, time),
      )
    } else {
      @legacy.FiniteDifferenceModel::new(
        (grid, 0.0),
        project,
        (e, dt) => set_step(e, dt),
        (e, state, time) => step(e, state, time),
      )
    }
    let snapshot = model.evolver()
    assert_eq(snapshot[0], 1.0)
    assert_eq(snapshot[1], 1.0)
    snapshot[0] = 5.0
    let state = Ref(10.0)
    model.rollback(state, 1.0, 0.0, 1)
    assert_eq(state.val, 9.0)
    let current = model.evolver()
    assert_eq(current[0], 1.0)
    assert_eq(current[1], 9.0)
    assert_eq(snapshot[0], 5.0)
    assert_eq(snapshot[1], 1.0)
  }
}

///|
test "step that replaces a value and then raises exposes its write" {
  let model = @legacy.FiniteDifferenceModel::new((), e => e, (e, _) => e, (
    _,
    s : Ref[PairState],
    t,
  ) => {
    s.val = (2.0, 4.0)
    raise At(t)
  })
  let state = Ref((1.0, 2.0))
  let outcome = Ok(model.rollback(state, 1.0, 0.0, 1)) catch { e => Err(e) }
  guard outcome is Err(At(t)) else { fail("expected step failure") }
  assert_eq(t, 1.0)
  assert_eq(state.val, (2.0, 4.0))
}
