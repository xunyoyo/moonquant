///|
test "quote validity and revision changes" {
  let quote = @quotes.SimpleQuote::new(None)
  let node = @observe.Observable::node(quote)
  assert_true((Some(@quotes.Quote::value(quote)) catch { _ => None }) is None)
  quote.set_value(0.03)
  assert_eq(@quotes.Quote::value(quote), 0.03)
  let changed_at = node.changed_at()
  quote.set_value(0.03)
  assert_eq(node.changed_at(), changed_at)
  quote.reset()
  assert_true(node.changed_at() > changed_at)
  assert_true((Some(@quotes.Quote::value(quote)) catch { _ => None }) is None)
}
