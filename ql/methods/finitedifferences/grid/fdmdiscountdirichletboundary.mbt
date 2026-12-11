// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmdiscountdirichletboundary.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmdiscountdirichletboundary.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2019 Klaus Spanderen

///|
/// Dirichlet boundary condition discounted from a fixed maturity.
pub struct FdmDiscountDirichletBoundary {
  priv bc_ : FdmTimeDepDirichletBoundary
}

///|
pub fn FdmDiscountDirichletBoundary::new(
  mesher : &FdmMesher,
  risk_free_curve : &@yield.YieldTermStructure,
  maturity_time : Double,
  value_on_boundary : Double,
  direction : Int32,
  side : @legacy.Side,
) -> FdmDiscountDirichletBoundary raise @base.QlError {
  let boundary_value = fn(time : Double) raise {
    value_on_boundary *
    risk_free_curve.discount_time(maturity_time) /
    risk_free_curve.discount_time(time)
  }
  {
    bc_: FdmTimeDepDirichletBoundary::new(
      mesher, boundary_value, direction, side,
    ),
  }
}

///|
pub fn FdmDiscountDirichletBoundary::set_time(
  self : FdmDiscountDirichletBoundary,
  time : Double,
) -> Unit raise {
  self.bc_.set_time(time)
}

///|
pub fn FdmDiscountDirichletBoundary::apply_before_applying(
  self : FdmDiscountDirichletBoundary,
  operator : &FdmLinearOp,
) -> Unit {
  self.bc_.apply_before_applying(operator)
}

///|
pub fn FdmDiscountDirichletBoundary::apply_before_solving(
  self : FdmDiscountDirichletBoundary,
  operator : &FdmLinearOp,
  rhs : @linear_algebra.QlArray,
) -> Unit {
  self.bc_.apply_before_solving(operator, rhs)
}

///|
pub fn FdmDiscountDirichletBoundary::apply_after_applying(
  self : FdmDiscountDirichletBoundary,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  self.bc_.apply_after_applying(values)
}

///|
pub fn FdmDiscountDirichletBoundary::apply_after_solving(
  self : FdmDiscountDirichletBoundary,
  values : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  self.bc_.apply_after_solving(values)
}

///|
pub impl FdmBoundaryCondition for FdmDiscountDirichletBoundary with fn apply_before_applying(
  self,
  operator,
) {
  self.apply_before_applying(operator)
}

///|
pub impl FdmBoundaryCondition for FdmDiscountDirichletBoundary with fn apply_after_applying(
  self,
  values,
) {
  self.apply_after_applying(values)
}

///|
pub impl FdmBoundaryCondition for FdmDiscountDirichletBoundary with fn apply_before_solving(
  self,
  operator,
  rhs,
) {
  self.apply_before_solving(operator, rhs)
}

///|
pub impl FdmBoundaryCondition for FdmDiscountDirichletBoundary with fn apply_after_solving(
  self,
  values,
) {
  self.apply_after_solving(values)
}

///|
pub impl FdmBoundaryCondition for FdmDiscountDirichletBoundary with fn set_time(
  self,
  time,
) {
  self.set_time(time)
}
