///|
test "basket extractor compares consecutive discount factors" {
  let (_, expiry) = basket_test_dates()
  let first = basket_test_process(100.0, 0.0, 0.0, 0.2)
  let second = basket_test_process(101.0, 7.0e-15, 0.0, 0.2)
  let third = basket_test_process(102.0, 14.0e-15, 0.0, 0.2)
  let second_df = @yield.YieldTermStructure::discount(
    second.risk_free_rate().get(),
    expiry,
  )
  let third_df = @yield.YieldTermStructure::discount(
    third.risk_free_rate().get(),
    expiry,
  )
  assert_true(@ql_math.close_enough(1.0, second_df))
  assert_true(@ql_math.close_enough(second_df, third_df))
  assert_false(@ql_math.close_enough(1.0, third_df))
  let extractor = @basket.VectorBsmProcessExtractor::new([first, second, third])
  assert_eq(extractor.getInterestRateDf(expiry), 1.0)
  assert_eq(extractor.getSpot().iter().collect(), [100.0, 101.0, 102.0])
}

///|
test "basket extractor fixes process membership and follows spot quotes" {
  let first = basket_test_process(100.0, 0.02, 0.0, 0.2)
  let second = basket_test_process(90.0, 0.02, 0.0, 0.2)
  let processes = [first, second]
  let extractor = @basket.VectorBsmProcessExtractor::new(processes)
  processes[0] = second
  processes.clear()
  assert_eq(extractor.getSpot().iter().collect(), [100.0, 90.0])
  first.state_variable().link_to(Some(@quotes.SimpleQuote::new(Some(105.0))))
  assert_eq(extractor.getSpot().iter().collect(), [105.0, 90.0])
}
