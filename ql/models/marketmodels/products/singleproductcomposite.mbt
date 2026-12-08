// Ported from QuantLib v1.44 ql/models/marketmodels/products/singleproductcomposite.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/singleproductcomposite.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
/// Composition that concatenates subproduct cash flows into one product.
pub struct SingleProductComposite {
  composite_base : MarketModelCompositeBase
}

///|
pub fn SingleProductComposite::new() -> Self {
  { composite_base: MarketModelCompositeBase::new(), }
}

///|
pub impl MarketModelComposite for SingleProductComposite with fn base(self) {
  self.composite_base
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn evolution(
  self,
) {
  MarketModelComposite::composite_evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn suggested_numeraires(
  self,
) {
  MarketModelComposite::composite_suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn possible_cash_flow_times(
  self,
) {
  MarketModelComposite::composite_possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn number_of_products(
  _,
) {
  1
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  let mut result = 0
  for component in self.composite_base.components {
    result += component.product.max_number_of_cash_flows_per_product_per_step()
  }
  result
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn reset(
  self,
) {
  MarketModelComposite::composite_reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) raise {
  let base = self.composite_base
  @base.ql_require(base.finalized, "composite not finalized")
  let mut done = true
  let mut total_cashflows = 0
  for i in 0..<base.components.length() {
    let component = base.components[i]
    if base.is_in_subset[i][base.current_index] && !component.done {
      let this_done = component.product.next_time_step(
        current_state,
        component.number_of_cashflows,
        component.cashflows,
      )
      for j in 0..<component.product.number_of_products() {
        let offset = total_cashflows
        total_cashflows += component.number_of_cashflows[j]
        for k in 0..<component.number_of_cashflows[j] {
          let from = component.cashflows[j][k]
          cash_flows_generated[0][k + offset] = @marketmodels.CashFlow::new(
            component.time_indices[from.time_index()],
            from.amount() * component.multiplier,
          )
        }
        number_cash_flows_this_step[0] = total_cashflows
      }
      done = done && this_done
    }
  }
  base.current_index += 1
  done
}

///|
pub impl @marketmodels.MarketModelMultiProduct for SingleProductComposite with fn clone(
  self,
) {
  let base = self.composite_base
  let components : Array[CompositeSubProduct] = []
  for component in base.components {
    components.push({
      product: component.product.clone(),
      multiplier: component.multiplier,
      number_of_cashflows: component.number_of_cashflows.copy(),
      cashflows: component.cashflows.map(row => row.copy()),
      time_indices: component.time_indices.copy(),
      done: component.done,
    })
  }
  let copy = SingleProductComposite::{
    composite_base: {
      components,
      rate_times: base.rate_times.copy(),
      evolution_times: base.evolution_times.copy(),
      evolution_description: base.evolution_description,
      finalized: base.finalized,
      current_index: base.current_index,
      cashflow_times: base.cashflow_times.copy(),
      all_evolution_times: base.all_evolution_times.map(times => times.copy()),
      is_in_subset: base.is_in_subset.map(subset => subset.copy()),
    },
  }
  let result : &@marketmodels.MarketModelMultiProduct = copy
  result
}
