// Ported from QuantLib v1.44 ql/math/matrixutilities/bicgstab.hpp.
// Ported from QuantLib v1.44 ql/math/matrixutilities/bicgstab.cpp.

///|
test "BiCGstab copies values returned from a reused preconditioner buffer" {
  let output_buffer = QlArray::new(2)
  let preconditioner : (QlArray) -> QlArray raise = fn(x : QlArray) raise {
    output_buffer.set(0, x[0])
    output_buffer.set(1, x[1])
    output_buffer
  }
  let multiply : (QlArray) -> QlArray raise = fn(x : QlArray) raise {
    QlArray::from_buffer([x[0], 2.0 * x[1]])
  }
  let solver = BiCGstab::new(multiply, 10, 1.0e-12, preconditioner~)
  let result = solver.solve(QlArray::from_buffer([1.0, 1.0]))
  assert_true((result.x[0] - 1.0).abs() <= 1.0e-12)
  assert_true((result.x[1] - 0.5).abs() <= 1.0e-12)
  assert_true(result.error < 1.0e-12)
}
