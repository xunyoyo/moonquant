// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmtimedepdirichletboundary.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmtimedepdirichletboundary.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Peter Caspers

///|
/// Time-dependent Dirichlet boundary condition for an FDM operator.
pub struct FdmTimeDepDirichletBoundary {
  priv indices_ : Array[Int32]
  priv scalar_value_on_boundary_ : ((Double) -> Double raise)?
  priv values_on_boundary_ : ((Double) -> @linear_algebra.QlArray raise)?
  priv mut values_ : @linear_algebra.QlArray
}

///|
/// Constructs a boundary condition whose callback returns one value for all boundary points.
pub fn FdmTimeDepDirichletBoundary::new(
  mesher : &FdmMesher,
  value_on_boundary : (Double) -> Double raise,
  direction : Int32,
  side : @legacy.Side,
) -> FdmTimeDepDirichletBoundary raise @base.QlError {
  let indices = FdmIndicesOnBoundary::new(mesher.layout(), direction, side).get_indices()
  {
    indices_: indices,
    scalar_value_on_boundary_: Some(value_on_boundary),
    values_on_boundary_: None,
    values_: @linear_algebra.QlArray::new(indices.length()),
  }
}

///|
/// Constructs a boundary condition whose callback returns one value per boundary point.
pub fn FdmTimeDepDirichletBoundary::with_values(
  mesher : &FdmMesher,
  values_on_boundary : (Double) -> @linear_algebra.QlArray raise,
  direction : Int32,
  side : @legacy.Side,
) -> FdmTimeDepDirichletBoundary raise @base.QlError {
  let indices = FdmIndicesOnBoundary::new(mesher.layout(), direction, side).get_indices()
  {
    indices_: indices,
    scalar_value_on_boundary_: None,
    values_on_boundary_: Some(values_on_boundary),
    values_: @linear_algebra.QlArray::new(indices.length()),
  }
}

///|
pub fn FdmTimeDepDirichletBoundary::set_time(
  self : FdmTimeDepDirichletBoundary,
  time : Double,
) -> Unit raise {
  match self.scalar_value_on_boundary_ {
    Some(value_on_boundary) => {
      let value = value_on_boundary(time)
      for i in 0..<self.values_.length() {
        self.values_[i] = value
      }
    }
    None =>
      match self.values_on_boundary_ {
        Some(values_on_boundary) =>
          self.values_ = values_on_boundary(time).copy()
        None => @base.ql_fail("no boundary values defined")
      }
  }
}

///|
pub fn FdmTimeDepDirichletBoundary::apply_before_applying(
  _self : FdmTimeDepDirichletBoundary,
  _operator : &FdmLinearOp,
) -> Unit {
  ()
}

///|
pub fn FdmTimeDepDirichletBoundary::apply_before_solving(
  _self : FdmTimeDepDirichletBoundary,
  _operator : &FdmLinearOp,
  _rhs : @linear_algebra.QlArray,
) -> Unit {
  ()
}

///|
pub fn FdmTimeDepDirichletBoundary::apply_after_applying(
  self : FdmTimeDepDirichletBoundary,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(
    self.indices_.length() == self.values_.length(),
    "values on boundary size ({self.values_.length()}) does not match hypersurface size ({self.indices_.length()})",
  )
  for i in 0..<self.indices_.length() {
    values[self.indices_[i]] = self.values_[i]
  }
}

///|
pub fn FdmTimeDepDirichletBoundary::apply_after_solving(
  self : FdmTimeDepDirichletBoundary,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  self.apply_after_applying(values)
}

///|
pub impl FdmBoundaryCondition for FdmTimeDepDirichletBoundary with fn apply_before_applying(
  self,
  operator,
) {
  self.apply_before_applying(operator)
}

///|
pub impl FdmBoundaryCondition for FdmTimeDepDirichletBoundary with fn apply_after_applying(
  self,
  values,
) {
  self.apply_after_applying(values)
}

///|
pub impl FdmBoundaryCondition for FdmTimeDepDirichletBoundary with fn apply_before_solving(
  self,
  operator,
  rhs,
) {
  self.apply_before_solving(operator, rhs)
}

///|
pub impl FdmBoundaryCondition for FdmTimeDepDirichletBoundary with fn apply_after_solving(
  self,
  values,
) {
  self.apply_after_solving(values)
}

///|
pub impl FdmBoundaryCondition for FdmTimeDepDirichletBoundary with fn set_time(
  self,
  time,
) {
  self.set_time(time)
}
