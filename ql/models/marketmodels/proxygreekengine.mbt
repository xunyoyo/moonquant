// Ported from QuantLib v1.44 ql/models/marketmodels/proxygreekengine.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/proxygreekengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct ProxyGreekEngine {
  priv evolver_ : &MarketModelEvolver
  priv constrained_evolvers_ : Array[Array[&ConstrainedEvolver]]
  priv diff_weights_ : Array[Array[Array[Double]]]
  priv start_index_of_constraint_ : Array[Int32]
  priv end_index_of_constraint_ : Array[Int32]
  priv product_ : &MarketModelMultiProduct
  priv initial_numeraire_value_ : Double
  priv number_products_ : Int32
  priv constraints_ : Array[Double]
  priv constraints_active_ : Array[Bool]
  priv numeraires_held_ : Array[Double]
  priv number_cash_flows_this_step_ : Array[Int32]
  priv cash_flows_generated_ : Array[Array[CashFlow]]
  priv discounters_ : Array[MarketModelDiscounter]
}

///|
pub fn ProxyGreekEngine::new(
  evolver : &MarketModelEvolver,
  constrained_evolvers : Array[Array[&ConstrainedEvolver]],
  diff_weights : Array[Array[Array[Double]]],
  start_index_of_constraint : Array[Int32],
  end_index_of_constraint : Array[Int32],
  product : &MarketModelMultiProduct,
  initial_numeraire_value : Double,
) -> Self raise @base.QlError {
  let product_copy = product.clone()
  let number_products = product.number_of_products()
  let max_cash_flows = product_copy.max_number_of_cash_flows_per_product_per_step()
  let cash_flows_generated = []
  for _ in 0..<number_products {
    cash_flows_generated.push(
      Array::make(max_cash_flows, CashFlow::new(0, 0.0)),
    )
  }

  let cash_flow_times = product_copy.possible_cash_flow_times()
  let evolution = product_copy.evolution()
  let rate_times = evolution.rate_times()
  let discounters = []
  for cash_flow_time in cash_flow_times {
    discounters.push(MarketModelDiscounter::new(cash_flow_time, rate_times))
  }
  let number_of_steps = evolution.number_of_steps()

  {
    evolver_: evolver,
    constrained_evolvers_: constrained_evolvers.map(row => row.copy()),
    diff_weights_: diff_weights.map(group => {
      group.map(weights => weights.copy())
    }),
    start_index_of_constraint_: start_index_of_constraint.copy(),
    end_index_of_constraint_: end_index_of_constraint.copy(),
    product_: product_copy,
    initial_numeraire_value_: initial_numeraire_value,
    number_products_: number_products,
    constraints_: Array::make(number_of_steps, 0.0),
    constraints_active_: Array::make(number_of_steps, false),
    numeraires_held_: Array::make(number_products, 0.0),
    number_cash_flows_this_step_: Array::make(number_products, 0),
    cash_flows_generated_: cash_flows_generated,
    discounters_: discounters,
  }
}

///|
/// Writes the base path and the paths from each constrained evolver into
/// preallocated output arrays ordered by group, evolver, and product.
pub fn ProxyGreekEngine::singlePathValues(
  self : Self,
  values : Array[Double],
  modified_values : Array[Array[Array[Double]]],
) -> Unit raise @base.QlError {
  @base.ql_wrap(fn() raise {
    self.single_evolver_values(self.evolver_, values, store_rates=true)
  })
  for i in 0..<self.constrained_evolvers_.length() {
    for j in 0..<self.constrained_evolvers_[i].length() {
      self.constrained_evolvers_[i][j].setThisConstraint(
        self.constraints_,
        self.constraints_active_,
      )
      @base.ql_wrap(fn() raise {
        self.single_evolver_values(
          self.constrained_evolvers_[i][j],
          modified_values[i][j],
        )
      })
    }
  }
}

///|
/// Adds base path values and weighted difference estimates to the supplied
/// accumulators. Each sample has unit statistical weight.
pub fn ProxyGreekEngine::multiplePathValues(
  self : Self,
  stats : @statistics.SequenceStatisticsInc,
  modified_stats : Array[Array[@statistics.SequenceStatisticsInc]],
  number_of_paths : Int32,
) -> Unit raise @base.QlError {
  let n = self.product_.number_of_products()
  let values = Array::make(n, 0.0)
  let modified_values = self.constrained_evolvers_.map(row => {
    row.map(_ => Array::make(n, 0.0))
  })
  let results = Array::make(n, 0.0)

  for _ in 0..<number_of_paths {
    self.singlePathValues(values, modified_values)
    stats.add(values)

    for j in 0..<self.diff_weights_.length() {
      for k in 0..<self.diff_weights_[j].length() {
        let weights = self.diff_weights_[j][k]
        for l in 0..<n {
          results[l] = weights[0] * values[l]
          for index in 1..<weights.length() {
            results[l] += weights[index] * modified_values[j][index - 1][l]
          }
        }
        modified_stats[j][k].add(results)
      }
    }
  }
}

///|
fn ProxyGreekEngine::single_evolver_values(
  self : Self,
  evolver : &MarketModelEvolver,
  values : Array[Double],
  store_rates~ : Bool = false,
) -> Unit raise {
  for i in 0..<self.numeraires_held_.length() {
    self.numeraires_held_[i] = 0.0
  }
  let mut weight = evolver.start_new_path()
  self.product_.reset()
  let mut principal_in_numeraire_portfolio = 1.0

  if store_rates {
    for i in 0..<self.constraints_active_.length() {
      self.constraints_active_[i] = false
    }
  }

  let mut done = false
  while !done {
    let this_step = evolver.current_step()
    weight *= evolver.advance_step()
    done = self.product_.next_time_step(
      evolver.current_state(),
      self.number_cash_flows_this_step_,
      self.cash_flows_generated_,
    )
    if store_rates {
      self.constraints_[this_step] = evolver
        .current_state()
        .swap_rate(
          self.start_index_of_constraint_[this_step],
          self.end_index_of_constraint_[this_step],
        )
      self.constraints_active_[this_step] = true
    }

    let numeraires = evolver.numeraires()
    let numeraire = numeraires[this_step]
    for i in 0..<self.number_products_ {
      let cash_flows = self.cash_flows_generated_[i]
      for j in 0..<self.number_cash_flows_this_step_[i] {
        let cash_flow = cash_flows[j]
        let discounter = self.discounters_[cash_flow.time_index()]
        let bonds = cash_flow.amount() *
          discounter.numeraireBonds(evolver.current_state(), numeraire)
        self.numeraires_held_[i] += weight *
          bonds /
          principal_in_numeraire_portfolio
      }
    }

    if !done {
      let next_numeraire = evolver.numeraires()[this_step + 1]
      principal_in_numeraire_portfolio *= evolver
        .current_state()
        .discount_ratio(numeraire, next_numeraire)
    }
  }

  for i in 0..<self.numeraires_held_.length() {
    values[i] = self.numeraires_held_[i] * self.initial_numeraire_value_
  }
}
