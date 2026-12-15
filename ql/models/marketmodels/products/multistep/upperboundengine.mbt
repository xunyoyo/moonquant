// Ported from QuantLib v1.44 ql/models/marketmodels/callability/upperboundengine.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/upperboundengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi
// Copyright (C) 2006 StatPro Italia srl

///|
/// Replays a callable hedge from a saved outer-path state for inner simulations.
struct DecoratedHedge {
  product : CallSpecifiedMultiProduct
  mut saved_states : Array[&@marketmodels.CurveState]
  mut last_saved_step : Int32
  mut recording : Bool
  mut callable : Bool
  number_cash_flows_this_step : Array[Int32]
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]]
}

///|
let decorated_hedge_slot : Ref[DecoratedHedge?] = Ref(None)

///|
fn as_decorated_hedge(
  product : &@marketmodels.MarketModelMultiProduct,
) -> DecoratedHedge? {
  decorated_hedge_slot.val = None
  @marketmodels.MarketModelMultiProduct::publish_self(product)
  let result = decorated_hedge_slot.val
  decorated_hedge_slot.val = None
  result
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn publish_self(
  self,
) {
  decorated_hedge_slot.val = Some(self)
}

///|
fn DecoratedHedge::new(product : CallSpecifiedMultiProduct) -> Self {
  let number_products = product.number_of_products()
  let max_cash_flows = product.max_number_of_cash_flows_per_product_per_step()
  {
    product,
    saved_states: [],
    last_saved_step: 0,
    recording: true,
    callable: true,
    number_cash_flows_this_step: Array::make(number_products, 0),
    cash_flows_generated: Array::makei(number_products, _ => {
      Array::make(max_cash_flows, @marketmodels.CashFlow::new(0, 0.0))
    }),
  }
}

///|
fn DecoratedHedge::clear(self : Self) -> Unit {
  self.last_saved_step = 0
  self.saved_states = []
  self.recording = true
}

///|
fn DecoratedHedge::save(self : Self) -> Unit {
  self.last_saved_step = self.saved_states.length()
}

///|
fn DecoratedHedge::stop_recording(self : Self) -> Unit {
  self.recording = false
}

///|
fn DecoratedHedge::start_recording(self : Self) -> Unit {
  self.recording = true
}

///|
fn DecoratedHedge::disable_callability(self : Self) -> Unit {
  self.product.disable_callability()
  self.callable = false
}

///|
fn DecoratedHedge::enable_callability(self : Self) -> Unit {
  self.product.enable_callability()
  self.callable = true
}

///|
fn DecoratedHedge::exercise(
  self : Self,
  current_state : &@marketmodels.CurveState,
) -> Bool raise {
  self.product.strategy().exercise(current_state)
}

///|
fn DecoratedHedge::reset(self : Self) -> Unit raise {
  self.product.reset()
  self.product.disable_callability()
  for i in 0..<self.last_saved_step {
    ignore(
      self.product.next_time_step(
        self.saved_states[i],
        self.number_cash_flows_this_step,
        self.cash_flows_generated,
      ),
    )
  }
  self.product.enable_callability()
}

///|
fn DecoratedHedge::next_time_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
  number_cash_flows_this_step : Array[Int32],
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]],
) -> Bool raise {
  if self.recording {
    self.saved_states.push(current_state.clone())
  }
  self.product.next_time_step(
    current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
fn DecoratedHedge::clone(self : Self) -> &@marketmodels.MarketModelMultiProduct {
  let product = try! CallSpecifiedMultiProduct::new(
    self.product.underlying(),
    self.product.strategy(),
    rebate=self.product.rebate(),
  )
  if !self.callable {
    product.disable_callability()
  }
  let decorated : DecoratedHedge = {
    product,
    saved_states: self.saved_states.map(state => state.clone()),
    last_saved_step: self.last_saved_step,
    recording: self.recording,
    callable: self.callable,
    number_cash_flows_this_step: self.number_cash_flows_this_step.copy(),
    cash_flows_generated: self.cash_flows_generated.map(row => row.copy()),
  }
  decorated as &@marketmodels.MarketModelMultiProduct
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn suggested_numeraires(
  self,
) {
  self.product.suggested_numeraires()
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn evolution(
  self,
) {
  self.product.evolution()
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn possible_cash_flow_times(
  self,
) {
  self.product.possible_cash_flow_times()
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn number_of_products(
  self,
) {
  self.product.number_of_products()
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn max_number_of_cash_flows_per_product_per_step(
  self,
) {
  self.product.max_number_of_cash_flows_per_product_per_step()
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn reset(
  self,
) {
  try! self.reset()
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn next_time_step(
  self,
  current_state,
  number_cash_flows_this_step,
  cash_flows_generated,
) {
  self.next_time_step(
    current_state, number_cash_flows_this_step, cash_flows_generated,
  )
}

///|
pub impl @marketmodels.MarketModelMultiProduct for DecoratedHedge with fn clone(
  self,
) {
  self.clone()
}

///|
/// Market-model upper-bound estimator using an outer path and inner hedge paths.
pub struct UpperBoundEngine {
  evolver : &@marketmodels.MarketModelEvolver
  inner_evolvers : Array[&@marketmodels.MarketModelEvolver]
  composite : @products.MultiProductComposite
  callable_hedge : DecoratedHedge
  initial_numeraire_value : Double
  underlying_offset : Int32
  underlying_size : Int32
  hedge_offset : Int32
  hedge_size : Int32
  rebate_offset : Int32
  hedge_rebate_offset : Int32
  number_products : Int32
  number_steps : Int32
  exercise_times : Array[Bool]
  number_cash_flows_this_step : Array[Int32]
  cash_flows_generated : Array[Array[@marketmodels.CashFlow]]
  discounters : Array[@marketmodels.MarketModelDiscounter]
}

///|
pub fn UpperBoundEngine::new(
  evolver : &@marketmodels.MarketModelEvolver,
  inner_evolvers : Array[&@marketmodels.MarketModelEvolver],
  underlying : &@marketmodels.MarketModelMultiProduct,
  rebate : &@callability.MarketModelExerciseValue,
  hedge : &@marketmodels.MarketModelMultiProduct,
  hedge_rebate : &@callability.MarketModelExerciseValue,
  hedge_strategy : @montecarlo.ExerciseStrategy[&@marketmodels.CurveState],
  initial_numeraire_value : Double,
) -> Self raise @base.QlError {
  let inner_evolvers = inner_evolvers.copy()
  let underlying = underlying.clone()
  let hedge = hedge.clone()
  let rebate_product = ExerciseAdapter::new(rebate)
  let hedge_rebate_product = ExerciseAdapter::new(hedge_rebate)
  let callable_product = CallSpecifiedMultiProduct::new(
    hedge,
    hedge_strategy.clone(),
    rebate=hedge_rebate_product as &@marketmodels.MarketModelMultiProduct,
  )
  let composite = @products.MultiProductComposite::new()
  @products.MarketModelComposite::add(
    composite,
    underlying as &@marketmodels.MarketModelMultiProduct,
  )
  @products.MarketModelComposite::add(
    composite,
    rebate_product as &@marketmodels.MarketModelMultiProduct,
  )
  @products.MarketModelComposite::add(
    composite,
    hedge as &@marketmodels.MarketModelMultiProduct,
  )
  @products.MarketModelComposite::add(
    composite,
    hedge_rebate_product as &@marketmodels.MarketModelMultiProduct,
  )
  @products.MarketModelComposite::add(
    composite,
    DecoratedHedge::new(callable_product)
    as &@marketmodels.MarketModelMultiProduct,
  )
  @products.MarketModelComposite::finalize(composite)
  // Keep the hedge that the composite advances and records during the outer path.
  guard as_decorated_hedge(@products.MarketModelComposite::item(composite, 4))
    is Some(callable_hedge) else {
    return @base.ql_fail(
      "UpperBoundEngine: composite item 4 is not a DecoratedHedge",
    )
  }

  let underlying_offset = 0
  let underlying_size = underlying.number_of_products()
  let rebate_offset = underlying_size
  let hedge_offset = rebate_offset + rebate_product.number_of_products()
  let hedge_size = hedge.number_of_products()
  let hedge_rebate_offset = hedge_offset + hedge_size
  let evolution = @products.MarketModelComposite::evolution_checked(composite)
  let evolution_times = evolution.evolution_times()
  let number_steps = evolution_times.length()
  let exercise_times = @marketmodels.isInSubset(
    evolution_times,
    hedge_strategy.exercise_times(),
  )
  let composite_product : &@marketmodels.MarketModelMultiProduct = composite
  let number_products = composite_product.number_of_products()
  let max_cash_flows = composite_product.max_number_of_cash_flows_per_product_per_step()
  let number_cash_flows_this_step = Array::make(number_products, 0)
  let cash_flows_generated = Array::makei(number_products, _ => {
    Array::make(max_cash_flows, @marketmodels.CashFlow::new(0, 0.0))
  })
  let discounters = []
  for cash_flow_time in composite_product.possible_cash_flow_times() {
    discounters.push(
      @marketmodels.MarketModelDiscounter::new(
        cash_flow_time,
        evolution.rate_times(),
      ),
    )
  }
  {
    evolver,
    inner_evolvers,
    composite,
    callable_hedge,
    initial_numeraire_value,
    underlying_offset,
    underlying_size,
    hedge_offset,
    hedge_size,
    rebate_offset,
    hedge_rebate_offset,
    number_products,
    number_steps,
    exercise_times,
    number_cash_flows_this_step,
    cash_flows_generated,
    discounters,
  }
}

///|
fn UpperBoundEngine::collect_cash_flows(
  self : Self,
  current_step : Int32,
  principal_in_numeraire_portfolio : Double,
  begin_product : Int32,
  end_product : Int32,
) -> Double raise {
  let numeraire = self.evolver.numeraires()[current_step]
  let mut numeraire_units = 0.0
  for i in begin_product..<end_product {
    for j in 0..<self.number_cash_flows_this_step[i] {
      let cash_flow = self.cash_flows_generated[i][j]
      let discounter = self.discounters[cash_flow.time_index()]
      numeraire_units += cash_flow.amount() *
        discounter.numeraireBonds(self.evolver.current_state(), numeraire)
    }
  }
  numeraire_units / principal_in_numeraire_portfolio
}

///|
pub fn UpperBoundEngine::singlePathValue(
  self : Self,
  inner_paths : Int32,
) -> (Double, Double) raise {
  let mut maximum_value = -1.7976931348623157e308
  let mut numeraires_held = 0.0
  let mut weight = self.evolver.start_new_path()
  self.callable_hedge.clear()
  @marketmodels.MarketModelMultiProduct::reset(
    self.composite as &@marketmodels.MarketModelMultiProduct,
  )
  self.callable_hedge.disable_callability()
  let mut principal_in_numeraire_portfolio = 1.0
  let mut exercise = 0

  for k in 0..<self.number_steps {
    weight *= self.evolver.advance_step()
    let current_state = self.evolver.current_state()
    ignore(
      @marketmodels.MarketModelMultiProduct::next_time_step(
        self.composite as &@marketmodels.MarketModelMultiProduct,
        current_state,
        self.number_cash_flows_this_step,
        self.cash_flows_generated,
      ),
    )
    let underlying_cash_flows = self.collect_cash_flows(
      k,
      principal_in_numeraire_portfolio,
      self.underlying_offset,
      self.underlying_offset + self.underlying_size,
    )
    let hedge_cash_flows = self.collect_cash_flows(
      k,
      principal_in_numeraire_portfolio,
      self.hedge_offset,
      self.hedge_offset + self.hedge_size,
    )
    let rebate_cash_flow = self.collect_cash_flows(
      k,
      principal_in_numeraire_portfolio,
      self.rebate_offset,
      self.rebate_offset + 1,
    )
    let hedge_rebate_cash_flow = self.collect_cash_flows(
      k,
      principal_in_numeraire_portfolio,
      self.hedge_rebate_offset,
      self.hedge_rebate_offset + 1,
    )
    numeraires_held += underlying_cash_flows - hedge_cash_flows

    if self.exercise_times[k] {
      let mut unexercised_hedge_value = 0.0
      if k != self.number_steps - 1 {
        let current_evolver = self.inner_evolvers[exercise]
        exercise += 1
        current_evolver.set_initial_state(current_state)
        self.callable_hedge.stop_recording()
        self.callable_hedge.enable_callability()
        self.callable_hedge.save()
        let product : &@marketmodels.MarketModelMultiProduct = self.callable_hedge
        let engine = @marketmodels.AccountingEngine::new(
          current_evolver, product, 1.0,
        )
        let inner_stats : @statistics.SequenceStatisticsInc = @statistics.SequenceStatisticsInc::new(
          dimension=self.callable_hedge.product.number_of_products(),
        )
        engine.multiplePathValues(inner_stats, inner_paths)
        let values = inner_stats.mean()
        let mut sum = 0.0
        for value in values {
          sum += value
        }
        unexercised_hedge_value = sum / principal_in_numeraire_portfolio
        self.callable_hedge.disable_callability()
        self.callable_hedge.start_recording()
      }

      let mut portfolio_value = numeraires_held
      if self.callable_hedge.exercise(current_state) {
        portfolio_value += rebate_cash_flow - hedge_rebate_cash_flow
        numeraires_held += unexercised_hedge_value - hedge_rebate_cash_flow
      } else {
        portfolio_value += rebate_cash_flow - unexercised_hedge_value
      }
      maximum_value = maximum_value.max(portfolio_value)
    }

    if k < self.number_steps - 1 {
      let numeraires = self.evolver.numeraires()
      let numeraire = numeraires[k]
      let next_numeraire = numeraires[k + 1]
      principal_in_numeraire_portfolio *= current_state.discount_ratio(
        numeraire, next_numeraire,
      )
    }
  }

  maximum_value = maximum_value.max(numeraires_held)
  (maximum_value * self.initial_numeraire_value, weight)
}

///|
pub fn UpperBoundEngine::multiplePathValues(
  self : Self,
  stats : @statistics.Statistics,
  outer_paths : Int32,
  inner_paths : Int32,
) -> Unit raise {
  for _ in 0..<outer_paths {
    let result = self.singlePathValue(inner_paths)
    stats.add(result.0, weight=result.1)
  }
}
