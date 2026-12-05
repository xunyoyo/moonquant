// Ported from QuantLib v1.44 test-suite/autocovariances.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
test "autocovariances.cpp::testAutoCorrelations" {
  let x = QlArray::new(10, fill=1.0, increment=1.0)
  let (mean, calculated) = autocorrelations_with_mean(x, 5, reuse=true)
  let expected = QlArray::from_buffer([
    9.166667, 0.77777778, 0.51515152, 0.21212121, -0.13131313, -0.51515152,
  ])
  assert_true((mean - 5.5).abs() <= 1.0e-6)
  let delta = calculated - expected
  assert_true(delta.dot_product(delta) <= 1.0e-6)
  let centered = QlArray::new(10, fill=-4.5, increment=1.0)
  let center_delta = x - centered
  assert_true(center_delta.dot_product(center_delta) <= 1.0e-6)
}

///|
test "autocovariances.cpp::testAutoCovariances" {
  let x = QlArray::new(10, fill=1.0, increment=1.0)
  let (mean, calculated) = autocovariances_with_mean(x, 5)
  let expected = QlArray::from_buffer([
    8.25, 6.416667, 4.25, 1.75, -1.08333, -4.25,
  ])
  assert_true((mean - 5.5).abs() <= 1.0e-6)
  let delta = calculated - expected
  assert_true(delta.dot_product(delta) <= 1.0e-6)
}

///|
test "autocovariances.cpp::testConvolutions" {
  let x = QlArray::new(10, fill=1.0, increment=1.0)
  let calculated = convolutions(x, 5)
  let expected = QlArray::from_buffer([385.0, 330.0, 276.0, 224.0, 175.0, 130.0])
  let delta = calculated - expected
  assert_true(delta.dot_product(delta) <= 1.0e-6)
}
