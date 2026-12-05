///|
test "date-generation rule stream labels" {
  let cases : Array[(@time.Rule, String)] = [
    (Backward, "Backward"),
    (Forward, "Forward"),
    (Zero, "Zero"),
    (ThirdWednesday, "ThirdWednesday"),
    (ThirdWednesdayInclusive, "ThirdWednesdayInclusive"),
    (Twentieth, "Twentieth"),
    (TwentiethIMM, "TwentiethIMM"),
    (OldCDS, "OldCDS"),
    (CDS, "CDS"),
    (CDS2015, "CDS2015"),
  ]
  for (rule, label) in cases {
    let generation : @time.DateGeneration = rule
    assert_eq(Show::to_string(generation), label)
  }
}
