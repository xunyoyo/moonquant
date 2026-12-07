///|
test "changing supplied or returned breaks preserves the histogram" {
  let breaks = [1.0]
  let histogram = @statistics.Histogram::with_breaks([0.0, 2.0], breaks)
  assert_true(histogram.algorithm() is None)
  breaks[0] = 3.0
  let copy = histogram.breaks()
  copy[0] = 4.0
  assert_eq(histogram.breaks()[0], 1.0)
  assert_eq(histogram.bins(), 2)
  for i in 0..<2 {
    assert_eq(histogram.counts(i), 1)
    assert_eq(histogram.frequency(i), 0.5)
  }
}

///|
test "default histogram carries the uninitialized algorithm" {
  let histogram = @statistics.Histogram::new()
  assert_true(histogram.empty())
  assert_true(histogram.algorithm() is Unspecified)
}
