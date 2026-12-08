///|
struct DeepUpdateCashFlow {
  cashflow : @core.CashFlowBase
  date_ : @time.Date
  mut deep_update_count : Int32
}

///|
struct RaisingSetupSwap {
  base : SwapBase
}

///|
struct SetupErrorTestEngine {
  engine : @valuation.GenericEngine[SwapArguments, SwapResults]
}

///|
impl @observe.Observable for SetupErrorTestEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
impl @valuation.AbstractPricingEngine for SetupErrorTestEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
impl @valuation.AbstractPricingEngine for SetupErrorTestEngine with fn calculate(
  _self,
) raise {

}

///|
impl SwapEngine for SetupErrorTestEngine with fn core(self) {
  self.engine
}

///|
impl @observe.Observable for RaisingSetupSwap with fn node(self) {
  self.base.instrument().node()
}

///|
impl @valuation.Instrument for RaisingSetupSwap with fn base(self) {
  self.base.instrument()
}

///|
impl @valuation.Instrument for RaisingSetupSwap with fn is_expired(_self) {
  false
}

///|
impl Swap for RaisingSetupSwap with fn swap_base(self) {
  self.base
}

///|
impl Swap for RaisingSetupSwap with fn setup_arguments(_self, _arguments) raise {
  @base.ql_fail("historical fixing unavailable")
}

///|
impl @observe.Observable for DeepUpdateCashFlow with fn node(self) {
  self.cashflow.lazy_base.node()
}

///|
impl @observe.Event for DeepUpdateCashFlow with fn date(self) {
  self.date_
}

///|
impl @observe.LazyObjectBehavior for DeepUpdateCashFlow with fn base(self) {
  self.cashflow.lazy_base
}

///|
impl @observe.LazyObjectBehavior for DeepUpdateCashFlow with fn perform_calculations(
  _self,
) {

}

///|
impl @observe.LazyObjectBehavior for DeepUpdateCashFlow with fn deep_update(
  self,
) {
  self.deep_update_count += 1
}

///|
impl @core.CashFlow for DeepUpdateCashFlow with fn cashflow_base(self) {
  self.cashflow
}

///|
impl @core.CashFlow for DeepUpdateCashFlow with fn amount(_self) {
  0.0
}

///|
test "swap deep update dispatches to every cash flow" {
  let date = @time.Date::new(2025, 1, 1)
  let first : DeepUpdateCashFlow = {
    cashflow: @core.CashFlowBase::new(),
    date_: date,
    deep_update_count: 0,
  }
  let second : DeepUpdateCashFlow = {
    cashflow: @core.CashFlowBase::new(),
    date_: date,
    deep_update_count: 0,
  }
  let legs : Array[@core.Leg] = [
    [first as &@core.CashFlow],
    [second as &@core.CashFlow],
  ]
  let swap = SwapBase::with_legs(legs, [true, false])

  @valuation.Instrument::deep_update(swap)

  assert_eq(first.deep_update_count, 1)
  assert_eq(second.deep_update_count, 1)
}

///|
test "swap setup argument errors reach the NPV caller" {
  let swap = RaisingSetupSwap::{
    base: SwapBase::with_legs([[], []], [true, false]),
  }
  let engine = SetupErrorTestEngine::{
    engine: @valuation.GenericEngine::new(
      SwapArguments::new(),
      SwapResults::new(),
    ),
  }
  set_swap_pricing_engine(swap, engine)

  let result = Ok(@valuation.Instrument::npv(swap)) catch {
    error => Err(error)
  }

  assert_true(result is Err(@base.Failure("historical fixing unavailable")))
}
