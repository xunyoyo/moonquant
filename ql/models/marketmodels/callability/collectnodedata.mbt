// Ported from QuantLib v1.44 ql/models/marketmodels/callability/collectnodedata.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/collectnodedata.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
fn make_node_discounters(
  payment_times : ArrayView[Double],
  rate_times : ArrayView[Double],
) -> Array[@marketmodels.MarketModelDiscounter] raise @base.QlError {
  let discounters = Array(capacity=payment_times.length())
  for payment_time in payment_times {
    discounters.push(
      @marketmodels.MarketModelDiscounter::new(payment_time, rate_times),
    )
  }
  discounters
}

///|
pub fn collectNodeData(
  evolver : &@marketmodels.MarketModelEvolver,
  product : &@marketmodels.MarketModelMultiProduct,
  data_provider : &MarketModelNodeDataProvider,
  rebate : &MarketModelExerciseValue,
  control : &MarketModelExerciseValue,
  number_of_paths : Int32,
  collected_data : Array[Array[@montecarlo.NodeData]],
) -> Unit raise {
  @base.ql_require(
    product.number_of_products() == 1,
    "a single product is required",
  )
  let cash_flows_this_step = [0]
  let cash_flows_generated = [
    Array::make(
      product.max_number_of_cash_flows_per_product_per_step(),
      @marketmodels.CashFlow::new(0, 0.0),
    ),
  ]
  let rate_times = product.evolution().rate_times()
  let cash_flow_times = product.possible_cash_flow_times()
  let rebate_times = rebate.possible_cash_flow_times()
  let control_times = control.possible_cash_flow_times()
  let product_discounters = make_node_discounters(cash_flow_times, rate_times)
  let rebate_discounters = make_node_discounters(rebate_times, rate_times)
  let control_discounters = make_node_discounters(control_times, rate_times)
  let evolution = product.evolution()
  let numeraires = evolver.numeraires()
  let evolution_times = evolution.evolution_times()
  let product_times = @marketmodels.isInSubset(
    evolution_times,
    product.evolution().evolution_times(),
  )
  let rebate_times_mask = @marketmodels.isInSubset(
    evolution_times,
    rebate.evolution().evolution_times(),
  )
  let control_times_mask = @marketmodels.isInSubset(
    evolution_times,
    control.evolution().evolution_times(),
  )
  let basis_times = @marketmodels.isInSubset(
    evolution_times,
    data_provider.evolution().evolution_times(),
  )
  let exercise_times = Array::make(evolution_times.length(), false)
  let rebate_exercises = rebate.is_exercise_time()
  let mut exercises = 0
  let mut exercise_index = 0
  for i in 0..<evolution_times.length() {
    if rebate_times_mask[i] {
      if rebate_exercises[exercise_index] {
        exercise_times[i] = true
        exercises += 1
      }
      exercise_index += 1
    }
  }
  if collected_data.length() > exercises + 1 {
    collected_data.truncate(exercises + 1)
  }
  while collected_data.length() <= exercises {
    collected_data.push([])
  }
  for row in collected_data {
    if row.length() > number_of_paths {
      row.truncate(number_of_paths)
    }
    while row.length() < number_of_paths {
      row.push(@montecarlo.NodeData::new(0.0, 0.0, [], 0.0, false))
    }
  }
  for path_index in 0..<number_of_paths {
    ignore(evolver.start_new_path())
    product.reset()
    rebate.reset()
    control.reset()
    data_provider.reset()
    let mut principal_in_numeraire_portfolio = 1.0
    let mut done = false
    let mut next_exercise = 0
    collected_data[0][path_index].set_cumulated_cash_flows(0.0)
    while !done {
      let current_step = evolver.current_step()
      ignore(evolver.advance_step())
      let current_state = evolver.current_state()
      let numeraire = numeraires[current_step]
      if rebate_times_mask[current_step] {
        rebate.next_step(current_state)
      }
      if control_times_mask[current_step] {
        control.next_step(current_state)
      }
      if basis_times[current_step] {
        data_provider.next_step(current_state)
      }
      if exercise_times[current_step] {
        let data = collected_data[next_exercise + 1][path_index]
        let exercise_value = rebate.value(current_state)
        data.set_exercise_value(
          exercise_value.amount() *
          rebate_discounters[exercise_value.time_index()].numeraireBonds(
            current_state, numeraire,
          ) /
          principal_in_numeraire_portfolio,
        )
        data_provider.values(current_state, data.values)
        let control_value = control.value(current_state)
        data.set_control_value(
          control_value.amount() *
          control_discounters[control_value.time_index()].numeraireBonds(
            current_state, numeraire,
          ) /
          principal_in_numeraire_portfolio,
        )
        data.set_cumulated_cash_flows(0.0)
        data.set_is_valid(true)
        next_exercise += 1
      }
      if product_times[current_step] {
        done = product.next_time_step(
          current_state, cash_flows_this_step, cash_flows_generated,
        )
        for j in 0..<cash_flows_this_step[0] {
          let cash_flow = cash_flows_generated[0][j]
          let data = collected_data[next_exercise][path_index]
          data.set_cumulated_cash_flows(
            data.cumulated_cash_flows +
            cash_flow.amount() *
            product_discounters[cash_flow.time_index()].numeraireBonds(
              current_state, numeraire,
            ) /
            principal_in_numeraire_portfolio,
          )
        }
      }
      if !done {
        let next_numeraire = numeraires[current_step + 1]
        principal_in_numeraire_portfolio *= current_state.discount_ratio(
          numeraire, next_numeraire,
        )
      }
    }
    for j in next_exercise..<exercises {
      let data = collected_data[j + 1][path_index]
      data.set_exercise_value(0.0)
      data.set_control_value(0.0)
      data.set_cumulated_cash_flows(0.0)
      data.set_is_valid(false)
    }
  }
}
