// Ported from QuantLib v1.44 ql/models/marketmodels/accountingengine.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/accountingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi

///|
pub struct AccountingEngine {
  priv evolver_ : &MarketModelEvolver
  priv product_ : &MarketModelMultiProduct
  priv initial_numeraire_value_ : Double
  priv number_products_ : Int32
  priv numeraires_held_ : Array[Double]
  priv number_cash_flows_this_step_ : Array[Int32]
  priv cash_flows_generated_ : Array[Array[CashFlow]]
  priv discounters_ : Array[MarketModelDiscounter]
}

///|
pub fn AccountingEngine::new(
  evolver : &MarketModelEvolver,
  product : &MarketModelMultiProduct,
  initial_numeraire_value : Double,
) -> Self raise @base.QlError {
  let product = product.clone()
  let number_products = product.number_of_products()
  let max_cash_flows = product.max_number_of_cash_flows_per_product_per_step()
  let cash_flows_generated = []
  for _ in 0..<number_products {
    cash_flows_generated.push(
      Array::make(max_cash_flows, CashFlow::new(0, 0.0)),
    )
  }

  let cash_flow_times = product.possible_cash_flow_times()
  let rate_times = product.evolution().rate_times()
  let discounters = []
  for cash_flow_time in cash_flow_times {
    discounters.push(MarketModelDiscounter::new(cash_flow_time, rate_times))
  }
  {
    evolver_: evolver,
    product_: product,
    initial_numeraire_value_: initial_numeraire_value,
    number_products_: number_products,
    numeraires_held_: Array::make(number_products, 0.0),
    number_cash_flows_this_step_: Array::make(number_products, 0),
    cash_flows_generated_: cash_flows_generated,
    discounters_: discounters,
  }
}

///|
fn AccountingEngine::single_path_values(
  self : Self,
  values : Array[Double],
) -> Double raise {
  for i in 0..<self.numeraires_held_.length() {
    self.numeraires_held_[i] = 0.0
  }
  let mut weight = self.evolver_.start_new_path()
  self.product_.reset()
  let mut principal_in_numeraire_portfolio = 1.0
  let mut done = false
  while !done {
    let this_step = self.evolver_.current_step()
    weight *= self.evolver_.advance_step()
    done = self.product_.next_time_step(
      self.evolver_.current_state(),
      self.number_cash_flows_this_step_,
      self.cash_flows_generated_,
    )
    let numeraires = self.evolver_.numeraires()
    let numeraire = numeraires[this_step]

    for i in 0..<self.number_products_ {
      let cash_flows = self.cash_flows_generated_[i]
      for j in 0..<self.number_cash_flows_this_step_[i] {
        let cash_flow = cash_flows[j]
        let discounter = self.discounters_[cash_flow.time_index()]
        let bonds = cash_flow.amount() *
          discounter.numeraireBonds(self.evolver_.current_state(), numeraire)
        self.numeraires_held_[i] += bonds / principal_in_numeraire_portfolio
      }
    }

    if !done {
      let next_numeraire = numeraires[this_step + 1]
      principal_in_numeraire_portfolio *= self.evolver_
        .current_state()
        .discount_ratio(numeraire, next_numeraire)
    }
  }

  for i in 0..<self.numeraires_held_.length() {
    values[i] = self.numeraires_held_[i] * self.initial_numeraire_value_
  }
  weight
}

///|
pub fn AccountingEngine::multiplePathValues(
  self : Self,
  stats : @statistics.SequenceStatisticsInc,
  number_of_paths : Int32,
) -> Unit raise @base.QlError {
  let values = Array::make(self.product_.number_of_products(), 0.0)
  for _ in 0..<number_of_paths {
    let weight = @base.ql_wrap(fn() raise { self.single_path_values(values) })
    stats.add(values, weight~)
  }
}
