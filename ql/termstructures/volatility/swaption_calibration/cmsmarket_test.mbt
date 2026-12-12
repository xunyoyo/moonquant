///|
test "D0328 mean reverting pricer query" {
  let volatility : @observe.Handle[&@swaption.SwaptionVolatilityStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  let mean_reversion = @quotes.make_quote_handle(0.01)
  let hagan = @cms_pricers.AnalyticHaganPricer::new(
    volatility,
    @cms_pricers.Standard,
    mean_reversion,
  )
  let mean_reverting : &@coupons.FloatingRateCouponPricer = hagan
  assert_true(
    @coupons.FloatingRateCouponPricer::as_mean_reverting_pricer(mean_reverting).is_some(),
  )

  let ibor = @coupons.BlackIborCouponPricer::new()
  let ordinary : &@coupons.FloatingRateCouponPricer = ibor
  assert_true(
    @coupons.FloatingRateCouponPricer::as_mean_reverting_pricer(ordinary).is_none(),
  )
}
