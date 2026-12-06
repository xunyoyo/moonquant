///|
struct CouponCastFixture {
  coupon : @core.CouponBase
}

///|
impl @observe.Observable for CouponCastFixture with fn node(self) {
  self.coupon.cashflow.lazy_base.node()
}

///|
impl @observe.Event for CouponCastFixture with fn date(self) {
  self.coupon.payment_date
}

///|
impl @observe.Event for CouponCastFixture with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
impl @observe.LazyObjectBehavior for CouponCastFixture with fn base(self) {
  self.coupon.cashflow.lazy_base
}

///|
impl @observe.LazyObjectBehavior for CouponCastFixture with fn perform_calculations(
  _self,
) raise {

}

///|
impl CashFlow for CouponCastFixture with fn cashflow_base(self) {
  self.coupon.cashflow
}

///|
impl CashFlow for CouponCastFixture with fn amount(_self) raise @base.QlError {
  1.0
}

///|
impl CashFlow for CouponCastFixture with fn as_coupon(self) {
  Some(self)
}

///|
impl Coupon for CouponCastFixture with fn coupon_base(self) {
  self.coupon
}

///|
impl Coupon for CouponCastFixture with fn rate(_self) raise @base.QlError {
  0.05
}

///|
impl Coupon for CouponCastFixture with fn day_counter(_self) {
  @daycounters.Actual365Fixed::new().to_day_counter()
}

///|
impl Coupon for CouponCastFixture with fn accrued_amount(_self, _date) raise @base.QlError {
  0.0
}

///|
struct CashFlowCastFixture {
  cashflow : @core.CashFlowBase
  payment_date : @time.Date
}

///|
impl @observe.Observable for CashFlowCastFixture with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
impl @observe.Event for CashFlowCastFixture with fn date(self) {
  self.payment_date
}

///|
impl @observe.Event for CashFlowCastFixture with fn has_occurred(
  self,
  ref_date~ : @time.Date = @base.null(),
  include_ref_date~ : Bool? = None,
) raise @base.QlError {
  @core.CashFlow::has_occurred(self, ref_date~, include_ref_date~)
}

///|
impl @observe.LazyObjectBehavior for CashFlowCastFixture with fn base(self) {
  self.cashflow.lazy_base
}

///|
impl @observe.LazyObjectBehavior for CashFlowCastFixture with fn perform_calculations(
  _self,
) raise {

}

///|
impl CashFlow for CashFlowCastFixture with fn cashflow_base(self) {
  self.cashflow
}

///|
impl CashFlow for CashFlowCastFixture with fn amount(_self) raise @base.QlError {
  1.0
}

///|
test "Coupon.as_coupon returns coupon view" {
  let fixture = CouponCastFixture::{
    coupon: @core.CouponBase::new(
      @time.Date::new(2024, 7, 1),
      100.0,
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 7, 1),
    ),
  }
  let cashflow : &@core.CashFlow = fixture
  match cashflow.as_coupon() {
    Some(coupon) => assert_eq(coupon.nominal(), 100.0)
    None => fail("Coupon.as_coupon returned None")
  }
}

///|
test "coupon_cast borrows a coupon view and preserves the value" {
  let fixture = CouponCastFixture::{
    coupon: @core.CouponBase::new(
      @time.Date::new(2024, 7, 1),
      100.0,
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 7, 1),
    ),
  }
  let coupon = @core.coupon_cast(fixture)
  assert_eq(coupon.nominal(), 100.0)
  let coupon_again = @core.coupon_cast(fixture)
  assert_eq(coupon_again.nominal(), 100.0)
}

///|
test "CashFlow.as_coupon returns None for non-coupon" {
  let fixture = CashFlowCastFixture::{
    cashflow: @core.CashFlowBase::new(),
    payment_date: @time.Date::new(2024, 7, 1),
  }
  let cashflow : &@core.CashFlow = fixture
  assert_true(cashflow.as_coupon() is None)
}

///|
test "CashFlow.has_occurred override is used through Event" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::todays_date()
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_reference_date_events=false,
      include_todays_cash_flows=Some(true),
    )
    let flow = CashFlowCastFixture::{
      cashflow: @core.CashFlowBase::new(),
      payment_date: today,
    }
    let event : &@observe.Event = flow
    assert_false(event.has_occurred())
    assert_false(event.has_occurred(ref_date=today))
    @observe.Settings::reset_evaluation_date()
    assert_false(event.has_occurred(ref_date=today))
  })
}

///|
test "CashFlow defaults an unset evaluation date to today" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    let yesterday = @time.Date::todays_date().sub_days(1)
    let coupon = CouponCastFixture::{
      coupon: @core.CouponBase::new(
        @time.Date::todays_date(),
        100.0,
        yesterday,
        @time.Date::todays_date(),
        ex_coupon_date=yesterday,
      ),
    }
    assert_true(@core.CashFlow::trading_ex_coupon(coupon))
  })
}

///|
test "CashFlow default accept visits the cash flow" {
  let flow : &@core.CashFlow = CashFlowCastFixture::{
    cashflow: @core.CashFlowBase::new(),
    payment_date: @time.Date::new(2024, 7, 1),
  }
  let mut visits = 0
  let visitor = @observe.Visitor::new(fn(_value : &@core.CashFlow) {
    visits += 1
  })
  flow.accept(visitor)
  assert_eq(visits, 1)
}

///|
test "CashFlow without an ex-coupon date uses the empty-date default" {
  let flow = CashFlowCastFixture::{
    cashflow: @core.CashFlowBase::new(),
    payment_date: @time.Date::new(2024, 7, 1),
  }
  let cashflow : &@core.CashFlow = flow
  assert_true(@base.is_null(cashflow.ex_coupon_date()))
  assert_false(
    @core.CashFlow::trading_ex_coupon(
      cashflow,
      ref_date=@time.Date::new(2024, 8, 1),
    ),
  )
}

///|
test "Coupon inherits its ex-coupon date through CashFlow" {
  let payment_date = @time.Date::new(2024, 7, 1)
  let ex_coupon_date = @time.Date::new(2024, 6, 25)
  let settlement = @time.Date::new(2024, 6, 26)
  let fixture = CouponCastFixture::{
    coupon: @core.CouponBase::new(
      payment_date,
      100.0,
      @time.Date::new(2024, 1, 1),
      payment_date,
      ex_coupon_date~,
    ),
  }
  let cashflow : &@core.CashFlow = fixture
  let coupon : &@core.Coupon = fixture
  assert_eq(cashflow.ex_coupon_date(), ex_coupon_date)
  assert_eq(coupon.ex_coupon_date(), ex_coupon_date)
  assert_false(cashflow.trading_ex_coupon(ref_date=ex_coupon_date.sub_days(1)))
  assert_true(cashflow.trading_ex_coupon(ref_date=ex_coupon_date))
  assert_true(cashflow.trading_ex_coupon(ref_date=settlement))
  assert_eq(coupon.accrued_period(settlement), -(5.0 / 365.0))
  assert_eq(coupon.accrued_days(settlement), 177)
}

///|
test "CashFlow Leg and payment-date comparator" {
  let early = CashFlowCastFixture::{
    cashflow: @core.CashFlowBase::new(),
    payment_date: @time.Date::new(2024, 7, 1),
  }
  let late = CashFlowCastFixture::{
    cashflow: @core.CashFlowBase::new(),
    payment_date: @time.Date::new(2024, 8, 1),
  }
  let leg : @core.Leg = [early, late]
  assert_eq(leg.length(), 2)
  assert_true(@core.earlier_than_cash_flow(early, late))
  assert_false(@core.earlier_than_cash_flow(late, early))
  assert_false(@core.earlier_than_cash_flow(early, early))
}

///|
test "Coupon accepts a coupon-specific visitor" {
  let coupon : &@core.Coupon = CouponCastFixture::{
    coupon: @core.CouponBase::new(
      @time.Date::new(2024, 7, 1),
      100.0,
      @time.Date::new(2024, 1, 1),
      @time.Date::new(2024, 7, 1),
    ),
  }
  let mut visited_nominal = 0.0
  let visitor = @observe.Visitor::new(fn(value : &@core.Coupon) {
    visited_nominal = value.nominal()
  })
  coupon.accept_coupon(visitor)
  assert_eq(visited_nominal, 100.0)
}
