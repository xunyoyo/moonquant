// Ported from QuantLib v1.44 ql/methods/finitedifferences/operators/fdmlinearop.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Abstract linear operator used to model multidimensional PDE systems.
pub(open) trait FdmLinearOp {
  fn apply(Self, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn to_matrix(Self) -> @linear_algebra.SparseMatrix raise @base.QlError = _
  fn to_matrix_decomp(Self) -> Array[@linear_algebra.SparseMatrix] raise @base.QlError = _
}
