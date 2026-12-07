// Ported from QuantLib v1.44 ql/methods/finitedifferences/finitedifferencemodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Generic finite-difference model holding an evolver, its read-only view,
/// and stopping times. Steps update the caller's state in place.
pub struct FiniteDifferenceModel[E, State, EvolverView] {
  priv mut evolver : E
  priv evolver_view : (E) -> EvolverView
  priv set_step : (E, @base.Time) -> E raise
  priv step : (E, Ref[State], @base.Time) -> E raise
  priv stopping_times : Array[@base.Time]
}

///|
/// Creates a model from an evolver and its step operations, sorting and
/// removing duplicate stopping times as the C++ constructors do.
/// The evolver_view projection must return a read-only view or an independent
/// copy of the evolver state (K0033).
pub fn[E, State, EvolverView] FiniteDifferenceModel::new(
  evolver : E,
  evolver_view : (E) -> EvolverView,
  set_step : (E, @base.Time) -> E raise,
  step : (E, Ref[State], @base.Time) -> E raise,
  stopping_times~ : Array[@base.Time] = [],
) -> FiniteDifferenceModel[E, State, EvolverView] {
  let sorted_times = stopping_times.copy()
  sorted_times.sort_by(fn(left, right) { left.compare(right) })
  let unique_times : Array[@base.Time] = []
  for time in sorted_times {
    if unique_times.is_empty() ||
      unique_times[unique_times.length() - 1] != time {
      unique_times.push(time)
    }
  }
  { evolver, evolver_view, set_step, step, stopping_times: unique_times, }
}

///|
/// Constructs an evolver from generic operator and boundary-condition types.
/// The evolver_view projection follows the same contract as new.
pub fn[E, Operator, Boundaries, State, EvolverView] FiniteDifferenceModel::from_operator(
  operator : Operator,
  bcs : Boundaries,
  make_evolver : (Operator, Boundaries) -> E raise,
  evolver_view : (E) -> EvolverView,
  set_step : (E, @base.Time) -> E raise,
  step : (E, Ref[State], @base.Time) -> E raise,
  stopping_times~ : Array[@base.Time] = [],
) -> FiniteDifferenceModel[E, State, EvolverView] raise {
  FiniteDifferenceModel::new(
    make_evolver(operator, bcs),
    evolver_view,
    set_step,
    step,
    stopping_times~,
  )
}

///|
/// K0033: return the caller-provided read-only view or independent copy of
/// the current evolver, as specified by the constructor's projection contract.
pub fn[E, State, EvolverView] FiniteDifferenceModel::evolver(
  self : FiniteDifferenceModel[E, State, EvolverView],
) -> EvolverView {
  (self.evolver_view)(self.evolver)
}

///|
/// Rolls the caller's state backward in place. Updates survive callback errors.
pub fn[E, State, EvolverView] FiniteDifferenceModel::rollback(
  self : FiniteDifferenceModel[E, State, EvolverView],
  values : Ref[State],
  from : @base.Time,
  to : @base.Time,
  steps : @base.Size,
  condition? : (Ref[State], @base.Time) -> Unit raise,
) -> Unit raise {
  self.rollback_impl(values, from, to, steps, condition)
}

///|
/// At each condition point the boundary callback runs before the condition.
pub fn[E, State, EvolverView, BoundarySet] FiniteDifferenceModel::rollback_with_boundaries(
  self : FiniteDifferenceModel[E, State, EvolverView],
  values : Ref[State],
  from : @base.Time,
  to : @base.Time,
  steps : @base.Size,
  boundary_conditions : BoundarySet,
  apply_boundaries : (BoundarySet, Ref[State], @base.Time) -> Unit raise,
  condition? : (Ref[State], @base.Time) -> Unit raise,
) -> Unit raise {
  self.rollback_impl(
    values,
    from,
    to,
    steps,
    Some((state, time) => {
      apply_boundaries(boundary_conditions, state, time)
      if condition is Some(apply) {
        apply(state, time)
      }
    }),
  )
}

///|
fn[E, State, EvolverView] FiniteDifferenceModel::rollback_impl(
  self : FiniteDifferenceModel[E, State, EvolverView],
  values : Ref[State],
  from : @base.Time,
  to : @base.Time,
  steps : @base.Size,
  condition : ((Ref[State], @base.Time) -> Unit raise)?,
) -> Unit raise {
  @base.ql_require(from >= to, "trying to roll back from \{from} to \{to}")

  let dt = (from - to) / steps.to_double()
  let mut time = from
  self.evolver = (self.set_step)(self.evolver, dt)

  fn apply_at(at : @base.Time) -> Unit raise {
    if condition is Some(apply) {
      apply(values, at)
    }
  }

  fn advance(now : @base.Time, next : @base.Time) -> Unit raise {
    self.evolver = (self.step)(self.evolver, values, now)
    apply_at(next)
  }

  if !self.stopping_times.is_empty() &&
    self.stopping_times[self.stopping_times.length() - 1] == from {
    apply_at(from)
  }

  for i in 0..<steps {
    let mut now = time
    let mut next = if i < steps - 1 { time - dt } else { to }
    if (to - next).abs() < @base.QL_EPSILON.sqrt() {
      next = to
    }

    let mut hit = false
    for j = self.stopping_times.length() - 1; j >= 0; j = j - 1 {
      let stopping_time = self.stopping_times[j]
      if next <= stopping_time && stopping_time < now {
        hit = true
        self.evolver = (self.set_step)(self.evolver, now - stopping_time)
        advance(now, stopping_time)
        now = stopping_time
      }
    }

    if hit {
      if now > next {
        self.evolver = (self.set_step)(self.evolver, now - next)
        advance(now, next)
      }
      self.evolver = (self.set_step)(self.evolver, dt)
    } else {
      advance(now, next)
    }
    time = time - dt
  }
}
