///|
struct TestSwapEngine {
  engine : @valuation.GenericEngine[SwapArguments, SwapResults]
}

///|
impl @observe.Observable for TestSwapEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
impl @valuation.AbstractPricingEngine for TestSwapEngine with fn reset(self) {
  self.engine.reset()
}

///|
impl @valuation.AbstractPricingEngine for TestSwapEngine with fn calculate(self) {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let leg_npv = arguments.payer.map(sign => sign * 50.0)
  results.leg_npv = leg_npv
  results.end_discounts = [0.95, 0.94]
  results.npv_date_discount = Some(1.0)
  results.instrument_results.set_values(value=leg_npv[0] + leg_npv[1])
}

///|
impl @swapbase.SwapEngine for TestSwapEngine with fn core(self) {
  self.engine
}

///|
test "swap engine results, omitted results and expiry" {
  @observe.with_saved_settings(() => {
    let evaluation_date = @time.Date::new(2025, 1, 1)
    let first_date = @time.Date::new(2025, 7, 1)
    let last_date = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let first = @core.SimpleCashFlow::new(50.0, first_date)
    let last = @core.SimpleCashFlow::new(50.0, last_date)
    let legs : Array[@core.Leg] = [
      [first as &@core.CashFlow],
      [last as &@core.CashFlow],
    ]
    let swap = SwapBase::with_legs(legs, [true, false])
    legs[0].clear()
    Swap::legs(swap)[1].clear()
    assert_true(Swap::payer(swap, 0))
    assert_false(Swap::payer(swap, 1))
    assert_true(Swap::start_date(swap) == first_date)
    assert_true(Swap::maturity_date(swap) == last_date)
    let engine = {
      engine: @valuation.GenericEngine::new(
        SwapArguments::new(),
        SwapResults::new(),
      ),
    }
    set_swap_pricing_engine(swap, engine)
    assert_eq(@valuation.Instrument::npv(swap), 0.0)
    assert_eq(Swap::leg_npv(swap, 0), -50.0)
    assert_eq(Swap::end_discounts(swap, 1), 0.94)
    assert_eq(Swap::npv_date_discount(swap), 1.0)
    let missing = Ok(Swap::leg_bps(swap, 0)) catch { error => Err(error) }
    assert_true(missing is Err(@base.Requirement("result not available")))
    @observe.Settings::set(
      evaluation_date=Some(last_date),
      include_todays_cash_flows=Some(true),
    )
    assert_false(@valuation.Instrument::is_expired(swap))
    @observe.Settings::set(
      evaluation_date=Some(last_date),
      include_todays_cash_flows=Some(false),
    )
    assert_true(@valuation.Instrument::is_expired(swap))
    assert_eq(Swap::leg_npv(swap, 0), 0.0)
    assert_eq(Swap::leg_bps(swap, 0), 0.0)
    assert_eq(Swap::start_discounts(swap, 1), 0.0)
    assert_eq(Swap::end_discounts(swap, 1), 0.0)
    assert_eq(Swap::npv_date_discount(swap), 0.0)
  })
}
