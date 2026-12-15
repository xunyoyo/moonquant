///|
priv struct IntegralEngineProbeLossModel {
  base : DefaultLossModelBase
  fail_recovery : Bool
  mut recovery_calls : Int32
}

///|
impl @observe.Observable for IntegralEngineProbeLossModel with fn node(self) {
  self.base.node()
}

///|
impl DefaultLossModel for IntegralEngineProbeLossModel with fn default_loss_model_base(
  self,
) {
  self.base
}

///|
impl DefaultLossModel for IntegralEngineProbeLossModel with fn reset_model(
  _self,
) {
  ()
}

///|
impl DefaultLossModel for IntegralEngineProbeLossModel with fn expectedTrancheLoss(
  _self,
  _date,
) {
  0.0
}

///|
impl DefaultLossModel for IntegralEngineProbeLossModel with fn probAtLeastNEvents(
  _self,
  _order,
  _date,
) {
  0.0
}

///|
impl DefaultLossModel for IntegralEngineProbeLossModel with fn expectedRecovery(
  self,
  _date,
  _name,
  _key,
) raise @base.QlError {
  self.recovery_calls += 1
  if self.fail_recovery {
    @base.ql_fail("probe recovery called")
  }
  0.4
}

///|
test "Integral CDO skips a paid non-coupon before accessing coupon fields" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 7, 1)
    let (basket, _, _) = base_correlation_loss_model_fixture()
    @observe.Settings::set(evaluation_date=Some(today))
    let model : IntegralEngineProbeLossModel = {
      base: DefaultLossModelBase::new(),
      fail_recovery: false,
      recovery_calls: 0,
    }
    basket.setLossModel(Some(model))
    let paid_cashflow = @core.SimpleCashFlow::new(
      1.0,
      @time.Date::new(2026, 6, 30),
    )
    assert_true(@core.CashFlow::has_occurred(paid_cashflow, ref_date=today))
    let accrual_start = @time.Date::new(2026, 6, 1)
    let accrual_end = @time.Date::new(2026, 6, 30)
    let coupon = @core.FixedRateCoupon::new(
      @time.Date::new(2026, 7, 2),
      100.0,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      accrual_start,
      accrual_end,
    )
    assert_false(@core.CashFlow::has_occurred(coupon, ref_date=today))
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.02,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount_curve.link_to(Some(curve))
    let engine = IntegralCDOEngine::new(discount_curve)
    let arguments = @credit.SyntheticCDOEngine::core(engine).get_arguments()
    arguments.basket = Some(basket)
    arguments.side = Some(@base.Seller)
    arguments.normalized_leg = [paid_cashflow, coupon]
    assert_true(
      @core.CashFlow::has_occurred(arguments.normalized_leg[0], ref_date=today),
    )
    arguments.upfront_rate = Some(0.0)
    arguments.running_rate = Some(0.05)
    arguments.day_counter = Some(
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    arguments.payment_convention = Some(@time.Unadjusted)
    @valuation.AbstractPricingEngine::calculate(engine)
    assert_eq(model.recovery_calls, 0)
  })
}

///|
test "Integral CDO engine copies its integration period" {
  let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let discount : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    @time.Date::new(2026, 1, 1),
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  discount_curve.link_to(Some(discount))
  let input_step = @time.Period::new(1, @time.Months)
  let engine = IntegralCDOEngine::new(discount_curve, step_size=input_step)
  input_step.mul_assign(2)
  assert_eq(engine.base().step_size().length(), 1)
  let returned_step = engine.base().step_size()
  returned_step.mul_assign(3)
  assert_eq(engine.base().step_size().length(), 1)
}

///|
test "Integral CDO engine does not observe discount curve changes" {
  let today = @time.Date::new(2026, 1, 1)
  let quote = @quotes.SimpleQuote::new(Some(0.02))
  let quote_handle = @quotes.quote_handle(quote)
  let discount : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    quote_handle,
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount_curve.link_to(Some(discount))
  let engine = IntegralCDOEngine::new(discount_curve)
  let revision = @observe.Observable::node(engine).changed_at()
  quote.set_value(0.03)
  assert_eq(@observe.Observable::node(engine).changed_at(), revision)
}
