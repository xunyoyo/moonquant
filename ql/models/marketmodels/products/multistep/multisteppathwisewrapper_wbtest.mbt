///|
struct WrapperPathwiseFixture {
  products : Int32
  slots : Int32
  mut step : Int32
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn suggested_numeraires(
  _self,
) {
  [0]
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn evolution(
  _self,
) {
  @marketmodels.EvolutionDescription::default()
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn possible_cash_flow_times(
  _self,
) {
  [0.5, 1.0]
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn number_of_products(
  self,
) {
  self.products
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  self.slots
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn already_deflated(
  _self,
) {
  true
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn reset(
  self,
) {
  self.step = 0
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn next_time_step(
  self,
  _state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  for i in 0..<self.products {
    number_cash_flows_this_step[i] = self.slots
    for j in 0..<self.slots {
      let cash_flow = cash_flows_generated[i][j]
      cash_flow.amount[0] = 10.0 * (i + j + self.step + 1).to_double()
      if self.step == 0 {
        cash_flows_generated[i][j] = @marketmodels.PathwiseCashFlow::new(
          1,
          cash_flow.amount,
        )
      }
    }
  }
  self.step += 1
  true
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for WrapperPathwiseFixture with fn clone(
  self,
) {
  let cloned : WrapperPathwiseFixture = {
    products: self.products,
    slots: self.slots,
    step: self.step,
  }
  cloned as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
fn wrapper_test_cash_flows(
  products : Int32,
  slots : Int32,
) -> Array[Array[@marketmodels.CashFlow]] {
  Array::makei(products, _ => {
    Array::makei(slots, _ => @marketmodels.CashFlow::new(0, 0.0))
  })
}

///|
test "MultiProductPathwiseWrapper allocates independent cash flow rows and slots" {
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0])
  let inner : WrapperPathwiseFixture = { products: 2, slots: 1, step: 0, }
  let wrapper = MultiProductPathwiseWrapper::new(
    inner as &@marketmodels.MarketModelPathwiseMultiProduct,
  )
  let number_cash_flows = [0, 0]
  let cash_flows = wrapper_test_cash_flows(2, 1)
  ignore(wrapper.next_time_step(state, number_cash_flows, cash_flows))
  assert_eq(cash_flows[0][0].amount(), 10.0)
  assert_eq(cash_flows[1][0].amount(), 20.0)

  let slot_inner : WrapperPathwiseFixture = { products: 1, slots: 2, step: 0, }
  let slot_wrapper = MultiProductPathwiseWrapper::new(
    slot_inner as &@marketmodels.MarketModelPathwiseMultiProduct,
  )
  let slot_counts = [0]
  let slot_cash_flows = wrapper_test_cash_flows(1, 2)
  ignore(slot_wrapper.next_time_step(state, slot_counts, slot_cash_flows))
  assert_eq(slot_cash_flows[0][0].amount(), 10.0)
  assert_eq(slot_cash_flows[0][1].amount(), 20.0)
}

///|
test "MultiProductPathwiseWrapper owns and resets its cloned path state" {
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0])
  let inner : WrapperPathwiseFixture = { products: 1, slots: 1, step: 0, }
  let inner_view = inner as &@marketmodels.MarketModelPathwiseMultiProduct
  let first = MultiProductPathwiseWrapper::new(inner_view)
  let second = MultiProductPathwiseWrapper::new(inner_view)
  let first_counts = [0]
  let second_counts = [0]
  let first_flows = wrapper_test_cash_flows(1, 1)
  let second_flows = wrapper_test_cash_flows(1, 1)

  ignore(first.next_time_step(state, first_counts, first_flows))
  ignore(second.next_time_step(state, second_counts, second_flows))
  assert_eq(first_flows[0][0].amount(), 10.0)
  assert_eq(second_flows[0][0].amount(), 10.0)

  first.reset()
  ignore(second.next_time_step(state, second_counts, second_flows))
  ignore(first.next_time_step(state, first_counts, first_flows))
  assert_eq(second_flows[0][0].amount(), 20.0)
  assert_eq(first_flows[0][0].amount(), 10.0)
  assert_eq(inner.step, 0)
}

///|
test "MultiProductPathwiseWrapper clone preserves path and cash flow buffer state" {
  let state = @curvestates.CoterminalSwapCurveState::new([0.5, 1.0])
  let inner : WrapperPathwiseFixture = { products: 1, slots: 1, step: 0, }
  let wrapper = MultiProductPathwiseWrapper::new(
    inner as &@marketmodels.MarketModelPathwiseMultiProduct,
  )
  let counts = [0]
  let flows = wrapper_test_cash_flows(1, 1)
  ignore(wrapper.next_time_step(state, counts, flows))
  let cloned = wrapper.clone()
  let cloned_counts = [0]
  let cloned_flows = wrapper_test_cash_flows(1, 1)

  ignore(wrapper.next_time_step(state, counts, flows))
  ignore(
    @marketmodels.MarketModelMultiProduct::next_time_step(
      cloned, state, cloned_counts, cloned_flows,
    ),
  )
  assert_eq(flows[0][0].time_index(), 1)
  assert_eq(cloned_flows[0][0].time_index(), 1)
  assert_eq(flows[0][0].amount(), 20.0)
  assert_eq(cloned_flows[0][0].amount(), 20.0)
}
