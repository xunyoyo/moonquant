///|
test "date-period units retain their stream labels" {
  let cases : Array[(@time.TimeUnit, String)] = [
    (Days, "Days"),
    (Weeks, "Weeks"),
    (Months, "Months"),
    (Years, "Years"),
    (Hours, "Hours"),
    (Minutes, "Minutes"),
    (Seconds, "Seconds"),
    (Milliseconds, "Milliseconds"),
    (Microseconds, "Microseconds"),
  ]
  for (unit, label) in cases {
    assert_eq(Show::to_string(@time.Period::new(1, unit).units()), label)
  }
}

///|
test "intraday periods keep QuantLib short formatting and comparison errors" {
  assert_eq(@time.Period::new(2, @time.Hours).format_short(), "2h")
  assert_eq(@time.Period::new(3, @time.Minutes).format_short(), "3m")
  assert_eq(@time.Period::new(4, @time.Seconds).format_short(), "4s")

  let hours_vs_days = Ok(
    @time.Period::new(1, @time.Hours).equal_checked(
      @time.Period::new(1, @time.Days),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    hours_vs_days is Err(@base.QlError::Failure("unknown time unit (4)")),
  )

  let days_vs_minutes = Ok(
    @time.Period::new(1, @time.Days).equal_checked(
      @time.Period::new(1, @time.Minutes),
    ),
  ) catch {
    error => Err(error)
  }
  assert_true(
    days_vs_minutes is Err(@base.QlError::Failure("unknown time unit (5)")),
  )

  for (unit, code) in [(@time.Milliseconds, 7), (@time.Microseconds, 8)] {
    let period = @time.Period::new(1, unit)
    let message = "unknown time unit (\{code})"
    let formatted = Ok(period.format_short()) catch { error => Err(error) }
    guard formatted is Err(@base.QlError::Failure(actual)) else {
      fail("expected a QuantLib failure for \{unit}")
    }
    assert_eq(actual, message)
    let comparison = Ok(@time.Period::new(1, @time.Days).equal_checked(period)) catch {
      error => Err(@base.QlError::message(error))
    }
    assert_eq(comparison, Err(message))
  }
}
