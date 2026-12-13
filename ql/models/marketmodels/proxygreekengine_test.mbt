///|
priv struct ProxyTestCurve {
  base : @marketmodels.CurveStateBase
  discounts : Array[Double]
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn base(self) {
  self.base
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn discount_ratio(
  self,
  begin,
  end,
) {
  self.discounts[begin] / self.discounts[end]
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn forward_rate(_, _) {
  abort("unexpected forward rate request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn coterminal_swap_annuity(
  _,
  _,
  _,
) {
  abort("unexpected coterminal swap annuity request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn coterminal_swap_rate(
  _,
  _,
) {
  abort("unexpected coterminal swap rate request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn cm_swap_annuity(
  _,
  _,
  _,
  _,
) {
  abort("unexpected constant maturity swap annuity request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn cm_swap_rate(_, _, _) {
  abort("unexpected constant maturity swap rate request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn forward_rates(_) {
  abort("unexpected forward rates request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn coterminal_swap_rates(
  _,
) {
  abort("unexpected coterminal swap rates request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn cm_swap_rates(_, _) {
  abort("unexpected constant maturity swap rates request")
}

///|
impl @marketmodels.CurveState for ProxyTestCurve with fn clone(self) {
  self
}

///|
priv struct ProxyTestEvolver {
  curve : ProxyTestCurve
  start_weight : Double
  mut step : Int32
  mut constraint_updates : Int32
}

///|
impl @marketmodels.MarketModelEvolver for ProxyTestEvolver with fn numeraires(_) {
  [0, 1, 2]
}

///|
impl @marketmodels.MarketModelEvolver for ProxyTestEvolver with fn start_new_path(
  self,
) {
  self.step = 0
  self.start_weight
}

///|
impl @marketmodels.MarketModelEvolver for ProxyTestEvolver with fn advance_step(
  self,
) {
  self.step += 1
  if self.step == 1 {
    1.0
  } else {
    0.5
  }
}

///|
impl @marketmodels.MarketModelEvolver for ProxyTestEvolver with fn current_step(
  self,
) {
  self.step
}

///|
impl @marketmodels.MarketModelEvolver for ProxyTestEvolver with fn current_state(
  self,
) {
  self.curve
}

///|
impl @marketmodels.MarketModelEvolver for ProxyTestEvolver with fn set_initial_state(
  _,
  _,
) {
  abort("unexpected initial state reset")
}

///|
impl @marketmodels.ConstrainedEvolver for ProxyTestEvolver with fn setConstraintType(
  _,
  _,
  _,
) {
  abort("unexpected constraint type reset")
}

///|
impl @marketmodels.ConstrainedEvolver for ProxyTestEvolver with fn setThisConstraint(
  self,
  rates,
  active,
) {
  @base.ql_require(
    rates.to_owned() == [2.0, 6.0, 0.0] &&
    active.to_owned() == [true, true, false],
    "constraints must contain the base path's realized swap rates",
  )
  self.constraint_updates += 1
}

///|
priv struct ProxyTestProduct {
  evolution : @marketmodels.EvolutionDescription
  mut step : Int32
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn suggested_numeraires(
  _,
) {
  [0, 1, 2]
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn evolution(
  self,
) {
  self.evolution
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn possible_cash_flow_times(
  _,
) {
  [1.0, 1.5]
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn number_of_products(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn reset(
  self,
) {
  self.step = 0
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn next_time_step(
  self,
  _,
  counts,
  cash_flows,
) {
  counts[0] = 1
  let amount = if self.step == 0 { 4.0 } else { 8.0 }
  cash_flows[0][0] = @marketmodels.CashFlow::new(self.step, amount)
  self.step += 1
  self.step == 2
}

///|
impl @marketmodels.MarketModelMultiProduct for ProxyTestProduct with fn clone(
  self,
) {
  let copy = { evolution: self.evolution, step: self.step, }
  copy
}

///|
test "proxy greeks use realized constraints, path weights and difference weights" {
  let times = [0.5, 1.0, 1.5, 2.0]
  let curve = {
    base: @marketmodels.CurveStateBase::new(times),
    discounts: [1.0, 0.5, 0.125, 0.0625],
  }
  let base_path = { curve, start_weight: 2.0, step: 0, constraint_updates: 0, }
  let down = { curve, start_weight: 1.0, step: 0, constraint_updates: 0, }
  let up = { curve, start_weight: 4.0, step: 0, constraint_updates: 0, }
  let product = {
    evolution: @marketmodels.EvolutionDescription::new(times),
    step: 0,
  }
  let engine = @marketmodels.ProxyGreekEngine::new(
    base_path,
    [[down, up]],
    [[[0.0, -1.0, 1.0], [-2.0, 1.0, 1.0]]],
    [0, 1, 2],
    [1, 2, 3],
    product,
    0.5,
  )
  let values = [0.0]
  let modified = [[[0.0], [0.0]]]
  engine.singlePathValues(values, modified)
  // The numeraire change doubles the portfolio principal after step zero.
  assert_eq(values, [2.5])
  assert_eq(modified, [[[1.25], [5.0]]])

  let stats = @statistics.SequenceStatisticsInc::new()
  let delta = @statistics.SequenceStatisticsInc::new()
  let gamma = @statistics.SequenceStatisticsInc::new()
  engine.multiplePathValues(stats, [[delta, gamma]], 2)
  assert_eq(stats.samples(), 2)
  assert_eq(stats.weightSum(), 2.0)
  assert_eq(stats.mean(), [2.5])
  assert_eq(delta.mean(), [3.75])
  assert_eq(gamma.mean(), [1.25])
  assert_eq(down.constraint_updates, 3)
  assert_eq(up.constraint_updates, 3)
  assert_eq(product.step, 0)
}
