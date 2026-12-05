///|
test "split mixed interpolation reads caller-owned sample edits before update" {
  let x = [0.0, 1.0, 2.0, 3.0]
  let y = [0.0, 1.0, 2.0, 3.0]
  let interpolation = MixedLinearCubicNaturalSpline::new(
    x,
    y,
    1,
    behavior=SplitRanges,
  )

  y[0] = 0.5
  assert_eq(interpolation.call(0.0), 0.5)
}
