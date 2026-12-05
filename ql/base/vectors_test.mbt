///|
test "get returns the default for an empty vector" {
  let values : Array[Double] = []
  assert_eq(@base.get(values, 0, 0.0), 0.0)
}

///|
test "get returns the indexed value when the index is in range" {
  let values = [1.25, 2.5]
  assert_eq(@base.get(values, 1, 0.0), 2.5)
}

///|
test "get returns the final value when the index is out of range" {
  let values = [1.25, 2.5]
  assert_eq(@base.get(values, 2, 0.0), 2.5)
}
