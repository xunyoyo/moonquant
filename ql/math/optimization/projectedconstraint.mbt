// Ported from QuantLib v1.44 ql/math/optimization/projectedconstraint.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Peter Caspers

///|
/// Constraint adapter which applies a projection before each constraint query.
pub struct ProjectedConstraint(Unit)

///|
pub fn ProjectedConstraint::new(
  constraint : Constraint,
  parameter_values : @linear_algebra.QlArray,
  fix_parameters : ArrayView[Bool],
) -> Constraint raise @base.QlError {
  let projection = ProjectionBase::new(parameter_values, fix_parameters~)
  ProjectedConstraint::with_projection(constraint, projection)
}

///|
pub fn ProjectedConstraint::with_projection(
  constraint : Constraint,
  projection : &Projection,
) -> Constraint raise @base.QlError {
  let base = projection.base()
  let copied_projection = ProjectionBase::new(
    base.fixed_parameters(),
    fix_parameters=base.fix_parameters().exact_view(),
  )
  Constraint::new(implementation=ProjectedConstraintImpl::{
    constraint,
    projection: copied_projection,
  })
}

///|
priv struct ProjectedConstraintImpl {
  constraint : Constraint
  projection : ProjectionBase
}

///|
impl ConstraintImpl for ProjectedConstraintImpl with fn is_satisfied(
  self,
  params,
) {
  self.constraint.test_parameters(Projection::include(self.projection, params))
}

///|
impl ConstraintImpl for ProjectedConstraintImpl with fn upper_bound(
  self,
  params,
) {
  let actual = Projection::include(self.projection, params)
  let bound = self.constraint.upper_bound(actual)
  Projection::project(self.projection, bound)
}

///|
impl ConstraintImpl for ProjectedConstraintImpl with fn lower_bound(
  self,
  params,
) {
  let actual = Projection::include(self.projection, params)
  let bound = self.constraint.lower_bound(actual)
  Projection::project(self.projection, bound)
}
