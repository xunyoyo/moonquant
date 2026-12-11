// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmdirichletboundary.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmdirichletboundary.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Dirichlet boundary condition for a multidimensional FDM operator.
pub struct FdmDirichletBoundary {
  priv side_ : @legacy.Side
  priv value_on_boundary_ : Double
  priv indices_ : Array[Int32]
  priv x_extreme_ : Double
}

///|
pub fn FdmDirichletBoundary::new(
  mesher : &FdmMesher,
  value_on_boundary : Double,
  direction : Int32,
  side : @legacy.Side,
) -> FdmDirichletBoundary raise @base.QlError {
  match side {
    @legacy.Lower | @legacy.Upper => ()
    @legacy.None => @base.ql_fail("internal error")
  }
  let indices = FdmIndicesOnBoundary::new(mesher.layout(), direction, side).get_indices()
  let locations = mesher.locations(direction)
  let dimensions = mesher.layout().dim()
  let x_extreme = match side {
    @legacy.Lower => locations[0]
    @legacy.Upper => locations[dimensions[direction] - 1]
    @legacy.None => @base.ql_fail("internal error")
  }
  {
    side_: side,
    value_on_boundary_: value_on_boundary,
    indices_: indices,
    x_extreme_: x_extreme,
  }
}

///|
pub fn FdmDirichletBoundary::apply_before_applying(
  _self : FdmDirichletBoundary,
  _operator : &FdmLinearOp,
) -> Unit {
  ()
}

///|
pub fn FdmDirichletBoundary::apply_before_solving(
  _self : FdmDirichletBoundary,
  _operator : &FdmLinearOp,
  _rhs : @linear_algebra.QlArray,
) -> Unit {
  ()
}

///|
pub fn FdmDirichletBoundary::apply_after_applying(
  self : FdmDirichletBoundary,
  values : @linear_algebra.QlArray,
) -> Unit {
  for index in self.indices_ {
    values[index] = self.value_on_boundary_
  }
}

///|
pub fn FdmDirichletBoundary::apply_after_solving(
  self : FdmDirichletBoundary,
  values : @linear_algebra.QlArray,
) -> Unit {
  self.apply_after_applying(values)
}

///|
pub fn FdmDirichletBoundary::set_time(
  _self : FdmDirichletBoundary,
  _time : Double,
) -> Unit {
  ()
}

///|
/// Replaces a scalar value outside the selected boundary extreme.
pub fn FdmDirichletBoundary::apply_after_applying_value(
  self : FdmDirichletBoundary,
  x : Double,
  value : Double,
) -> Double {
  let outside = match self.side_ {
    @legacy.Lower => x < self.x_extreme_
    @legacy.Upper => x > self.x_extreme_
    @legacy.None => false
  }
  if outside {
    self.value_on_boundary_
  } else {
    value
  }
}

///|
pub impl FdmBoundaryCondition for FdmDirichletBoundary with fn apply_before_applying(
  self,
  operator,
) {
  self.apply_before_applying(operator)
}

///|
pub impl FdmBoundaryCondition for FdmDirichletBoundary with fn apply_before_solving(
  self,
  operator,
  rhs,
) {
  self.apply_before_solving(operator, rhs)
}

///|
pub impl FdmBoundaryCondition for FdmDirichletBoundary with fn apply_after_applying(
  self,
  values,
) {
  self.apply_after_applying(values)
}

///|
pub impl FdmBoundaryCondition for FdmDirichletBoundary with fn apply_after_solving(
  self,
  values,
) {
  self.apply_after_solving(values)
}

///|
pub impl FdmBoundaryCondition for FdmDirichletBoundary with fn set_time(
  self,
  time,
) {
  self.set_time(time)
}

///|
pub impl FdmBoundaryCondition for FdmDirichletBoundary with fn as_fdm_dirichlet_boundary(
  self,
) {
  Some(self)
}

///|
test "FDM boundary conversion distinguishes constant and time-dependent Dirichlet conditions" {
  let mesher = UniformGridMesher::new(FdmLinearOpLayout::new([3]), [(0.0, 2.0)])
  let constant : &FdmBoundaryCondition = FdmDirichletBoundary::new(
    mesher,
    7.0,
    0,
    @legacy.Lower,
  )
  let time_dependent : &FdmBoundaryCondition = FdmTimeDepDirichletBoundary::new(
    mesher,
    t => t,
    0,
    @legacy.Lower,
  )
  assert_true(time_dependent.as_fdm_dirichlet_boundary() is None)
  guard constant.as_fdm_dirichlet_boundary() is Some(dirichlet) else {
    fail("expected a constant Dirichlet boundary")
  }
  assert_eq(dirichlet.apply_after_applying_value(-0.5, 3.0), 7.0)
  assert_eq(dirichlet.apply_after_applying_value(0.0, 3.0), 3.0)
}
