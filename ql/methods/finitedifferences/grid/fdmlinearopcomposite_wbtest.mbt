///|
struct MatrixSumComposite {}

///|
impl FdmLinearOp for MatrixSumComposite with fn apply(_, values) {
  values
}

///|
impl FdmLinearOp for MatrixSumComposite with fn to_matrix_decomp(_) {
  let first = @linear_algebra.SparseMatrix::new(1, 1)
  first.set(0, 0, 2.0)
  let second = @linear_algebra.SparseMatrix::new(1, 1)
  second.set(0, 0, 3.0)
  [first, second]
}

///|
impl FdmLinearOpComposite for MatrixSumComposite with fn size(_) {
  1
}

///|
impl FdmLinearOpComposite for MatrixSumComposite with fn set_time(_, _, _) {

}

///|
impl FdmLinearOpComposite for MatrixSumComposite with fn apply_mixed(_, values) {
  values
}

///|
impl FdmLinearOpComposite for MatrixSumComposite with fn apply_direction(
  _,
  _,
  values,
) {
  values
}

///|
impl FdmLinearOpComposite for MatrixSumComposite with fn solve_splitting(
  _,
  _,
  values,
  _,
) {
  values
}

///|
impl FdmLinearOpComposite for MatrixSumComposite with fn preconditioner(
  _,
  values,
  _,
) {
  values
}

///|
test "composite matrix sum is available through the parent linear operator" {
  let matrix = FdmLinearOp::to_matrix(MatrixSumComposite::{ })
  assert_eq(matrix.values.get((0, 0)).unwrap_or(0.0), 5.0)
}
