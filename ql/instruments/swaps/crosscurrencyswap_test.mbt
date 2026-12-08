///|
struct TerminatedCrossCurrencySwap {
  state : @swaps.CrossCurrencySwap
  updates : Array[Int32]
}

///|
impl @observe.Observable for TerminatedCrossCurrencySwap with fn node(self) {
  @valuation.Instrument::base(self.state).node()
}

///|
impl @valuation.Instrument for TerminatedCrossCurrencySwap with fn base(self) {
  @valuation.Instrument::base(self.state)
}

///|
impl @valuation.Instrument for TerminatedCrossCurrencySwap with fn is_expired(
  _self,
) {
  true
}

///|
impl @valuation.Instrument for TerminatedCrossCurrencySwap with fn setup_expired(
  self,
) {
  @swaps.CrossCurrencySwapSubclass::subclass_setup_expired(self)
}

///|
impl @valuation.Instrument for TerminatedCrossCurrencySwap with fn deep_update(
  self,
) {
  @swaps.CrossCurrencySwapSubclass::subclass_deep_update(self)
}

///|
impl @valuation.Instrument for TerminatedCrossCurrencySwap with fn update(self) {
  self.updates.push(2)
  @valuation.Instrument::set_calculated(self, false)
}

///|
impl @swap.Swap for TerminatedCrossCurrencySwap with fn swap_base(self) {
  @swap.Swap::swap_base(self.state)
}

///|
impl @swaps.CrossCurrencySwapSubclass for TerminatedCrossCurrencySwap with fn cross_currency_swap(
  self,
) {
  self.state
}

///|
struct CrossCurrencyFlow {
  cashflow : @core.CashFlowBase
  payment_date : @time.Date
  updates : Array[Int32]
  leg_index : Int32
}

///|
impl @observe.Observable for CrossCurrencyFlow with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
impl @observe.Event for CrossCurrencyFlow with fn date(self) {
  self.payment_date
}

///|
impl @observe.LazyObjectBehavior for CrossCurrencyFlow with fn base(self) {
  self.cashflow.lazy_base
}

///|
impl @observe.LazyObjectBehavior for CrossCurrencyFlow with fn perform_calculations(
  _self,
) {

}

///|
impl @observe.LazyObjectBehavior for CrossCurrencyFlow with fn deep_update(self) {
  self.updates.push(self.leg_index)
}

///|
impl @core.CashFlow for CrossCurrencyFlow with fn cashflow_base(self) {
  self.cashflow
}

///|
impl @core.CashFlow for CrossCurrencyFlow with fn amount(_self) {
  100.0
}

///|
fn terminated_cross_currency_swap() -> TerminatedCrossCurrencySwap raise @base.QlError {
  let state = @swaps.CrossCurrencySwap::with_number_of_legs(2)
  let payment_date = @time.Date::new(2025, 7, 1)
  let updates = []
  for index in 0..<2 {
    let flow = CrossCurrencyFlow::{
      cashflow: @core.CashFlowBase::new(),
      payment_date,
      updates,
      leg_index: index,
    }
    state.set_leg(index, [flow], index == 0, Default::default())
  }
  { state, updates, }
}

///|
test "each cross-currency reader calculates on the terminated derived swap" {
  @observe.with_saved_settings(() => {
    let evaluation_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let readers : Array[
      (&@swaps.CrossCurrencySwapSubclass, Int32) -> Double raise @base.QlError,
    ] = [
      (swap, index) => {
        @swaps.CrossCurrencySwapSubclass::subclass_in_ccy_leg_npv(swap, index)
      },
      (swap, index) => {
        @swaps.CrossCurrencySwapSubclass::subclass_in_ccy_leg_bps(swap, index)
      },
      (swap, index) => {
        @swaps.CrossCurrencySwapSubclass::subclass_npv_date_discounts(
          swap, index,
        )
      },
    ]
    for read_result in readers {
      let swap = terminated_cross_currency_swap()
      assert_false(@valuation.Instrument::is_expired(swap.state))
      let results = @swaps.CrossCurrencySwapResults::new()
      results.in_ccy_leg_npv = [12.0, 24.0]
      results.in_ccy_leg_bps = [3.0, 6.0]
      results.npv_date_discounts = [0.95, 0.94]
      swap.state.fetch_results(results)
      let invalid = Ok(read_result(swap, 2)) catch { error => Err(error) }
      assert_true(invalid is Err(@base.QlError::Requirement(_)))
      assert_false(@valuation.Instrument::is_calculated(swap))
      assert_eq(read_result(swap, 0), 0.0)
      assert_true(@valuation.Instrument::is_calculated(swap))
    }
  })
}

///|
test "cross-currency deep update reaches each cash flow before the derived swap" {
  let swap = terminated_cross_currency_swap()
  @valuation.Instrument::set_calculated(swap, true)
  let instrument : &@valuation.Instrument = swap
  @valuation.Instrument::deep_update(instrument)
  assert_eq(swap.updates, [0, 1, 2])
  assert_false(@valuation.Instrument::is_calculated(instrument))
}
