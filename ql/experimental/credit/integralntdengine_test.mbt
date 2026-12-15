///|
priv struct NtdEngineProbeLossModel {
  base : DefaultLossModelBase
  probability_failure_date : @time.Date?
}

///|
impl @observe.Observable for NtdEngineProbeLossModel with fn node(self) {
  self.base.node()
}

///|
impl DefaultLossModel for NtdEngineProbeLossModel with fn default_loss_model_base(
  self,
) {
  self.base
}

///|
impl DefaultLossModel for NtdEngineProbeLossModel with fn reset_model(_self) {
  ()
}

///|
impl DefaultLossModel for NtdEngineProbeLossModel with fn probAtLeastNEvents(
  self,
  _order,
  date,
) raise @base.QlError {
  if self.probability_failure_date == Some(date) {
    @base.ql_fail("NTD payment-date probability probe")
  }
  0.0
}

///|
impl DefaultLossModel for NtdEngineProbeLossModel with fn expectedRecovery(
  _self,
  _date,
  _name,
  _key,
) raise @base.QlError {
  @base.ql_fail("NTD start-date recovery probe")
}

///|
fn ntd_engine_with_premium_leg(
  basket : Basket,
  reference_date : @time.Date,
  premium_leg : Array[&@core.CashFlow],
) -> IntegralNtdEngine raise @base.QlError {
  let discount : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date,
    0.0,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount_curve.link_to(Some(discount))
  let engine = IntegralNtdEngine::new(
    @time.Period::new(1, @time.Months),
    discount_curve,
  )
  let arguments = @credit.NthToDefaultEngine::core(engine).get_arguments()
  arguments.basket = Some(basket)
  arguments.side = Some(@base.Seller)
  arguments.premium_leg = premium_leg
  arguments.ntd_order = Some(1)
  arguments.notional = Some(100.0)
  arguments.premium_rate = Some(0.05)
  arguments.upfront_rate = Some(0.0)
  engine
}

///|
test "Integral NTD runs its initial integration date after payment-date filtering" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 7, 1)
    let (basket, _, _) = base_correlation_loss_model_fixture()
    @observe.Settings::set(evaluation_date=Some(today))
    let probe : NtdEngineProbeLossModel = {
      base: DefaultLossModelBase::new(),
      probability_failure_date: None,
    }
    basket.setLossModel(Some(probe))
    let paid_cashflow = @core.SimpleCashFlow::new(
      1.0,
      @time.Date::new(2026, 6, 30),
    )
    let coupon = @core.FixedRateCoupon::new(
      @time.Date::new(2026, 7, 2),
      100.0,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      @time.Date::new(2026, 6, 1),
      @time.Date::new(2026, 6, 30),
    )
    let discount : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today,
      0.02,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount_curve.link_to(Some(discount))
    let engine = IntegralNtdEngine::new(
      @time.Period::new(1, @time.Months),
      discount_curve,
    )
    let arguments = @credit.NthToDefaultEngine::core(engine).get_arguments()
    arguments.basket = Some(basket)
    arguments.side = Some(@base.Seller)
    arguments.premium_leg = [paid_cashflow, coupon]
    arguments.ntd_order = Some(1)
    arguments.notional = Some(100.0)
    arguments.premium_rate = Some(0.05)
    arguments.upfront_rate = Some(0.0)
    let result : Result[Unit, @base.QlError] = Ok(
      @base.ql_wrap(fn() raise {
        @valuation.AbstractPricingEngine::calculate(engine)
      }),
    ) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Failure("NTD start-date recovery probe")),
    )
  })
}

///|
test "Integral NTD evaluates the payment probability and premium before requiring a fixed-rate coupon" {
  @observe.with_saved_settings(fn() raise {
    let reference_date = @time.Date::new(2026, 7, 1)
    let payment_date = @time.Date::new(2026, 7, 2)
    let (basket, _, _) = base_correlation_loss_model_fixture()
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2026, 7, 3)))
    let paid_cashflow = @core.SimpleCashFlow::new(1.0, payment_date)
    let next_coupon = @core.FixedRateCoupon::new(
      @time.Date::new(2026, 8, 2),
      100.0,
      0.05,
      @daycounters.Actual365Fixed::new().to_day_counter(),
      payment_date,
      @time.Date::new(2026, 8, 2),
    )
    let engine = ntd_engine_with_premium_leg(basket, reference_date, [
      paid_cashflow, next_coupon,
    ])
    let core = @credit.NthToDefaultEngine::core(engine)

    for
      (failure_date, expected_error, expected_premium) in [
        (Some(payment_date), "NTD payment-date probability probe", 0.0),
        (
          None,
          "nth-to-default premium cash flow on \{payment_date} is not a fixed-rate coupon",
          1.0,
        ),
      ] {
      let probe : NtdEngineProbeLossModel = {
        base: DefaultLossModelBase::new(),
        probability_failure_date: failure_date,
      }
      basket.setLossModel(Some(probe))
      @valuation.AbstractPricingEngine::reset(engine)
      let result = Ok(@valuation.AbstractPricingEngine::calculate(engine)) catch {
        error => Err(error)
      }
      guard result is Err(@base.QlError::Failure(message)) else {
        fail("expected a QuantLib failure")
      }
      assert_eq(message, expected_error)
      assert_eq(core.get_results().premium_value, Some(expected_premium))
    }
  })
}

///|
test "Integral NTD checks the first coupon for upfront even before the curve reference date" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 7, 1)
    let payment_date = @time.Date::new(2026, 7, 2)
    let reference_date = @time.Date::new(2026, 7, 3)
    let (basket, _, _) = base_correlation_loss_model_fixture()
    @observe.Settings::set(evaluation_date=Some(today))
    let first_cashflow = @core.SimpleCashFlow::new(1.0, payment_date)
    let engine = ntd_engine_with_premium_leg(basket, reference_date, [
      first_cashflow,
    ])
    let result = Ok(@valuation.AbstractPricingEngine::calculate(engine)) catch {
      error => Err(error)
    }
    assert_true(
      result
      is Err(
        @base.QlError::Failure(
          "nth-to-default upfront requires a first fixed-rate coupon",
        ),
      ),
    )
  })
}

///|
test "Integral NTD engine copies its integration period" {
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
  let engine = IntegralNtdEngine::new(input_step, discount_curve)
  input_step.mul_assign(2)
  assert_eq(engine.base().integration_step_size().length(), 1)
  let returned_step = engine.base().integration_step_size()
  returned_step.mul_assign(3)
  assert_eq(engine.base().integration_step_size().length(), 1)
}

///|
test "Integral NTD engine does not observe discount curve changes" {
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
  let engine = IntegralNtdEngine::new(
    @time.Period::new(1, @time.Months),
    discount_curve,
  )
  let revision = @observe.Observable::node(engine).changed_at()
  quote.set_value(0.03)
  assert_eq(@observe.Observable::node(engine).changed_at(), revision)
}
