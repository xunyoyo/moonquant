///|
test "payment terms render their name or the null text" {
  let term = @commodities.PaymentTerm::new(
    name="Pricing end + 5 days",
    event_type=PricingDate,
    offset_days=5,
    calendar=@time.Calendar::new(),
  )
  assert_eq(Show::to_string(term), "Pricing end + 5 days")
  assert_eq(
    Show::to_string(@commodities.PaymentTerm::new()),
    "null payment term type",
  )
}
