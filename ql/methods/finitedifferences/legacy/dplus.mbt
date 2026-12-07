// Ported from QuantLib v1.44 ql/methods/finitedifferences/dplus.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Constructs the forward first-difference operator.
pub fn dplus(
  grid_points : Int32,
  h : Double,
) -> @tridiagonal.TridiagonalOperator raise @base.QlError {
  let op = @tridiagonal.TridiagonalOperator::new(size=grid_points)
  op.set_first_row(-1.0 / h, 1.0 / h)
  op.set_mid_rows(0.0, -1.0 / h, 1.0 / h)
  op.set_last_row(-1.0 / h, 1.0 / h)
  op
}
