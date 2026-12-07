// Ported from QuantLib v1.44 ql/methods/finitedifferences/dplusdminus.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Constructs the second-difference operator.
pub fn dplusdminus(
  grid_points : Int32,
  h : Double,
) -> @tridiagonal.TridiagonalOperator raise @base.QlError {
  let op = @tridiagonal.TridiagonalOperator::new(size=grid_points)
  let h_squared = h * h
  op.set_first_row(0.0, 0.0)
  op.set_mid_rows(1.0 / h_squared, -2.0 / h_squared, 1.0 / h_squared)
  op.set_last_row(0.0, 0.0)
  op
}
