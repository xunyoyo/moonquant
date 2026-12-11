///|
priv struct ZeroRateCurveState {
  base : @marketmodels.CurveStateBase
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn base(self) {
  self.base
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn discount_ratio(
  _,
  _,
  _,
) {
  1.0
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn forward_rate(_, _) {
  0.0
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn coterminal_swap_annuity(
  self,
  _,
  start,
) {
  let times = self.base.rate_times()
  times[times.length() - 1] - times[start]
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn coterminal_swap_rate(
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn cm_swap_annuity(
  self,
  _,
  start,
  spanning_forwards,
) {
  let times = self.base.rate_times()
  let end = (start + spanning_forwards).min(times.length() - 1)
  times[end] - times[start]
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn cm_swap_rate(
  _,
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn forward_rates(self) {
  Array::make(self.base.number_of_rates(), 0.0)
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn coterminal_swap_rates(
  self,
) {
  Array::make(self.base.number_of_rates(), 0.0)
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn cm_swap_rates(
  self,
  _,
) {
  Array::make(self.base.number_of_rates(), 0.0)
}

///|
impl @marketmodels.CurveState for ZeroRateCurveState with fn clone(self) {
  self
}

///|
priv struct CollectionFixture {
  evolution : @marketmodels.EvolutionDescription
  state : &@marketmodels.CurveState
  mut path : Int32
  mut step : Int32
}

///|
impl @marketmodels.MarketModelEvolver for CollectionFixture with fn numeraires(
  _,
) {
  [3, 3, 3]
}

///|
impl @marketmodels.MarketModelEvolver for CollectionFixture with fn start_new_path(
  self,
) {
  self.path += 1
  self.step = 0
  1.0
}

///|
impl @marketmodels.MarketModelEvolver for CollectionFixture with fn advance_step(
  self,
) {
  self.step += 1
  1.0
}

///|
impl @marketmodels.MarketModelEvolver for CollectionFixture with fn current_step(
  self,
) {
  self.step
}

///|
impl @marketmodels.MarketModelEvolver for CollectionFixture with fn current_state(
  self,
) {
  self.state
}

///|
impl @marketmodels.MarketModelEvolver for CollectionFixture with fn set_initial_state(
  _,
  _,
) {
  ()
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn suggested_numeraires(
  _,
) {
  [3, 3, 3]
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn evolution(
  self,
) {
  self.evolution
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn possible_cash_flow_times(
  _,
) {
  [1.0, 2.0, 3.0]
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn number_of_products(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn reset(
  _,
) {
  ()
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn next_time_step(
  self,
  _,
  counts,
  flows,
) {
  counts[0] = 1
  let amount = (10 * self.path + self.step).to_double()
  flows[0][0] = @marketmodels.CashFlow::new(self.step - 1, amount)
  self.step == self.path + 2
}

///|
impl @marketmodels.MarketModelMultiProduct for CollectionFixture with fn clone(
  self,
) {
  let copy : CollectionFixture = { ..self, }
  copy
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn number_of_exercises(
  _,
) {
  2
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn number_of_data(
  _,
) {
  [1, 1]
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn evolution(
  self,
) {
  self.evolution
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn next_step(
  _,
  _,
) {
  ()
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn reset(
  _,
) {
  ()
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn is_exercise_time(
  _,
) {
  [false, true, true]
}

///|
impl @callability.MarketModelNodeDataProvider for CollectionFixture with fn values(
  self,
  _,
  output,
) {
  output.clear()
  output.push(self.step.to_double())
}

///|
test "collectNodeData keeps paths independent and retains values in invalid nodes" {
  let times = [1.0, 2.0, 3.0, 4.0]
  let state : ZeroRateCurveState = {
    base: @marketmodels.CurveStateBase::new(times),
  }
  let fixture : CollectionFixture = {
    evolution: @marketmodels.EvolutionDescription::new(times),
    state,
    path: -1,
    step: 0,
  }
  let rebate = @callability.NothingExerciseValue::new(times, is_exercise_time=[
    false, true, true,
  ])
  let control = @callability.NothingExerciseValue::new(times, is_exercise_time=[])
  let data = []
  @callability.collectNodeData(
    fixture, fixture, fixture, rebate, control, 2, data,
  )
  assert_eq(data.length(), 3)
  assert_eq(data[0][0].cumulated_cash_flows, 1.0)
  assert_eq(data[0][1].cumulated_cash_flows, 11.0)
  assert_eq(data[1][0].cumulated_cash_flows, 2.0)
  assert_eq(data[1][1].cumulated_cash_flows, 12.0)
  assert_false(data[2][0].is_valid)
  assert_true(data[2][1].is_valid)
  assert_eq(data[2][1].cumulated_cash_flows, 13.0)
  assert_eq(data[2][1].values, [3.0])
  data[2][0].set_values([9.0])
  fixture.path = -1
  @callability.collectNodeData(
    fixture, fixture, fixture, rebate, control, 1, data,
  )
  assert_eq(data[2].length(), 1)
  assert_false(data[2][0].is_valid)
  assert_eq(data[2][0].values, [9.0])
}
