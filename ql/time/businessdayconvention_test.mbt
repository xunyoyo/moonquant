///|
test "business-day convention stream labels" {
  let cases : Array[(@time.BusinessDayConvention, String)] = [
    (Following, "Following"),
    (ModifiedFollowing, "Modified Following"),
    (Preceding, "Preceding"),
    (ModifiedPreceding, "Modified Preceding"),
    (Unadjusted, "Unadjusted"),
    (HalfMonthModifiedFollowing, "Half-Month Modified Following"),
    (Nearest, "Nearest"),
  ]
  for (convention, label) in cases {
    assert_eq(Show::to_string(convention), label)
  }
}
