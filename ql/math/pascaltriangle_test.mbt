///|
test "PascalTriangle grows coefficient rows" {
  assert_eq(@math.PascalTriangle::get(0), [1UL])
  assert_eq(@math.PascalTriangle::get(5), [1UL, 5UL, 10UL, 10UL, 5UL, 1UL])
  let copied = @math.PascalTriangle::get(5)
  copied[0] = 99UL
  assert_eq(@math.PascalTriangle::get(5)[0], 1UL)
}
