///|
test "single-step parent slots preserve derived overrides" {
  let base = MultiProductOneStepBase::new([0.5, 1.0, 1.5])
  base.set_evolution_description(
    @marketmodels.EvolutionDescription::new(
      [0.5, 1.0, 1.5],
      evolution_times=[1.0],
      relevance_rates=[(0, 2)],
    ),
  )
  let product : &MultiProductOneStep = OneStepProductFixture::{
    product_base: base,
  }

  assert_eq(
    @marketmodels.MarketModelMultiProduct::evolution(product).relevance_rates(),
    [(0, 2)],
  )
  assert_eq(
    @marketmodels.MarketModelMultiProduct::suggested_numeraires(product),
    [1],
  )
  assert_eq(MultiProductOneStep::one_step_suggested_numeraires(product), [2])
}

///|
struct OneStepProductFixture {
  product_base : MultiProductOneStepBase
}

///|
impl MultiProductOneStep for OneStepProductFixture with fn base(self) {
  self.product_base
}

///|
/// Implement MarketModelMultiProduct::evolution by delegating to the child helper.
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn evolution(
  self,
) {
  MultiProductOneStep::one_step_evolution(self)
}

///|
/// The parent slot remains the sole override point for derived products.
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn suggested_numeraires(
  _,
) {
  [1]
}

///|
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn possible_cash_flow_times(
  _,
) {
  []
}

///|
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn number_of_products(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn max_number_of_cash_flows_per_product_per_step(
  _,
) {
  1
}

///|
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn reset(
  _,
) {

}

///|
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn next_time_step(
  _,
  _,
  _,
  _,
) {
  true
}

///|
impl @marketmodels.MarketModelMultiProduct for OneStepProductFixture with fn clone(
  self,
) {
  let copy : &@marketmodels.MarketModelMultiProduct = OneStepProductFixture::{
    product_base: self.product_base,
  }
  copy
}
