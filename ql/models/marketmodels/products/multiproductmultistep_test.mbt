///|
test "multiple-step parent evolution reads replaced base description" {
  let base = MultiProductMultiStepBase::new([0.5, 1.0, 1.5])
  base.set_evolution_description(
    @marketmodels.EvolutionDescription::new(
      [0.5, 1.0, 1.5],
      evolution_times=[0.5, 1.0],
      relevance_rates=[(0, 2), (1, 2)],
    ),
  )
  let product : &@marketmodels.MarketModelMultiProduct = MultiStepProductFixture::{
    product_base: base,
  }

  assert_eq(
    @marketmodels.MarketModelMultiProduct::evolution(product).relevance_rates(),
    [(0, 2), (1, 2)],
  )
  assert_eq(
    @marketmodels.MarketModelMultiProduct::suggested_numeraires(product),
    [1, 2],
  )
}

///|
struct MultiStepProductFixture {
  product_base : MultiProductMultiStepBase
}

///|
impl MultiProductMultiStep for MultiStepProductFixture with fn base(self) {
  self.product_base
}

///|
/// Implement MarketModelMultiProduct::evolution by delegating to the child helper.
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn evolution(
  self,
) {
  MultiProductMultiStep::multi_step_evolution(self)
}

///|
/// Implement MarketModelMultiProduct::suggested_numeraires by delegating here.
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn suggested_numeraires(
  self,
) {
  MultiProductMultiStep::multi_step_suggested_numeraires(self)
}

///|
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn possible_cash_flow_times(
  _,
) {
  []
}

///|
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn number_of_products(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn reset(
  _,
) {

}

///|
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn next_time_step(
  _,
  _,
  _,
  _,
) {
  true
}

///|
impl @marketmodels.MarketModelMultiProduct for MultiStepProductFixture with fn clone(
  self,
) {
  let copy : &@marketmodels.MarketModelMultiProduct = MultiStepProductFixture::{
    product_base: self.product_base,
  }
  copy
}
