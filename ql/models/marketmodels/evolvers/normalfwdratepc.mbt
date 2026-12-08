// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/normalfwdratepc.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/normalfwdratepc.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Chiara Fornarola

///|
/// Predictor-corrector evolution of normal forward rates.
pub struct NormalFwdRatePc {
  priv market_model : &@marketmodels.MarketModel
  priv numeraires_ : Array[Int32]
  priv initial_step : Int32
  priv generator : &@marketmodels.BrownianGenerator
  priv number_of_rates : Int32
  priv curve_state : @curvestates.LMMCurveState
  priv mut current_step_ : Int32
  priv forwards : Array[Double]
  priv initial_forwards : Array[Double]
  priv drifts1 : Array[Double]
  priv drifts2 : Array[Double]
  priv initial_drifts : Array[Double]
  priv brownians : Array[Double]
  priv alive : Array[Int32]
  priv calculators : Array[@driftcomputation.LMMNormalDriftCalculator]
}

///|
pub fn NormalFwdRatePc::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  let evolution = market_model.evolution()
  @marketmodels.checkCompatibility(evolution, numeraires)
  let number_of_rates = market_model.number_of_rates()
  let factors = market_model.number_of_factors()
  let steps = evolution.number_of_steps()
  let generator = factory.create(factors, steps - initial_step)
  let alive = evolution.first_alive_rate()
  let calculators = []
  for step in 0..<steps {
    calculators.push(
      @driftcomputation.LMMNormalDriftCalculator::new(
        market_model.pseudo_root(step),
        evolution.rate_taus(),
        numeraires[step],
        alive[step],
      ),
    )
  }
  let initial_rates = market_model.initial_rates().copy()
  let self = {
    market_model,
    numeraires_: numeraires.to_owned(),
    initial_step,
    generator,
    number_of_rates,
    curve_state: @curvestates.LMMCurveState::new(evolution.rate_times()),
    current_step_: initial_step,
    forwards: initial_rates.copy(),
    initial_forwards: initial_rates.copy(),
    drifts1: Array::make(number_of_rates, 0.0),
    drifts2: Array::make(number_of_rates, 0.0),
    initial_drifts: Array::make(number_of_rates, 0.0),
    brownians: Array::make(factors, 0.0),
    alive,
    calculators,
  }
  self.set_forwards(self.initial_forwards)
  self
}

///|
fn NormalFwdRatePc::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    forwards.length() == self.number_of_rates,
    "mismatch between forwards and rateTimes",
  )
  self.calculators[self.initial_step].compute_forwards(
    forwards,
    self.initial_drifts,
  )
}

///|
pub impl @marketmodels.MarketModelEvolver for NormalFwdRatePc with fn advance_step(
  self,
) -> Double raise {
  let step = self.current_step_
  let alive = self.alive[step]
  if step > self.initial_step {
    self.calculators[step].compute_forwards(self.forwards, self.drifts1)
  } else {
    for i in 0..<self.number_of_rates {
      self.drifts1[i] = self.initial_drifts[i]
    }
  }
  let weight = self.generator.next_step(self.brownians)
  let root = self.market_model.pseudo_root(step)
  for i in alive..<self.number_of_rates {
    self.forwards[i] += self.drifts1[i]
    for factor in 0..<root.columns() {
      self.forwards[i] += root[(i, factor)] * self.brownians[factor]
    }
  }
  self.calculators[step].compute_forwards(self.forwards, self.drifts2)
  for i in alive..<self.number_of_rates {
    self.forwards[i] += (self.drifts2[i] - self.drifts1[i]) / 2.0
  }
  self.curve_state.set_on_forward_rates(self.forwards)
  self.current_step_ += 1
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for NormalFwdRatePc with fn numeraires(
  self,
) {
  self.numeraires_.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for NormalFwdRatePc with fn start_new_path(
  self,
) -> Double raise {
  self.current_step_ = self.initial_step
  for i in 0..<self.number_of_rates {
    self.forwards[i] = self.initial_forwards[i]
  }
  self.generator.next_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for NormalFwdRatePc with fn current_step(
  self,
) {
  self.current_step_
}

///|
pub impl @marketmodels.MarketModelEvolver for NormalFwdRatePc with fn current_state(
  self,
) {
  self.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for NormalFwdRatePc with fn set_initial_state(
  self,
  state,
) {
  self.set_forwards(state.forward_rates())
}

///|
pub extend NormalFwdRatePc with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
