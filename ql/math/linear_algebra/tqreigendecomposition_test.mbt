// Ported from QuantLib v1.44 test-suite/tqreigendecomposition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "tqreigendecomposition.cpp::testEigenValueDecomposition" {
  let diag = QlArray::from_buffer([11.0, 7.0, 6.0, 2.0, 0.0])
  let sub = QlArray::new(4, fill=1.0)
  let expected = [
    11.2467832217139119, 7.4854967362908535, 5.5251516080277518, 2.1811760273123308,
    -0.4386075933448487,
  ]
  let decomposition = TqrEigenDecomposition::new(
    diag,
    sub,
    calc=WithoutEigenVector,
  )
  for i in 0..<diag.length() {
    assert_true((expected[i] - decomposition.eigenvalues()[i]).abs() <= 1.0e-10)
  }
}

///|
test "tqreigendecomposition.cpp::testZeroOffDiagEigenValues" {
  let diag = QlArray::from_buffer([12.0, 9.0, 6.0, 3.0, 0.0])
  let sub = QlArray::from_buffer([0.0, 1.0, 0.0, 1.0])
  let decomposition_1 = TqrEigenDecomposition::new(diag, sub)
  sub.set(0, 1.0e-14)
  sub.set(2, 1.0e-14)
  let decomposition_2 = TqrEigenDecomposition::new(diag, sub)
  for i in 0..<diag.length() {
    assert_true(
      (decomposition_2.eigenvalues()[i] - decomposition_1.eigenvalues()[i]).abs() <=
      1.0e-10,
    )
  }
}

///|
test "tqreigendecomposition.cpp::testEigenVectorDecomposition" {
  let diag = QlArray::new(2, fill=1.0)
  let sub = QlArray::new(1, fill=1.0)
  let decomposition = TqrEigenDecomposition::new(diag, sub)
  let vectors = decomposition.eigenvectors()
  assert_true(
    (0.25 +
    vectors[(0, 0)] * vectors[(0, 1)] * vectors[(1, 0)] * vectors[(1, 1)]).abs() <=
    1.0e-10,
  )
}
