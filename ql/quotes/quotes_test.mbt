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

///|
test "set_value accepts the null sentinel as an invalid quote" {
  let quote = @quotes.SimpleQuote::new(Some(1.5))
  quote.set_value(@base.null())
  assert_true(!@quotes.Quote::is_valid(quote))
  assert_true((Some(@quotes.Quote::value(quote)) catch { _ => None }) is None)
}

///|
test "null sentinel quotes remain invalid through quote handles" {
  let direct = @quotes.make_quote_handle(@base.null())
  let variant = @quotes.handle_from_variant(
    @quotes.QuoteHandleInput::Value(@base.null()),
  )
  assert_true(!@quotes.Quote::is_valid(direct.get()))
  assert_true(!@quotes.Quote::is_valid(variant.get()))
  assert_true(
    (Some(@quotes.Quote::value(direct.get())) catch { _ => None }) is None,
  )
  assert_true(
    (Some(@quotes.Quote::value(variant.get())) catch { _ => None }) is None,
  )
}

///|
test "handle_from_variant creates a quote handle for a value" {
  let handle = @quotes.handle_from_variant(@quotes.QuoteHandleInput::Value(1.5))
  let quote = handle.get()
  assert_eq(@quotes.Quote::value(quote), 1.5)
}

///|
test "handle_from_variant preserves an existing handle link" {
  let original = @quotes.make_quote_handle(1.5)
  let returned = @quotes.handle_from_variant(
    @quotes.QuoteHandleInput::ExistingHandle(original),
  )
  let replacement = @quotes.SimpleQuote::new(Some(2.5))
  original.link_to(Some(replacement))
  assert_eq(@quotes.Quote::value(returned.get()), 2.5)
}
