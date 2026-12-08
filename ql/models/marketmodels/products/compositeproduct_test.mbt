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
