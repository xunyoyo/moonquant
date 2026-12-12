// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmklugeextouop.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmklugeextouop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Composite finite-difference operator for correlated Kluge and extended OU processes.
pub struct FdmKlugeExtOUOp {
  priv mesher : &@grid.FdmMesher
  priv kluge : @experimental_processes.ExtOUWithJumpsProcess
  priv ext_ou : @experimental_processes.ExtendedOrnsteinUhlenbeckProcess
  priv r_ts : &@yield.YieldTermStructure
  priv bc_set : @grid.FdmBoundaryConditionSet
  priv kluge_op : FdmExtOUJumpOp
  priv ou_op : FdmExtendedOrnsteinUhlenbeckOp
  priv corr_map : @grid.NinePointLinearOp
}

///|
pub fn FdmKlugeExtOUOp::new(
  mesher : &@grid.FdmMesher,
  kluge_ou_process : @experimental_processes.KlugeExtOUProcess,
  r_ts : &@yield.YieldTermStructure,
  bc_set : @grid.FdmBoundaryConditionSet,
  integration_order : Int32,
) -> FdmKlugeExtOUOp raise @base.QlError {
  let kluge = kluge_ou_process.get_kluge_process()
  let ext_ou = kluge_ou_process.get_ext_ou_process()
  let kluge_op = FdmExtOUJumpOp::new(
    mesher, kluge, r_ts, bc_set, integration_order,
  )
  let zero_curve = @yield.FlatForward::with_rate(
    @curvebase.TermStructure::reference_date(r_ts),
    0.0,
    @curvebase.TermStructure::day_counter(r_ts),
  )
  let ou_op = FdmExtendedOrnsteinUhlenbeckOp::new(
    mesher,
    ext_ou,
    zero_curve,
    bc_set,
    direction=2,
  )
  let jump_ou = kluge.get_extended_ornstein_uhlenbeck_process()
  let correlation = kluge_ou_process.rho() *
    ext_ou.volatility() *
    jump_ou.volatility()
  let corr_map = @grid.SecondOrderMixedDerivativeOp::new(0, 2, mesher).mult(
    @linear_algebra.QlArray::new(mesher.layout().size(), fill=correlation),
  )
  {
    mesher,
    kluge,
    ext_ou,
    r_ts,
    bc_set: bc_set.copy(),
    kluge_op,
    ou_op,
    corr_map,
  }
}

///|
pub fn FdmKlugeExtOUOp::size(self : FdmKlugeExtOUOp) -> Int32 {
  self.mesher.layout().dim().length()
}

///|
pub fn FdmKlugeExtOUOp::set_time(
  self : FdmKlugeExtOUOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  self.ou_op.set_time(t1, t2)
  self.kluge_op.set_time(t1, t2)
}

///|
pub fn FdmKlugeExtOUOp::apply(
  self : FdmKlugeExtOUOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.ou_op.apply(r) + self.kluge_op.apply(r) + self.corr_map.apply(r)
}

///|
pub fn FdmKlugeExtOUOp::apply_mixed(
  self : FdmKlugeExtOUOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.corr_map.apply(r) + self.kluge_op.apply_mixed(r)
}

///|
pub fn FdmKlugeExtOUOp::apply_direction(
  self : FdmKlugeExtOUOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.kluge_op.apply_direction(direction, r) +
  self.ou_op.apply_direction(direction, r)
}

///|
pub fn FdmKlugeExtOUOp::solve_splitting(
  self : FdmKlugeExtOUOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 || direction == 1 {
    self.kluge_op.solve_splitting(direction, r, a)
  } else if direction == 2 {
    self.ou_op.solve_splitting(direction, r, a)
  } else {
    r.copy()
  }
}

///|
pub fn FdmKlugeExtOUOp::preconditioner(
  self : FdmKlugeExtOUOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.kluge_op.solve_splitting(0, r, dt)
}

///|
pub fn FdmKlugeExtOUOp::to_matrix_decomp(
  self : FdmKlugeExtOUOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  let kluge_decomp = self.kluge_op.to_matrix_decomp()
  let ou_decomp = self.ou_op.to_matrix_decomp()
  let correlation = self.corr_map.to_matrix()
  let jump_and_correlation = @linear_algebra.SparseMatrix::new(
    kluge_decomp[2].rows,
    kluge_decomp[2].columns,
  )
  for (row, column), value in kluge_decomp[2].values {
    jump_and_correlation.set(row, column, value)
  }
  for (row, column), value in correlation.values {
    let previous = jump_and_correlation.values.get((row, column)).unwrap_or(0.0)
    jump_and_correlation.set(row, column, previous + value)
  }
  [kluge_decomp[0], kluge_decomp[1], ou_decomp[0], jump_and_correlation]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmKlugeExtOUOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmKlugeExtOUOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmKlugeExtOUOp with fn apply_mixed(
  self,
  r,
) {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmKlugeExtOUOp with fn apply_direction(
  self,
  direction,
  r,
) {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmKlugeExtOUOp with fn solve_splitting(
  self,
  direction,
  r,
  a,
) {
  self.solve_splitting(direction, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmKlugeExtOUOp with fn preconditioner(
  self,
  r,
  dt,
) {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmKlugeExtOUOp with fn apply(self, r) {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmKlugeExtOUOp with fn to_matrix_decomp(self) {
  self.to_matrix_decomp()
}
