// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multisteppathwisewrapper.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/products/multistep/multisteppathwisewrapper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
pub struct MultiProductPathwiseWrapper {
  priv inner_product_ : &@marketmodels.MarketModelPathwiseMultiProduct
  priv cash_flows_generated_ : Array[Array[@marketmodels.PathwiseCashFlow]]
  priv number_of_products_ : Int32
}

///|
pub fn MultiProductPathwiseWrapper::new(
  inner_product : &@marketmodels.MarketModelPathwiseMultiProduct,
) -> Self {
  let owned_product = inner_product.clone()
  let number_of_products = inner_product.number_of_products()
  let max_cash_flows = inner_product.max_number_of_cash_flows_per_product_per_step()
  let number_of_rates = inner_product.evolution().number_of_rates()
  let cash_flows_generated = Array::makei(number_of_products, _ => {
    Array::makei(max_cash_flows, _ => {
      @marketmodels.PathwiseCashFlow::new(
        0,
        Array::make(number_of_rates + 1, 0.0),
      )
    })
  })
  {
    inner_product_: owned_product,
    cash_flows_generated_: cash_flows_generated,
    number_of_products_: number_of_products,
  }
}

///|
pub fn MultiProductPathwiseWrapper::possible_cash_flow_times(
  self : Self,
) -> Array[Double] {
  self.inner_product_.possible_cash_flow_times().copy()
}

///|
pub fn MultiProductPathwiseWrapper::number_of_products(self : Self) -> Int32 {
  self.inner_product_.number_of_products()
}

///|
pub fn MultiProductPathwiseWrapper::max_number_of_cash_flows_per_product_per_step(
  self : Self,
) -> Int32 {
  self.inner_product_.max_number_of_cash_flows_per_product_per_step()
}

///|
pub fn MultiProductPathwiseWrapper::reset(self : Self) -> Unit {
  self.inner_product_.reset()
}

///|
pub fn MultiProductPathwiseWrapper::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  let done = self.inner_product_.next_time_step(
    current_state,
    number_cash_flows_this_step,
    self.cash_flows_generated_,
  )
  for i in 0..<self.number_of_products_ {
    for j in 0..<number_cash_flows_this_step[i] {
      let pathwise_cash_flow = self.cash_flows_generated_[i][j]
      cash_flows_generated[i][j] = @marketmodels.CashFlow::new(
        pathwise_cash_flow.time_index,
        pathwise_cash_flow.amount[0],
      )
    }
  }
  done
}

///|
pub fn MultiProductPathwiseWrapper::suggested_numeraires(
  self : Self,
) -> Array[Int32] {
  self.inner_product_.suggested_numeraires().copy()
}

///|
pub fn MultiProductPathwiseWrapper::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  // The C++ accessor returns a const reference. Return a detached copy (K0033).
  try! copy_evolution(self.inner_product_.evolution())
}

///|
pub fn MultiProductPathwiseWrapper::clone(
  self : Self,
) -> &@marketmodels.MarketModelMultiProduct {
  let cloned : MultiProductPathwiseWrapper = {
    inner_product_: self.inner_product_.clone(),
    cash_flows_generated_: self.cash_flows_generated_.map(row => {
      row.map(pathwise_cash_flow => {
        @marketmodels.PathwiseCashFlow::new(
          pathwise_cash_flow.time_index,
          pathwise_cash_flow.amount.copy(),
        )
      })
    }),
    number_of_products_: self.number_of_products_,
  }
  cloned as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn suggested_numeraires(
  self,
) {
  MultiProductPathwiseWrapper::suggested_numeraires(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn evolution(
  self,
) {
  MultiProductPathwiseWrapper::evolution(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn possible_cash_flow_times(
  self,
) {
  MultiProductPathwiseWrapper::possible_cash_flow_times(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn number_of_products(
  self,
) {
  MultiProductPathwiseWrapper::number_of_products(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  MultiProductPathwiseWrapper::max_number_of_cash_flows_per_product_per_step(
    self,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn reset(
  self,
) {
  MultiProductPathwiseWrapper::reset(self)
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  MultiProductPathwiseWrapper::next_time_step(
    self, current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for MultiProductPathwiseWrapper with fn clone(
  self,
) {
  MultiProductPathwiseWrapper::clone(self)
}
