///|
fn make_test_yoy_volatility(
  value : Double,
) -> @volatility.ConstantYoYOptionletVolatility raise @base.QlError {
  let calendar_impl : &@time.CalendarImpl? = Some(@time.NullCalendar::new())
  @volatility.ConstantYoYOptionletVolatility::new(
    value,
    0,
    @time.Calendar::new(implementation=calendar_impl),
    @time.Unadjusted,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @time.Period::new(1, @time.Months),
    @time.Monthly,
    false,
  )
}

///|
struct OverridingCapletVolatilityPricer {
  state : YoYInflationCouponPricerBase
  volatility : @observe.Handle[&@volatility.YoYOptionletVolatilitySurface]
}

///|
fn test_yoy_volatility_handle(
  value : Double,
) -> @observe.Handle[&@volatility.YoYOptionletVolatilitySurface] raise @base.QlError {
  let handle = @observe.Handle::new(fn(
    surface : &@volatility.YoYOptionletVolatilitySurface,
  ) {
    @observe.Observable::node(surface)
  })
  handle.link_to(Some(make_test_yoy_volatility(value)))
  handle
}

///|
impl @observe.Observable for OverridingCapletVolatilityPricer with fn node(self) {
  self.state.pricer.node
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn base(
  self,
) {
  self.state.pricer
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn supports_yoy(
  _,
) {
  true
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn swapletPrice(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletPrice(self)
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn swapletRate(
  self,
) raise @base.QlError {
  YoYInflationCouponPricer::swapletRate(self)
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn capletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletPrice(self, strike)
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn capletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::capletRate(self, strike)
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn floorletPrice(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletPrice(self, strike)
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn floorletRate(
  self,
  strike,
) raise @base.QlError {
  YoYInflationCouponPricer::floorletRate(self, strike)
}

///|
impl InflationCouponPricer for OverridingCapletVolatilityPricer with fn initialize(
  self,
  coupon,
) raise @base.QlError {
  YoYInflationCouponPricer::initialize(self, coupon)
}

///|
impl YoYInflationCouponPricer for OverridingCapletVolatilityPricer with fn yoy_base(
  self,
) {
  self.state
}

///|
impl YoYInflationCouponPricer for OverridingCapletVolatilityPricer with fn capletVolatility(
  self,
) {
  self.volatility
}

///|
impl YoYInflationCouponPricer for OverridingCapletVolatilityPricer with fn optionletPriceImp(
  _,
  option_type,
  strike,
  forward,
  std_dev,
) raise @base.QlError {
  @formulas.black_formula(option_type, strike, forward, std_dev)
}

///|
fn check_yoy_pricer_handle_relinks() -> (UInt64, UInt64, UInt64, UInt64, UInt64) raise @base.QlError {
  let volatility_handle : @observe.Handle[
    &@volatility.YoYOptionletVolatilitySurface,
  ] = @observe.Handle::new(fn(
    surface : &@volatility.YoYOptionletVolatilitySurface,
  ) {
    @observe.Observable::node(surface)
  })
  let nominal_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    },
  )
  let pricer = BlackYoYInflationCouponPricer::new(
    volatility=volatility_handle,
    nominal_term_structure=nominal_handle,
  )
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(pricer))
  let initial_revision = observer.verify()

  volatility_handle.link_to(Some(make_test_yoy_volatility(0.10)))
  let first_link_revision = observer.verify()

  let replacement_volatility : @observe.Handle[
    &@volatility.YoYOptionletVolatilitySurface,
  ] = @observe.Handle::new(fn(
    surface : &@volatility.YoYOptionletVolatilitySurface,
  ) {
    @observe.Observable::node(surface)
  })
  replacement_volatility.link_to(Some(make_test_yoy_volatility(0.15)))
  YoYInflationCouponPricer::setCapletVolatility(pricer, replacement_volatility)
  let replaced_handle_revision = observer.verify()
  replacement_volatility.link_to(Some(make_test_yoy_volatility(0.20)))
  let replacement_link_revision = observer.verify()

  let settlement = @time.Date::new(2026, 1, 1)
  let curve = @yield.FlatForward::with_rate(
    settlement,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  nominal_handle.link_to(Some(curve))
  (
    initial_revision,
    first_link_revision,
    replaced_handle_revision,
    replacement_link_revision,
    observer.verify(),
  )
}

///|
test "YoY pricer observes initial links and later handle relinks" {
  let result : Result[(UInt64, UInt64, UInt64, UInt64, UInt64), @base.QlError] = Ok(
    check_yoy_pricer_handle_relinks(),
  ) catch {
    error => Err(error)
  }
  match result {
    Ok(
      (
        initial_revision,
        first_link_revision,
        replaced_handle_revision,
        replacement_link_revision,
        nominal_link_revision,
      ),
    ) => {
      assert_true(first_link_revision > initial_revision)
      assert_true(replacement_link_revision > replaced_handle_revision)
      assert_true(nominal_link_revision > replacement_link_revision)
    }
    Err(error) => assert_eq(error.message(), "")
  }
}

///|
test "optionlet pricing uses the virtual caplet volatility accessor" {
  @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
  let coupon = make_historical_yoy_coupon(100.0)
  let surface = make_test_yoy_volatility(0.20)
  let volatility : @observe.Handle[&@volatility.YoYOptionletVolatilitySurface] = @observe.Handle::new(fn(
      surface : &@volatility.YoYOptionletVolatilitySurface,
    ) {
      @observe.Observable::node(surface)
    },
  )
  volatility.link_to(Some(surface))
  let pricer = OverridingCapletVolatilityPricer::{
    state: YoYInflationCouponPricerBase::new(None, None),
    volatility,
  }
  let pricer_view : &YoYInflationCouponPricer = pricer
  InflationCoupon::setPricer(coupon, pricer_view)
  let coupon_view : &InflationCoupon = coupon
  YoYInflationCouponPricer::initialize(pricer_view, coupon_view)
  assert_true((pricer_view.capletRate(0.01) - 0.01).abs() < 1.0e-12)
}

///|
priv struct CustomFixingCoupon {
  state : YoYInflationCouponBase
  date_of_fixing : @time.Date
  fixing : Double
}

///|
impl YoYInflationCoupon for CustomFixingCoupon with fn yoy_coupon_base(self) {
  self.state
}

///|
impl InflationCoupon for CustomFixingCoupon with fn inflation_base(self) {
  self.state.inflation
}

///|
impl InflationCoupon for CustomFixingCoupon with fn as_yoy_coupon(self) {
  Some(self)
}

///|
impl InflationCoupon for CustomFixingCoupon with fn fixingDate(self) {
  self.date_of_fixing
}

///|
impl InflationCoupon for CustomFixingCoupon with fn indexFixing(self) {
  self.fixing
}

///|
impl @core.Coupon for CustomFixingCoupon with fn coupon_base(self) {
  self.state.inflation.coupon
}

///|
impl @core.Coupon for CustomFixingCoupon with fn day_counter(self) {
  self.state.inflation.day_counter
}

///|
impl @core.Coupon for CustomFixingCoupon with fn rate(self) {
  InflationCoupon::rate(self)
}

///|
impl @core.Coupon for CustomFixingCoupon with fn accrued_amount(self, date) {
  InflationCoupon::accruedAmount(self, date)
}

///|
impl @core.CashFlow for CustomFixingCoupon with fn cashflow_base(self) {
  self.state.inflation.coupon.cashflow
}

///|
impl @core.CashFlow for CustomFixingCoupon with fn amount(self) {
  InflationCoupon::rate(self) *
  @core.Coupon::accrual_period(self) *
  @core.Coupon::nominal(self)
}

///|
impl @core.CashFlow for CustomFixingCoupon with fn publish_self(self) {
  publish_inflation_coupon(self)
}

///|
impl @observe.Observable for CustomFixingCoupon with fn node(self) {
  @observe.Observable::node(self.state)
}

///|
impl @observe.Event for CustomFixingCoupon with fn date(self) {
  @observe.Event::date(self.state)
}

///|
impl @observe.LazyObjectBehavior for CustomFixingCoupon with fn base(self) {
  @observe.LazyObjectBehavior::base(self.state)
}

///|
impl @observe.LazyObjectBehavior for CustomFixingCoupon with fn perform_calculations(
  self,
) {
  InflationCoupon::performCalculations(self)
}

///|
test "YoY pricer uses the derived fixing and fixing date after each initialization" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 1, 1)))
    let vol = test_yoy_volatility_handle(0.20)
    let surface = vol.get()
    let pricer = BlackYoYInflationCouponPricer::new(volatility=vol)
    let ordinary = make_historical_yoy_coupon(100.0)
    let fixed = CustomFixingCoupon::{
      state: ordinary,
      date_of_fixing: surface.base_date(),
      fixing: 0.04,
    }
    let wrapped = CappedFlooredYoYInflationCoupon::with_underlying(
      fixed,
      0.03,
      @base.null(),
    )
    wrapped.setPricer(pricer)
    assert_true(@math.close(wrapped.underlyingRate(), 0.04))
    assert_true(@math.close(wrapped.rate(), 0.03))
    assert_true(
      @math.close(InflationCouponPricer::floorletRate(pricer, 0.05), 0.01),
    )

    let future = CustomFixingCoupon::{
      state: ordinary,
      date_of_fixing: @time.Date::new(2026, 12, 1),
      fixing: 0.05,
    }
    let strike = 0.05
    let std_dev = surface
      .total_variance(
        future.date_of_fixing,
        strike,
        obs_lag=@time.Period::new(0, @time.Days),
      )
      .sqrt()
    assert_true(std_dev > 0.0)
    InflationCouponPricer::initialize(pricer, future)
    assert_true(
      @math.close(InflationCouponPricer::swapletRate(pricer), future.fixing),
    )
    assert_true(
      @math.close(
        InflationCouponPricer::capletRate(pricer, strike),
        @formulas.black_formula(@valuation.Call, strike, future.fixing, std_dev),
      ),
    )
    InflationCouponPricer::initialize(pricer, ordinary)
    assert_true(@math.close(InflationCouponPricer::swapletRate(pricer), 0.02))
    let rejected = Ok(
      InflationCouponPricer::initialize(pricer, ordinary.inflation),
    ) catch {
      error => Err(error)
    }
    assert_true(
      rejected
      is Err(@base.QlError::Requirement("year-on-year inflation coupon needed")),
    )
    assert_true(pricer.base.coupon is None)
  })
}
