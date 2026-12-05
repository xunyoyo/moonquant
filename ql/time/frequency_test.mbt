///|
test "frequency integer codes and stream labels" {
  let cases : Array[(@time.Frequency, Int32, String)] = [
    (NoFrequency, -1, "No-Frequency"),
    (Once, 0, "Once"),
    (Annual, 1, "Annual"),
    (Semiannual, 2, "Semiannual"),
    (EveryFourthMonth, 3, "Every-Fourth-Month"),
    (Quarterly, 4, "Quarterly"),
    (Bimonthly, 6, "Bimonthly"),
    (Monthly, 12, "Monthly"),
    (EveryFourthWeek, 13, "Every-fourth-week"),
    (Biweekly, 26, "Biweekly"),
    (Weekly, 52, "Weekly"),
    (Daily, 365, "Daily"),
    (OtherFrequency, 999, "Unknown frequency"),
  ]
  for (frequency, code, label) in cases {
    assert_eq(frequency.to_int(), code)
    assert_eq(@time.Frequency::from_int(code), frequency)
    assert_eq(Show::to_string(frequency), label)
  }
  let unknown = Ok(@time.Frequency::from_int(5)) catch { error => Err(error) }
  assert_true(unknown is Err(@base.QlError::Failure("unknown frequency (5)")))
}
