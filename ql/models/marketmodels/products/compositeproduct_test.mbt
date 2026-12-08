///|
test "composite checked accessors fail before finalize" {
  let composite = composite_test_fixture()

  let evolution = Ok(composite.evolution_checked()) catch {
    error => Err(error)
  }
  match evolution {
    Err(error) => assert_eq(error.message(), "composite not finalized")
    Ok(_) => fail("evolution_checked should fail before finalize")
  }

  let numeraires = Ok(composite.suggested_numeraires_checked()) catch {
    error => Err(error)
  }
  match numeraires {
    Err(error) => assert_eq(error.message(), "composite not finalized")
    Ok(_) => fail("suggested_numeraires_checked should fail before finalize")
  }

  let cash_flow_times = Ok(composite.possible_cash_flow_times_checked()) catch {
    error => Err(error)
  }
  match cash_flow_times {
    Err(error) => assert_eq(error.message(), "composite not finalized")
    Ok(_) =>
      fail("possible_cash_flow_times_checked should fail before finalize")
  }
}

///|
test "composite accessors match checked accessors after finalize" {
  let composite = composite_test_fixture()
  let component : &@marketmodels.MarketModelMultiProduct = CompositeTestProduct::{
    evolution_description: @marketmodels.EvolutionDescription::new([
      0.5, 1.0, 1.5,
    ]),
    cash_flow_times: [1.5],
    number_of_products: 1,
  }
  composite.add(component)
  composite.finalize()

  let checked_evolution = composite.evolution_checked()
  let trait_evolution = @marketmodels.MarketModelMultiProduct::evolution(
    composite,
  )
  assert_eq(
    checked_evolution.evolution_times(),
    trait_evolution.evolution_times(),
  )
  assert_eq(
    composite.suggested_numeraires_checked(),
    @marketmodels.MarketModelMultiProduct::suggested_numeraires(composite),
  )
  assert_eq(
    composite.possible_cash_flow_times_checked(),
    @marketmodels.MarketModelMultiProduct::possible_cash_flow_times(composite),
  )
}

///|
test "composite allocates independent cash-flow rows" {
  let composite = composite_test_fixture()
  let component : &@marketmodels.MarketModelMultiProduct = CompositeTestProduct::{
    evolution_description: @marketmodels.EvolutionDescription::new([
      0.5, 1.0, 1.5,
    ]),
    cash_flow_times: [1.5],
    number_of_products: 2,
  }
  composite.add(component)
  composite.finalize()

  let cash_flows = composite.base().components[0].cashflows
  cash_flows[0][0] = @marketmodels.CashFlow::new(0, 10.0)
  cash_flows[1][0] = @marketmodels.CashFlow::new(0, 20.0)
  assert_eq(cash_flows[0][0].amount(), 10.0)
  assert_eq(cash_flows[1][0].amount(), 20.0)
}

///|
test "multiproduct composite clone has independent child state" {
  let component : &@marketmodels.MarketModelMultiProduct = CompositeTestTwoStepProduct::{
    evolution_description: @marketmodels.EvolutionDescription::new([
      0.5, 1.0, 1.5,
    ]),
    step: 0,
  }
  let composite = MultiProductComposite::new()
  MarketModelComposite::add(composite, component)
  MarketModelComposite::finalize(composite)
  let product : &@marketmodels.MarketModelMultiProduct = composite
  assert_composite_clone_starts_from_first_step(product)
}

///|
test "singleproduct composite clone has independent child state" {
  let component : &@marketmodels.MarketModelMultiProduct = CompositeTestTwoStepProduct::{
    evolution_description: @marketmodels.EvolutionDescription::new([
      0.5, 1.0, 1.5,
    ]),
    step: 0,
  }
  let composite = SingleProductComposite::new()
  MarketModelComposite::add(composite, component)
  MarketModelComposite::finalize(composite)
  let product : &@marketmodels.MarketModelMultiProduct = composite
  assert_composite_clone_starts_from_first_step(product)
}

///|
fn assert_composite_clone_starts_from_first_step(
  original : &@marketmodels.MarketModelMultiProduct,
) -> Unit raise {
  original.reset()
  let cloned = original.clone()
  let state_base = @marketmodels.CurveStateBase::new([0.5, 1.0, 1.5])
  let state : &@marketmodels.CurveState = CompositeTestCurveState::{
    state_base,
  }

  let original_output = composite_test_next_cash_flow(original, state)
  assert_eq(original_output, (false, 10.0))

  let clone_output = composite_test_next_cash_flow(cloned, state)
  assert_eq(clone_output, (false, 10.0))
}

///|
fn composite_test_next_cash_flow(
  product : &@marketmodels.MarketModelMultiProduct,
  state : &@marketmodels.CurveState,
) -> (Bool, Double) raise {
  let product_count = product.number_of_products()
  let counts = Array::make(product_count, 0)
  let capacity = product.max_number_of_cash_flows_per_product_per_step()
  let cash_flows = Array::make(
    product_count,
    Array::make(capacity, @marketmodels.CashFlow::new(0, 0.0)),
  )
  let done = product.next_time_step(state, counts, cash_flows)
  (done, cash_flows[0][0].amount())
}

///|
struct CompositeTestTwoStepProduct {
  evolution_description : @marketmodels.EvolutionDescription
  mut step : Int32
}

///|
struct CompositeTestCurveState {
  state_base : @marketmodels.CurveStateBase
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn base(self) {
  self.state_base
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn discount_ratio(
  _,
  _,
  _,
) {
  1.0
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn forward_rate(
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn coterminal_swap_annuity(
  _,
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn coterminal_swap_rate(
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn cm_swap_annuity(
  _,
  _,
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn cm_swap_rate(
  _,
  _,
  _,
) {
  0.0
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn forward_rates(
  _,
) {
  []
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn coterminal_swap_rates(
  _,
) {
  []
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn cm_swap_rates(
  _,
  _,
) {
  []
}

///|
impl @marketmodels.CurveState for CompositeTestCurveState with fn clone(self) {
  let clone : &@marketmodels.CurveState = CompositeTestCurveState::{
    state_base: self.state_base,
  }
  clone
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn evolution(
  self,
) {
  self.evolution_description
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn suggested_numeraires(
  _,
) {
  [1, 2]
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn possible_cash_flow_times(
  _,
) {
  [1.0, 1.5]
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn number_of_products(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn reset(
  self,
) {
  self.step = 0
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn next_time_step(
  self,
  _,
  counts,
  cash_flows,
) {
  let amount = if self.step == 0 { 10.0 } else { 20.0 }
  counts[0] = 1
  cash_flows[0][0] = @marketmodels.CashFlow::new(self.step, amount)
  self.step += 1
  self.step == 2
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestTwoStepProduct with fn clone(
  self,
) {
  let cloned : &@marketmodels.MarketModelMultiProduct = CompositeTestTwoStepProduct::{
    evolution_description: self.evolution_description,
    step: self.step,
  }
  cloned
}

///|
struct CompositeTestComposite {
  composite_base : MarketModelCompositeBase
}

///|
fn composite_test_fixture() -> &MarketModelComposite {
  let composite : &MarketModelComposite = CompositeTestComposite::{
    composite_base: MarketModelCompositeBase::new(),
  }
  composite
}

///|
impl MarketModelComposite for CompositeTestComposite with fn base(self) {
  self.composite_base
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn evolution(
  self,
) {
  MarketModelComposite::composite_evolution(self)
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn suggested_numeraires(
  self,
) {
  MarketModelComposite::composite_suggested_numeraires(self)
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn possible_cash_flow_times(
  self,
) {
  MarketModelComposite::composite_possible_cash_flow_times(self)
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn reset(
  self,
) {
  MarketModelComposite::composite_reset(self)
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn number_of_products(
  _,
) {
  0
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  0
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn next_time_step(
  _,
  _,
  _,
  _,
) {
  true
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestComposite with fn clone(
  _,
) {
  let copy : &@marketmodels.MarketModelMultiProduct = CompositeTestComposite::{
    composite_base: MarketModelCompositeBase::new(),
  }
  copy
}

///|
struct CompositeTestProduct {
  evolution_description : @marketmodels.EvolutionDescription
  cash_flow_times : Array[Double]
  number_of_products : Int32
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn evolution(
  self,
) {
  self.evolution_description
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn suggested_numeraires(
  self,
) {
  @marketmodels.terminalMeasure(self.evolution_description)
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn possible_cash_flow_times(
  self,
) {
  self.cash_flow_times.copy()
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn number_of_products(
  self,
) {
  self.number_of_products
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn reset(
  _,
) {

}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn next_time_step(
  _,
  _,
  _,
  _,
) {
  true
}

///|
impl @marketmodels.MarketModelMultiProduct for CompositeTestProduct with fn clone(
  self,
) {
  let copy : &@marketmodels.MarketModelMultiProduct = CompositeTestProduct::{
    evolution_description: self.evolution_description,
    cash_flow_times: self.cash_flow_times.copy(),
    number_of_products: self.number_of_products,
  }
  copy
}
