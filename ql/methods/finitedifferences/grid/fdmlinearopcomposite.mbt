// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlinearopcomposite.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2012 Klaus Spanderen

///|
/// Composite finite-difference operator with one component per direction.
pub(open) trait FdmLinearOpComposite: FdmLinearOp {
  fn size(Self) -> Int32
  fn set_time(Self, Double, Double) -> Unit raise @base.QlError
  fn apply_mixed(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn apply_direction(Self, Int32, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn solve_splitting(Self, Int32, @linear_algebra.QlArray, Double) -> @linear_algebra.QlArray raise @base.QlError
  fn preconditioner(Self, @linear_algebra.QlArray, Double) -> @linear_algebra.QlArray raise @base.QlError
}

///|
impl FdmLinearOp with fn to_matrix_decomp(_) {
  @base.ql_fail(" ublas representation is not implemented")
}

///|
impl FdmLinearOp with fn to_matrix(self) {
  let components = self.to_matrix_decomp()
  @base.ql_require(components.length() > 0, "empty matrix decomposition")
  let first = components[0]
  let result = @linear_algebra.SparseMatrix::new(first.rows, first.columns)
  for (row, column), value in first.values {
    result.set(row, column, value)
  }
  for i in 1..<components.length() {
    let component = components[i]
    @base.ql_require(
      component.rows == result.rows && component.columns == result.columns,
      "sparse matrices with different sizes",
    )
    for (row, column), value in component.values {
      let previous = result.values.get((row, column)).unwrap_or(0.0)
      result.set(row, column, previous + value)
    }
  }
  result
}
