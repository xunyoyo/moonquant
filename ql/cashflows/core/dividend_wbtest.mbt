///|
test "dividend vector pairs amounts and dates and checks lengths" {
  let first = @time.Date::new(2025, 2, 1)
  let second = @time.Date::new(2025, 3, 1)
  let dividends = dividend_vector([first, second], [2.0, 3.0])
  assert_eq(dividends.length(), 2)
  assert_eq(Dividend::date(dividends[0]), first)
  assert_eq(Dividend::date(dividends[1]), second)
  let visitor = @observe.Visitor::new(fn(dividend : &Dividend) raise {
    assert_eq(CashFlow::amount(dividend), 2.0)
  })
  Dividend::accept_dividend(dividends[0], visitor)
  assert_eq(CashFlow::amount(dividends[1]), 3.0)
  let mismatch = Ok(dividend_vector([first, second], [2.0])) catch {
    error => Err(error)
  }
  assert_true(
    mismatch
    is Err(
      @base.QlError::Requirement(
        "size mismatch between dividend dates and amounts",
      ),
    ),
  )
}
