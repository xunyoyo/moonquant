// Ported from QuantLib v1.44 ql/models/marketmodels/pathwiseaccountingengine.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/pathwiseaccountingengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
pub struct PathwiseAccountingEngine {
  priv evolver_ : @evolvers.LogNormalFwdRateEuler
  priv product_ : &@marketmodels.MarketModelPathwiseMultiProduct
  priv model_ : &@marketmodels.MarketModel
  priv initial_numeraire_value_ : Double
  priv number_products_ : Int32
  priv number_rates_ : Int32
  priv number_cash_flow_times_ : Int32
  priv number_steps_ : Int32
  priv do_deflation_ : Bool
  priv mut current_forwards_ : Array[Double]
  priv mut last_forwards_ : Array[Double]
  priv numeraires_held_ : Array[Double]
  priv number_cash_flows_this_step_ : Array[Int32]
  priv cash_flows_generated_ : Array[Array[@marketmodels.PathwiseCashFlow]]
  priv discounters_ : Array[@marketmodels.MarketModelPathwiseDiscounter]
  priv v_ : Array[@linear_algebra.Matrix]
  priv libor_ratios_ : @linear_algebra.Matrix
  priv discounts_ : @linear_algebra.Matrix
  priv steps_discounts_squared_ : @linear_algebra.Matrix
  priv libor_rates_ : @linear_algebra.Matrix
  priv partials_ : @linear_algebra.Matrix
  priv deflator_and_derivatives_ : Array[Double]
  priv number_cash_flows_this_index_ : Array[Array[Int32]]
  priv total_cash_flows_this_index_ : Array[@linear_algebra.Matrix]
  priv cash_flow_indices_this_step_ : Array[Array[Int32]]
  priv mut vega_mode_ : Int32
  priv mut number_bumps_ : Int32
  priv factors_ : Int32
  priv mut numeraires_ : Array[Int32]
  priv steps_discounts_ : Array[Double]
  priv full_derivatives_ : Array[Double]
  priv mut jacobian_computers_ : Array[RatePseudoRootJacobian]
  priv mut jacobians_this_path_ : Array[@linear_algebra.Matrix]
  priv mut all_element_jacobian_computers_ : Array[
    RatePseudoRootJacobianAllElements,
  ]
  priv mut element_jacobians_this_path_ : Array[Array[@linear_algebra.Matrix]]
  priv mut vega_bumps_ : Array[Array[@linear_algebra.Matrix]]
  priv mut vegas_this_path_ : @linear_algebra.Matrix
  priv mut elementary_vegas_this_path_ : Array[Array[Array[Array[Double]]]]
}

///|
pub fn PathwiseAccountingEngine::new(
  evolver : @evolvers.LogNormalFwdRateEuler,
  product : &@marketmodels.MarketModelPathwiseMultiProduct,
  pseudo_root_structure : &@marketmodels.MarketModel,
  initial_numeraire_value : Double,
) -> Self raise @base.QlError {
  let product = product.clone()
  let number_products = product.number_of_products()
  let number_rates = pseudo_root_structure.number_of_rates()
  let number_steps = pseudo_root_structure.number_of_steps()
  let cash_flow_times = product.possible_cash_flow_times()
  let evolution = product.evolution()
  let cash_flows_generated = []
  let v = []
  let number_cash_flows_this_index = []
  let total_cash_flows_this_index = []
  for _ in 0..<number_products {
    cash_flows_generated.push(
      make_pathwise_cash_flow_slots(
        product.max_number_of_cash_flows_per_product_per_step(),
        number_rates,
      ),
    )
    number_cash_flows_this_index.push(Array::make(cash_flow_times.length(), 0))
    v.push(@linear_algebra.Matrix::new(number_steps + 1, number_rates))
    total_cash_flows_this_index.push(
      @linear_algebra.Matrix::new(cash_flow_times.length(), number_rates + 1),
    )
  }
  let discounts = @linear_algebra.Matrix::new(
    number_steps + 1,
    number_rates + 1,
  )
  for i in 0..<=number_steps {
    discounts[(i, 0)] = 1.0
  }
  let discounters = []
  for cash_flow_time in cash_flow_times {
    discounters.push(
      @marketmodels.MarketModelPathwiseDiscounter::new(
        cash_flow_time,
        evolution.rate_times(),
      ),
    )
  }
  let indices = Array::makei(number_steps, _ => Array::new())
  let evolution_times = evolution.evolution_times()
  for i in 0..<cash_flow_times.length() {
    let mut index = 0
    while index < evolution_times.length() &&
          evolution_times[index] <= cash_flow_times[i] {
      index += 1
    }
    if index > 0 {
      index -= 1
    }
    @base.ql_require(
      index < number_steps,
      "cash-flow time is outside evolution steps",
    )
    indices[index].push(i)
  }
  {
    evolver_: evolver,
    product_: product,
    model_: pseudo_root_structure,
    initial_numeraire_value_: initial_numeraire_value,
    number_products_: number_products,
    number_rates_: number_rates,
    number_cash_flow_times_: cash_flow_times.length(),
    number_steps_: number_steps,
    do_deflation_: !product.already_deflated(),
    current_forwards_: Array::make(number_rates, 0.0),
    last_forwards_: Array::make(number_rates, 0.0),
    numeraires_held_: Array::make(number_products, 0.0),
    number_cash_flows_this_step_: Array::make(number_products, 0),
    cash_flows_generated_: cash_flows_generated,
    discounters_: discounters,
    v_: v,
    libor_ratios_: @linear_algebra.Matrix::new(number_steps + 1, number_rates),
    discounts_: discounts,
    steps_discounts_squared_: @linear_algebra.Matrix::new(
      number_steps + 1,
      number_rates,
    ),
    libor_rates_: @linear_algebra.Matrix::new(number_steps + 1, number_rates),
    partials_: @linear_algebra.Matrix::new(
      pseudo_root_structure.number_of_factors(),
      number_rates,
    ),
    deflator_and_derivatives_: Array::make(number_rates + 1, 0.0),
    number_cash_flows_this_index_: number_cash_flows_this_index,
    total_cash_flows_this_index_: total_cash_flows_this_index,
    cash_flow_indices_this_step_: indices,
    vega_mode_: 0,
    number_bumps_: 0,
    factors_: pseudo_root_structure.number_of_factors(),
    numeraires_: [],
    steps_discounts_: Array::make(number_rates + 1, 0.0),
    full_derivatives_: Array::make(number_rates, 0.0),
    jacobian_computers_: [],
    jacobians_this_path_: [],
    all_element_jacobian_computers_: [],
    element_jacobians_this_path_: [],
    vega_bumps_: [],
    vegas_this_path_: @linear_algebra.Matrix::new(number_products, 0),
    elementary_vegas_this_path_: [],
  }
}

///|
fn make_pathwise_cash_flow_slots(
  number_of_slots : Int32,
  number_of_rates : Int32,
) -> Array[@marketmodels.PathwiseCashFlow] {
  Array::makei(number_of_slots, _ => {
    @marketmodels.PathwiseCashFlow::new(
      0,
      Array::make(number_of_rates + 1, 0.0),
    )
  })
}

///|
fn set_pathwise_value(
  values : Array[Double],
  index : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < values.length(),
    "ql/models/marketmodels/pathwiseaccountingengine.cpp:302-306: delta result index is outside the result buffer",
  )
  values[index] = value
}

///|
fn PathwiseAccountingEngine::configure_vega_bumps(
  self : Self,
  bumps : ArrayView[Array[@linear_algebra.Matrix]],
) -> Unit raise @base.QlError {
  @base.ql_require(
    bumps.length() == self.number_steps_,
    "we need one vector of vega bumps for each step.",
  )
  @base.ql_require(bumps.length() > 0, "vega bump list must not be empty")
  self.number_bumps_ = bumps[0].length()
  self.numeraires_ = @marketmodels.moneyMarketMeasure(self.model_.evolution())
  self.jacobian_computers_ = []
  self.jacobians_this_path_ = []
  for step in 0..<self.number_steps_ {
    @base.ql_require(
      bumps[step].length() == self.number_bumps_,
      "We must have precisely the same number of bumps for each step.",
    )
    self.jacobian_computers_.push(
      RatePseudoRootJacobian::new(
        self.model_.pseudo_root(step),
        self.model_.evolution().first_alive_rate()[step],
        self.numeraires_[step],
        self.model_.evolution().rate_taus(),
        bumps[step][:],
        self.model_.displacements(),
      ),
    )
    self.jacobians_this_path_.push(
      @linear_algebra.Matrix::new(self.number_bumps_, self.number_rates_),
    )
  }
  self.vegas_this_path_ = @linear_algebra.Matrix::new(
    self.number_products_,
    self.number_bumps_,
  )
  self.vega_mode_ = 1
}

///|
fn PathwiseAccountingEngine::configure_elementary_vegas(
  self : Self,
  bumps : ArrayView[Array[@linear_algebra.Matrix]],
) -> Unit raise @base.QlError {
  @base.ql_require(
    bumps.length() == self.number_steps_,
    "we need precisely one vector of vega bumps for each step.",
  )
  @base.ql_require(bumps.length() > 0, "vega bump list must not be empty")
  self.number_bumps_ = bumps[0].length()
  self.numeraires_ = @marketmodels.moneyMarketMeasure(self.model_.evolution())
  self.all_element_jacobian_computers_ = []
  self.element_jacobians_this_path_ = []
  for step in 0..<self.number_steps_ {
    self.all_element_jacobian_computers_.push(
      RatePseudoRootJacobianAllElements::new(
        self.model_.pseudo_root(step),
        self.model_.evolution().first_alive_rate()[step],
        self.numeraires_[step],
        self.model_.evolution().rate_taus(),
        self.model_.displacements(),
      ),
    )
    let jacobians = []
    for _ in 0..<self.number_rates_ {
      jacobians.push(
        @linear_algebra.Matrix::new(self.number_rates_, self.factors_),
      )
    }
    self.element_jacobians_this_path_.push(jacobians)
  }
  self.vega_bumps_ = bumps.map(bump_row => bump_row.map(matrix => matrix.copy()))
  self.elementary_vegas_this_path_ = Array::makei(self.number_products_, _ => {
    Array::makei(self.number_steps_, _ => {
      Array::makei(self.number_rates_, _ => Array::make(self.factors_, 0.0))
    })
  })
  self.vega_mode_ = 2
}

///|
fn PathwiseAccountingEngine::single_path_values(
  self : Self,
  values : Array[Double],
) -> Double raise {
  self.current_forwards_ = self.model_.initial_rates()
  for i in 0..<self.number_products_ {
    self.numeraires_held_[i] = 0.0
    for j in 0..<self.number_cash_flow_times_ {
      self.number_cash_flows_this_index_[i][j] = 0
      for k in 0..<=self.number_rates_ {
        self.total_cash_flows_this_index_[i][(j, k)] = 0.0
      }
    }
    for j in 0..<(self.number_steps_ + 1) {
      for k in 0..<self.number_rates_ {
        self.v_[i][(j, k)] = 0.0
      }
    }
  }
  self.steps_discounts_[0] = 1.0
  if self.vega_mode_ == 1 {
    for product in 0..<self.number_products_ {
      for bump in 0..<self.number_bumps_ {
        self.vegas_this_path_[(product, bump)] = 0.0
      }
    }
  }
  let mut weight = self.evolver_.start_new_path()
  self.product_.reset()
  let mut done = false
  let mut this_step = 0
  while !done {
    this_step = self.evolver_.current_step()
    let store_step = this_step + 1
    weight *= self.evolver_.advance_step()
    done = self.product_.next_time_step(
      self.evolver_.current_state(),
      self.number_cash_flows_this_step_,
      self.cash_flows_generated_,
    )
    self.last_forwards_ = self.current_forwards_.copy()
    self.current_forwards_ = self.evolver_.current_state().forward_rates()
    for i in 0..<self.number_rates_ {
      let state = self.evolver_.current_state()
      let ratio = state.discount_ratio(i + 1, i)
      self.steps_discounts_[i + 1] = ratio
      self.steps_discounts_squared_[(store_step, i)] = ratio * ratio
      self.libor_ratios_[(store_step, i)] = self.current_forwards_[i] /
        self.last_forwards_[i]
      self.libor_rates_[(store_step, i)] = self.current_forwards_[i]
      self.discounts_[(store_step, i + 1)] = state.discount_ratio(i + 1, 0)
    }
    if self.vega_mode_ == 1 {
      self.jacobian_computers_[this_step].getBumps(
        self.last_forwards_[:],
        self.steps_discounts_[:],
        self.current_forwards_[:],
        self.evolver_.brownians_this_step()[:],
        self.jacobians_this_path_[this_step],
      )
    } else if self.vega_mode_ == 2 {
      self.all_element_jacobian_computers_[this_step].getBumps(
        self.last_forwards_[:],
        self.steps_discounts_[:],
        self.current_forwards_[:],
        self.evolver_.brownians_this_step()[:],
        self.element_jacobians_this_path_[this_step],
      )
    }
    for i in 0..<self.number_products_ {
      for j in 0..<self.number_cash_flows_this_step_[i] {
        let cash_flow = self.cash_flows_generated_[i][j]
        let k = cash_flow.time_index
        self.number_cash_flows_this_index_[i][k] += 1
        for l in 0..<=self.number_rates_ {
          self.total_cash_flows_this_index_[i][(k, l)] += cash_flow.amount[l] *
            weight
        }
      }
    }
  }
  let factors = self.model_.number_of_factors()
  let taus = self.model_.evolution().rate_taus()
  let mut flows_found = false
  let final_step_done = this_step
  let mut current_step = self.number_steps_ - 1
  while current_step >= 0 {
    let step_to_use = (if current_step < final_step_done {
        current_step
      } else {
        final_step_done
      }) +
      1
    for cash_flow_index in self.cash_flow_indices_this_step_[current_step] {
      let mut no_flows = true
      for product in 0..<self.number_products_ {
        no_flows = no_flows &&
          self.number_cash_flows_this_index_[product][cash_flow_index] == 0
      }
      flows_found = flows_found || !no_flows
      if !no_flows {
        if self.do_deflation_ {
          self.discounters_[cash_flow_index].getFactors(
            self.libor_rates_,
            self.discounts_,
            step_to_use,
            self.deflator_and_derivatives_,
          )
        }
        for product in 0..<self.number_products_ {
          if self.number_cash_flows_this_index_[product][cash_flow_index] > 0 {
            let amount = self.total_cash_flows_this_index_[product][(
                cash_flow_index, 0,
              )]
            let deflated = if self.do_deflation_ {
              amount * self.deflator_and_derivatives_[0]
            } else {
              amount
            }
            self.numeraires_held_[product] += deflated
            for rate in 1..<=self.number_rates_ {
              let mut derivative = self.total_cash_flows_this_index_[product][(
                  cash_flow_index, rate,
                )]
              if self.do_deflation_ {
                derivative = derivative * self.deflator_and_derivatives_[0] +
                  amount * self.deflator_and_derivatives_[rate]
              }
              self.v_[product][(step_to_use, rate - 1)] += derivative
              self.full_derivatives_[rate - 1] = derivative
            }
            if self.vega_mode_ == 1 {
              for bump in 0..<self.number_bumps_ {
                for rate in 0..<self.number_rates_ {
                  self.vegas_this_path_[(product, bump)] += self.full_derivatives_[rate] *
                    self.jacobians_this_path_[step_to_use - 1][(bump, rate)]
                }
              }
            }
          }
        }
      }
    }
    let next_step_to_use = if current_step - 1 < final_step_done {
      current_step - 1
    } else {
      final_step_done
    }
    let next_step_index = next_step_to_use + 1
    if flows_found && next_step_index != step_to_use {
      let pseudo_root = self.model_.pseudo_root(current_step)
      for product in 0..<self.number_products_ {
        for factor in 0..<factors {
          let last_rate = self.number_rates_ - 1
          self.partials_[(factor, last_rate)] = self.libor_rates_[(
              step_to_use, last_rate,
            )] *
            self.v_[product][(step_to_use, last_rate)] *
            pseudo_root[(last_rate, factor)]
          let mut rate = last_rate - 1
          while rate >= 0 {
            self.partials_[(factor, rate)] = self.partials_[(factor, rate + 1)] +
              self.libor_rates_[(step_to_use, rate)] *
              self.v_[product][(step_to_use, rate)] *
              pseudo_root[(rate, factor)]
            rate -= 1
          }
        }
        for rate in 0..<self.number_rates_ {
          let mut next_v = self.v_[product][(step_to_use, rate)] *
            self.libor_ratios_[(step_to_use, rate)]
          let mut summand = 0.0
          for factor in 0..<factors {
            summand += pseudo_root[(rate, factor)] *
              self.partials_[(factor, rate)]
          }
          summand *= taus[rate] *
            self.steps_discounts_squared_[(step_to_use, rate)]
          next_v += summand
          self.v_[product][(next_step_index, rate)] = next_v
        }
        if self.vega_mode_ == 1 && next_step_index > 0 {
          for bump in 0..<self.number_bumps_ {
            for rate in 0..<self.number_rates_ {
              self.vegas_this_path_[(product, bump)] += self.v_[product][(
                  next_step_index, rate,
                )] *
                self.jacobians_this_path_[next_step_index - 1][(bump, rate)]
            }
          }
        }
      }
    }
    current_step -= 1
  }
  if self.vega_mode_ == 2 {
    for product in 0..<self.number_products_ {
      for step in 0..<self.number_steps_ {
        for rate_element in 0..<self.number_rates_ {
          for factor in 0..<self.factors_ {
            let mut sensitivity = 0.0
            for rate in 0..<self.number_rates_ {
              sensitivity += self.v_[product][(step + 1, rate)] *
                self.element_jacobians_this_path_[step][rate][(
                  rate_element, factor,
                )]
            }
            self.elementary_vegas_this_path_[product][step][rate_element][factor] = sensitivity
          }
        }
      }
    }
  }
  for product in 0..<self.number_products_ {
    if self.vega_mode_ == 0 {
      values[product] = self.numeraires_held_[product] *
        self.initial_numeraire_value_
      for rate in 0..<self.number_rates_ {
        // Preserve the original v1.44 result index expression.
        set_pathwise_value(
          values,
          (product + 1) * self.number_products_ + rate,
          self.v_[product][(0, rate)] * self.initial_numeraire_value_,
        )
      }
    } else {
      let entries_per_product = if self.vega_mode_ == 1 {
        1 + self.number_rates_ + self.number_bumps_
      } else {
        1 +
        self.number_rates_ +
        self.number_steps_ * self.number_rates_ * self.factors_
      }
      let offset = product * entries_per_product
      values[offset] = self.numeraires_held_[product] *
        self.initial_numeraire_value_
      for rate in 0..<self.number_rates_ {
        values[offset + 1 + rate] = self.v_[product][(0, rate)] *
          self.initial_numeraire_value_
      }
      if self.vega_mode_ == 1 {
        for bump in 0..<self.number_bumps_ {
          values[offset + 1 + self.number_rates_ + bump] = self.vegas_this_path_[(
              product, bump,
            )] *
            self.initial_numeraire_value_
        }
      } else {
        for step in 0..<self.number_steps_ {
          for rate in 0..<self.number_rates_ {
            for factor in 0..<self.factors_ {
              let index = offset +
                1 +
                self.number_rates_ +
                factor +
                rate * self.factors_ +
                step * self.number_rates_ * self.factors_
              values[index] = self.elementary_vegas_this_path_[product][step][rate][factor] *
                self.initial_numeraire_value_
            }
          }
        }
      }
    }
  }
  1.0
}

///|
pub fn PathwiseAccountingEngine::multiplePathValues(
  self : Self,
  stats : @statistics.SequenceStatisticsInc,
  number_of_paths : Int32,
) -> Unit raise {
  let values = Array::make(
    self.number_products_ * (self.number_rates_ + 1),
    0.0,
  )
  for _ in 0..<number_of_paths {
    let weight = self.single_path_values(values)
    stats.add(values, weight~)
  }
}

///|
pub struct PathwiseVegasAccountingEngine {
  priv engine_ : PathwiseAccountingEngine
}

///|
pub fn PathwiseVegasAccountingEngine::new(
  evolver : @evolvers.LogNormalFwdRateEuler,
  product : &@marketmodels.MarketModelPathwiseMultiProduct,
  pseudo_root_structure : &@marketmodels.MarketModel,
  vega_bumps : ArrayView[Array[@linear_algebra.Matrix]],
  initial_numeraire_value : Double,
) -> Self raise @base.QlError {
  let engine = PathwiseAccountingEngine::new(
    evolver, product, pseudo_root_structure, initial_numeraire_value,
  )
  engine.configure_vega_bumps(vega_bumps)
  { engine_: engine, }
}

///|
pub fn PathwiseVegasAccountingEngine::multiplePathValues(
  self : Self,
  means : Array[Double],
  errors : Array[Double],
  number_of_paths : Int32,
) -> Unit raise {
  let entries = self.engine_.number_products_ *
    (1 + self.engine_.number_rates_ + self.engine_.number_bumps_)
  collect_pathwise_values(self.engine_, means, errors, number_of_paths, entries)
}

///|
pub struct PathwiseVegasOuterAccountingEngine {
  priv engine_ : PathwiseAccountingEngine
  priv vega_bumps_ : Array[Array[@linear_algebra.Matrix]]
}

///|
pub fn PathwiseVegasOuterAccountingEngine::new(
  evolver : @evolvers.LogNormalFwdRateEuler,
  product : &@marketmodels.MarketModelPathwiseMultiProduct,
  pseudo_root_structure : &@marketmodels.MarketModel,
  vega_bumps : ArrayView[Array[@linear_algebra.Matrix]],
  initial_numeraire_value : Double,
) -> Self raise @base.QlError {
  let engine = PathwiseAccountingEngine::new(
    evolver, product, pseudo_root_structure, initial_numeraire_value,
  )
  engine.configure_elementary_vegas(vega_bumps)
  {
    engine_: engine,
    vega_bumps_: vega_bumps.map(row => row.map(matrix => matrix.copy())),
  }
}

///|
pub fn PathwiseVegasOuterAccountingEngine::multiplePathValuesElementary(
  self : Self,
  means : Array[Double],
  errors : Array[Double],
  number_of_paths : Int32,
) -> Unit raise {
  let entries = self.engine_.number_products_ *
    (
      1 +
      self.engine_.number_rates_ +
      self.engine_.number_steps_ *
      self.engine_.number_rates_ *
      self.engine_.factors_
    )
  collect_pathwise_values(self.engine_, means, errors, number_of_paths, entries)
}

///|
pub fn PathwiseVegasOuterAccountingEngine::multiplePathValues(
  self : Self,
  means : Array[Double],
  errors : Array[Double],
  number_of_paths : Int32,
) -> Unit raise {
  let elementary_means = []
  let elementary_errors = []
  self.multiplePathValuesElementary(
    elementary_means, elementary_errors, number_of_paths,
  )
  combine_elementary_vegas(
    means,
    errors,
    elementary_means,
    elementary_errors,
    self.vega_bumps_,
    self.engine_.number_products_,
    self.engine_.number_rates_,
    self.engine_.number_steps_,
    self.engine_.factors_,
  )
}

///|
fn combine_elementary_vegas(
  means : Array[Double],
  errors : Array[Double],
  elementary_means : Array[Double],
  elementary_errors : Array[Double],
  bumps : Array[Array[@linear_algebra.Matrix]],
  products : Int32,
  rates : Int32,
  steps : Int32,
  factors : Int32,
) -> Unit {
  let bump_count = if steps == 0 { 0 } else { bumps[0].length() }
  let elementary_width = 1 + rates + steps * rates * factors
  let output_width = 1 + rates + bump_count
  means.resize(products * output_width, 0.0)
  // As in QuantLib, resizing preserves existing bump error slots and zero-fills new ones.
  errors.resize(products * output_width, 0.0)
  for product in 0..<products {
    for i in 0..<(1 + rates) {
      means[product * output_width + i] = elementary_means[product *
        elementary_width +
        i]
      errors[product * output_width + i] = elementary_errors[product *
        elementary_width +
        i]
    }
    for bump in 0..<bump_count {
      let mut vega = 0.0
      for step in 0..<steps {
        for rate in 0..<rates {
          for factor in 0..<factors {
            let elementary_index = product * elementary_width +
              1 +
              rates +
              step * rates * factors +
              rate * factors +
              factor
            vega += bumps[step][bump][(rate, factor)] *
              elementary_means[elementary_index]
          }
        }
      }
      means[product * output_width + 1 + rates + bump] = vega
    }
  }
}

///|
fn collect_pathwise_values(
  engine : PathwiseAccountingEngine,
  means : Array[Double],
  errors : Array[Double],
  number_of_paths : Int32,
  number_of_values : Int32,
) -> Unit raise {
  @base.ql_require(number_of_paths >= 0, "number of paths must be non-negative")
  let values = Array::make(number_of_values, 0.0)
  means.resize(number_of_values, 0.0)
  errors.resize(number_of_values, 0.0)
  let sums = Array::make(number_of_values, 0.0)
  let sums_squares = Array::make(number_of_values, 0.0)
  for _ in 0..<number_of_paths {
    let _ = engine.single_path_values(values)
    for i in 0..<number_of_values {
      sums[i] += values[i]
      sums_squares[i] += values[i] * values[i]
    }
  }
  for i in 0..<number_of_values {
    // QuantLib v1.44 divides the empty sums by zero when no paths are requested (K0078).
    means[i] = sums[i] / number_of_paths.to_double()
    let mean_square = sums_squares[i] / number_of_paths.to_double()
    let variance = mean_square - means[i] * means[i]
    errors[i] = (variance / number_of_paths.to_double()).sqrt()
  }
}
