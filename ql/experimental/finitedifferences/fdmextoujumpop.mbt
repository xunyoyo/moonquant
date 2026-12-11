// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextoujumpop.hpp.
// Ported from QuantLib v1.44 ql/experimental/finitedifferences/fdmextoujumpop.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Finite-difference operator for an extended OU process with positive jumps.
pub struct FdmExtOUJumpOp {
  priv mesher : &@grid.FdmMesher
  priv process : @experimental_processes.ExtOUWithJumpsProcess
  priv r_ts : &@yield.YieldTermStructure
  priv bc_set : @grid.FdmBoundaryConditionSet
  priv integration : @integrals.GaussLaguerreIntegration
  priv x : @linear_algebra.QlArray
  priv ou_op : FdmExtendedOrnsteinUhlenbeckOp
  priv dy_map : @grid.TripleBandLinearOp
  priv integro_part : @linear_algebra.SparseMatrix
}

///|
pub fn FdmExtOUJumpOp::new(
  mesher : &@grid.FdmMesher,
  process : @experimental_processes.ExtOUWithJumpsProcess,
  r_ts : &@yield.YieldTermStructure,
  bc_set : @grid.FdmBoundaryConditionSet,
  integration_order : Int32,
) -> FdmExtOUJumpOp raise @base.QlError {
  let layout = mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(dimensions.length() >= 2, "mesher must have two dimensions")
  let integration = @integrals.GaussLaguerreIntegration::new(integration_order)
  let x = mesher.locations(0)
  let ou_op = FdmExtendedOrnsteinUhlenbeckOp::new(
    mesher,
    process.get_extended_ornstein_uhlenbeck_process(),
    r_ts,
    bc_set,
  )
  let y_locations = mesher.locations(1)
  let dy_coefficients = y_locations.mul_scalar(-process.beta())
  let dy_map = @grid.FirstDerivativeOp::new(1, mesher).mult(dy_coefficients)
  let y_loc = Array::make(dimensions[1], 0.0)
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    y_loc[iter.coordinates()[1]] = mesher.location(iter, 1)
    iter.next()
  }
  let integration_nodes = @integrals.QuadratureRule::x(integration)
  let weights = @integrals.QuadratureRule::weights(integration)
  let jump_matrix = @linear_algebra.SparseMatrix::new(
    layout.size(),
    layout.size(),
  )
  let eta = process.eta()
  let lambda = process.jump_intensity()
  let iter = layout.begin()
  while iter != end {
    let diagonal = iter.index()
    let coordinates = iter.coordinates()
    let y = mesher.location(iter, 1)
    jump_matrix.set(diagonal, diagonal, -lambda)
    for i in 0..<integration_nodes.length() {
      let weight = @core_math.exp(-integration_nodes[i]) * weights[i]
      let shifted_y = y + integration_nodes[i] / eta
      let mut lower_index = 0
      if shifted_y > y_loc[y_loc.length() - 1] {
        lower_index = y_loc.length() - 2
      } else {
        let mut upper = 0
        while upper < y_loc.length() - 1 && y_loc[upper] <= shifted_y {
          upper = upper + 1
        }
        lower_index = upper - 1
      }
      @base.ql_require(
        lower_index >= 0 && lower_index + 1 < y_loc.length(),
        "jump interpolation point is outside the mesher",
      )
      let fraction = (shifted_y - y_loc[lower_index]) /
        (y_loc[lower_index + 1] - y_loc[lower_index])
      let lower_row = layout.neighbourhood(
        iter,
        1,
        lower_index - coordinates[1],
      )
      let upper_row = layout.neighbourhood(
        iter,
        1,
        lower_index + 1 - coordinates[1],
      )
      jump_matrix.set(
        diagonal,
        lower_row,
        jump_matrix.values.get((diagonal, lower_row)).unwrap_or(0.0) +
        weight * lambda * (1.0 - fraction),
      )
      jump_matrix.set(
        diagonal,
        upper_row,
        jump_matrix.values.get((diagonal, upper_row)).unwrap_or(0.0) +
        weight * lambda * fraction,
      )
    }
    iter.next()
  }
  {
    mesher,
    process,
    r_ts,
    bc_set: bc_set.copy(),
    integration,
    x,
    ou_op,
    dy_map,
    integro_part: jump_matrix,
  }
}

///|
pub fn FdmExtOUJumpOp::size(self : FdmExtOUJumpOp) -> Int32 {
  self.mesher.layout().dim().length()
}

///|
pub fn FdmExtOUJumpOp::set_time(
  self : FdmExtOUJumpOp,
  t1 : Double,
  t2 : Double,
) -> Unit raise @base.QlError {
  self.ou_op.set_time(t1, t2)
}

///|
pub fn FdmExtOUJumpOp::apply(
  self : FdmExtOUJumpOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.ou_op.apply(r) +
  self.dy_map.apply(r) +
  @linear_algebra.prod(self.integro_part, r)
}

///|
pub fn FdmExtOUJumpOp::apply_mixed(
  self : FdmExtOUJumpOp,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  @linear_algebra.prod(self.integro_part, r)
}

///|
pub fn FdmExtOUJumpOp::apply_direction(
  self : FdmExtOUJumpOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.ou_op.apply_direction(direction, r)
  } else if direction == 1 {
    self.dy_map.apply(r)
  } else {
    @linear_algebra.QlArray::new(r.length())
  }
}

///|
pub fn FdmExtOUJumpOp::solve_splitting(
  self : FdmExtOUJumpOp,
  direction : Int32,
  r : @linear_algebra.QlArray,
  a : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  if direction == 0 {
    self.ou_op.solve_splitting(direction, r, a)
  } else if direction == 1 {
    self.dy_map.solve_splitting(r, a, b=1.0)
  } else {
    r.copy()
  }
}

///|
pub fn FdmExtOUJumpOp::preconditioner(
  self : FdmExtOUJumpOp,
  r : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.ou_op.solve_splitting(0, r, dt)
}

///|
pub fn FdmExtOUJumpOp::to_matrix_decomp(
  self : FdmExtOUJumpOp,
) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError {
  @base.ql_require(
    self.bc_set.is_empty(),
    "boundary conditions are not supported",
  )
  [self.ou_op.to_matrix_decomp()[0], self.dy_map.to_matrix(), self.integro_part]
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtOUJumpOp with fn size(self) {
  self.size()
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtOUJumpOp with fn set_time(
  self,
  t1,
  t2,
) raise {
  self.set_time(t1, t2)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtOUJumpOp with fn apply_mixed(
  self,
  r,
) {
  self.apply_mixed(r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtOUJumpOp with fn apply_direction(
  self,
  direction,
  r,
) {
  self.apply_direction(direction, r)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtOUJumpOp with fn solve_splitting(
  self,
  direction,
  r,
  a,
) {
  self.solve_splitting(direction, r, a)
}

///|
pub impl @grid.FdmLinearOpComposite for FdmExtOUJumpOp with fn preconditioner(
  self,
  r,
  dt,
) {
  self.preconditioner(r, dt)
}

///|
pub impl @grid.FdmLinearOp for FdmExtOUJumpOp with fn apply(self, r) {
  self.apply(r)
}

///|
pub impl @grid.FdmLinearOp for FdmExtOUJumpOp with fn to_matrix_decomp(self) {
  self.to_matrix_decomp()
}
