// Ported from QuantLib v1.44 ql/methods/finitedifferences/boundarycondition.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
suberror MissingBoundaryFixing {
  MissingBoundaryFixing(Double)
}

///|
struct TimeDependentBoundary(Unit)

///|
impl @legacy.BoundaryCondition for TimeDependentBoundary with fn apply_before_applying(
  _,
  _,
) {
  ()
}

///|
impl @legacy.BoundaryCondition for TimeDependentBoundary with fn apply_after_applying(
  _,
  _,
) {
  ()
}

///|
impl @legacy.BoundaryCondition for TimeDependentBoundary with fn apply_before_solving(
  _,
  _,
  _,
) {
  ()
}

///|
impl @legacy.BoundaryCondition for TimeDependentBoundary with fn apply_after_solving(
  _,
  _,
) {
  ()
}

///|
impl @legacy.BoundaryCondition for TimeDependentBoundary with fn set_time(
  _,
  time,
) {
  raise MissingBoundaryFixing(time)
}

///|
test "boundarycondition::set_time propagates a custom fixing error" {
  let condition = TimeDependentBoundary(()) as &@legacy.BoundaryCondition
  let result = Ok(condition.set_time(0.5)) catch { error => Err(error) }
  guard result is Err(MissingBoundaryFixing(time)) else {
    fail("expected MissingBoundaryFixing from the boundary condition")
  }
  assert_eq(time, 0.5)
}
