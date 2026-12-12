// Ported from QuantLib v1.44 ql/math/optimization/projectedcostfunction.hpp.
// Ported from QuantLib v1.44 ql/math/optimization/projectedcostfunction.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2013 Peter Caspers

///|
/// Cost function adapter which evaluates free parameters in the full space.
pub struct ProjectedCostFunction {
  priv cost_function : &CostFunction
  priv projection : ProjectionBase
}

///|
pub fn ProjectedCostFunction::new(
  cost_function : &CostFunction,
  parameter_values : @linear_algebra.QlArray,
  fix_parameters : ArrayView[Bool],
) -> ProjectedCostFunction raise @base.QlError {
  ProjectedCostFunction::{
    cost_function,
    projection: ProjectionBase::new(parameter_values, fix_parameters~),
  }
}

///|
pub fn ProjectedCostFunction::with_projection(
  cost_function : &CostFunction,
  projection : &Projection,
) -> ProjectedCostFunction raise @base.QlError {
  let base = projection.base()
  let copied = ProjectionBase::new(
    base.fixed_parameters(),
    fix_parameters=base.fix_parameters().exact_view(),
  )
  ProjectedCostFunction::{ cost_function, projection: copied, }
}

///|
pub fn ProjectedCostFunction::value(
  self : ProjectedCostFunction,
  free_parameters : @linear_algebra.QlArray,
) -> Double raise {
  self.projection.map_free_parameters(free_parameters)
  self.cost_function.value(self.projection.actual_parameters())
}

///|
pub fn ProjectedCostFunction::values(
  self : ProjectedCostFunction,
  free_parameters : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  self.projection.map_free_parameters(free_parameters)
  self.cost_function.values(self.projection.actual_parameters()).copy()
}

///|
pub impl CostFunction for ProjectedCostFunction with fn value(
  self,
  free_parameters,
) {
  self.value(free_parameters)
}

///|
pub impl CostFunction for ProjectedCostFunction with fn values(
  self,
  free_parameters,
) {
  self.values(free_parameters)
}

///|
pub impl Projection for ProjectedCostFunction with fn base(self) {
  self.projection
}
