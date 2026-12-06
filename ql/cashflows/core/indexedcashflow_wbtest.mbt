///|
struct CashFlowTestIndex {
  node : @observe.Node
  base_date : @time.Date
  override_base_date : @time.Date
  mut final_fixing : Double
}

///|
impl @observe.Observable for CashFlowTestIndex with fn node(self) {
  self.node
}

///|
impl @curvebase.Index for CashFlowTestIndex with fn name(_self) {
  "CashFlowTestIndex"
}

///|
impl @curvebase.Index for CashFlowTestIndex with fn fixing_calendar(_self) {
  @time.Calendar::new(implementation=Some(@time.NullCalendar::new()))
}

///|
impl @curvebase.Index for CashFlowTestIndex with fn is_valid_fixing_date(
  _self,
  _date,
) {
  true
}

///|
impl @curvebase.Index for CashFlowTestIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ : Bool = false,
) {
  ignore(forecast_todays_fixing)
  if date == self.base_date {
    80.0
  } else if date == self.override_base_date {
    100.0
  } else {
    self.final_fixing
  }
}

///|
struct ContractFixing {
  base_fixing : Double
}

///|
impl IndexedCashFlowOverrides for ContractFixing with fn base_fixing(
  self,
  _flow,
) raise @base.QlError {
  self.base_fixing
}

///|
impl IndexedCashFlowOverrides for ContractFixing with fn notional(_self, _flow) {
  100.0
}

///|
struct ContractBaseDate {
  base_date : @time.Date
}

///|
impl IndexedCashFlowOverrides for ContractBaseDate with fn notional(
  _self,
  _flow,
) {
  100.0
}

///|
impl IndexedCashFlowOverrides for ContractBaseDate with fn base_date(
  self,
  _flow,
) {
  self.base_date
}

///|
test "indexed cash flow honors overrides and freezes both amount entry points" {
  let base_date = @time.Date::new(2025, 1, 1)
  let fixing_date = @time.Date::new(2025, 7, 1)
  let index : CashFlowTestIndex = {
    node: @observe.Node::new(),
    base_date,
    override_base_date: @time.Date::new(2025, 4, 1),
    final_fixing: 110.0,
  }
  let flow = IndexedCashFlow::new(
    200.0,
    index,
    base_date,
    fixing_date,
    fixing_date,
    overrides=ContractFixing::{ base_fixing: 100.0, },
  )
  let cashflow : &CashFlow = flow
  assert_eq(flow.base_fixing(), 100.0)
  assert_eq(flow.notional(), 100.0)
  assert_true((flow.amount() - 110.0).abs() < 1.0e-12)
  index.final_fixing = 120.0
  index.node.touch()
  @observe.LazyObjectBehavior::freeze(flow)
  assert_true((flow.amount() - 110.0).abs() < 1.0e-12)
  assert_true((cashflow.amount() - 110.0).abs() < 1.0e-12)
  CashFlow::perform_calculations(cashflow)
  assert_true((cashflow.amount() - 120.0).abs() < 1.0e-12)
  @observe.LazyObjectBehavior::unfreeze(flow)
  index.final_fixing = 130.0
  index.node.touch()
  assert_true((flow.amount() - 130.0).abs() < 1.0e-12)
}

///|
test "indexed cash flow default base fixing uses the overridden base date" {
  let constructed_base_date = @time.Date::new(2025, 1, 1)
  let overridden_base_date = @time.Date::new(2025, 4, 1)
  let fixing_date = @time.Date::new(2025, 7, 1)
  let index : CashFlowTestIndex = {
    node: @observe.Node::new(),
    base_date: constructed_base_date,
    override_base_date: overridden_base_date,
    final_fixing: 110.0,
  }
  let flow = IndexedCashFlow::new(
    100.0,
    index,
    constructed_base_date,
    fixing_date,
    fixing_date,
    overrides=ContractBaseDate::{ base_date: overridden_base_date, },
  )
  assert_eq(flow.base_date(), overridden_base_date)
  assert_eq(flow.base_fixing(), 100.0)
  assert_true((flow.amount() - 110.0).abs() < 1.0e-12)
}
