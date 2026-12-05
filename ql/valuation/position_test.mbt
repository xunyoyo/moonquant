///|
test "position variants and stream labels" {
  let cases : Array[(@valuation.Position, String)] = [
    (@valuation.Position::Long, "Long"),
    (@valuation.Position::Short, "Short"),
  ]
  for (position, label) in cases {
    assert_eq(Show::to_string(position), label)
  }
  let short : @valuation.Type = @valuation.Type::Short
  assert_true(short == @valuation.Position::Short)
}
