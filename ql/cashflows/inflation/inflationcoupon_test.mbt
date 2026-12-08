///|
fn make_dispatch_test_coupon() -> YoYInflationCouponBase raise @base.QlError {
  let index = @inflation_index.YoYInflationIndex::new(
    "dispatch-test-yoy",
    @indexes.EURegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    @currencies.eur_currency(),
  )
  YoYInflationCouponBase::new(
    @time.Date::new(2026, 1, 2),
    100.0,
    @time.Date::new(2025, 1, 2),
    @time.Date::new(2026, 1, 2),
    0,
    index,
    @time.Period::new(1, @time.Months),
    @inflation_index.AsIndex,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
}

///|
struct NonYoYInflationCouponPricer {
  state : InflationCouponPricerBase
}

///|
impl @observe.Observable for NonYoYInflationCouponPricer with fn node(self) {
  self.state.node
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn base(self) {
  self.state
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn swapletPrice(
  _,
) raise @base.QlError {
  0.0
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn swapletRate(
  _,
) raise @base.QlError {
  0.0
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn capletPrice(
  _,
  _,
) raise @base.QlError {
  0.0
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn capletRate(
  _,
  _,
) raise @base.QlError {
  0.0
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn floorletPrice(
  _,
  _,
) raise @base.QlError {
  0.0
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn floorletRate(
  _,
  _,
) raise @base.QlError {
  0.0
}

///|
impl InflationCouponPricer for NonYoYInflationCouponPricer with fn initialize(
  _,
  _,
) raise @base.QlError {
  ()
}

///|
test "cash flows dynamically dispatch to inflation coupons" {
  let inflation_coupon = make_dispatch_test_coupon()
  let inflation_flow : &@core.CashFlow = inflation_coupon
  let fixed_coupon = @core.FixedRateCoupon::new(
    @time.Date::new(2026, 1, 2),
    100.0,
    0.03,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @time.Date::new(2025, 1, 2),
    @time.Date::new(2026, 1, 2),
  )
  let fixed_flow : &@core.CashFlow = fixed_coupon
  let simple_flow : &@core.CashFlow = @core.SimpleCashFlow::new(
    100.0,
    @time.Date::new(2026, 1, 2),
  )

  assert_true(as_inflation_coupon(inflation_flow) is Some(_))
  assert_true(as_inflation_coupon(fixed_flow) is None)
  assert_true(as_inflation_coupon(simple_flow) is None)
  assert_true(as_inflation_coupon(inflation_flow) is Some(_))
}

///|
test "setCouponPricer skips non-inflation cash flows in a leg" {
  let inflation_coupon = make_dispatch_test_coupon()
  let fixed_coupon = @core.FixedRateCoupon::new(
    @time.Date::new(2026, 1, 2),
    100.0,
    0.03,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @time.Date::new(2025, 1, 2),
    @time.Date::new(2026, 1, 2),
  )
  let simple_flow = @core.SimpleCashFlow::new(
    100.0,
    @time.Date::new(2026, 1, 2),
  )
  let leg : @core.Leg = [inflation_coupon, fixed_coupon, simple_flow]
  let pricer = BlackYoYInflationCouponPricer::new()

  setCouponPricer(leg, pricer)
  assert_true(InflationCoupon::pricer(inflation_coupon) is Some(_))
}

///|
test "wrong pricer leaves the existing YoY pricer installed" {
  let coupon = make_dispatch_test_coupon()
  let correct : &InflationCouponPricer = BlackYoYInflationCouponPricer::new()
  InflationCoupon::setPricer(coupon, correct)
  let wrong : &InflationCouponPricer = NonYoYInflationCouponPricer::{
    state: InflationCouponPricerBase::new(),
  }
  let result : Result[Unit, @base.QlError] = Ok(
    InflationCoupon::setPricer(coupon, wrong),
  ) catch {
    error => Err(error)
  }
  match result {
    Err(@base.QlError::Requirement(message)) =>
      assert_eq(message, "pricer given is wrong type")
    _ => assert_true(false)
  }
  assert_true(InflationCoupon::pricer(coupon) is Some(_))
}

///|
test "YoY cash flows include same-day payments when settings require it" {
  @observe.with_saved_settings(fn() raise {
    let payment_date = @time.Date::new(2026, 1, 2)
    @observe.Settings::set(
      evaluation_date=Some(payment_date),
      include_reference_date_events=false,
      include_todays_cash_flows=Some(true),
    )
    let coupon = make_dispatch_test_coupon()
    let capped = CappedFlooredYoYInflationCoupon::from_coupon(
      coupon,
      0.03,
      @base.null(),
    )
    assert_false(@core.CashFlow::has_occurred(coupon))
    assert_false(@core.CashFlow::has_occurred(capped))
  })
}
