// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdratepc.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdratepc.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi

///|
/// Predictor-corrector evolution of displaced lognormal forward rates.
pub struct LogNormalFwdRatePc {
  priv forward : ForwardRatePc
}

///|
priv struct ForwardRatePc {
  market_model : &@marketmodels.MarketModel
  numeraires : Array[Int32]
  initial_step : Int32
  generator : &@marketmodels.BrownianGenerator
  fixed_drifts : Array[Array[Double]]
  number_of_rates : Int32
  curve_state : @curvestates.LMMCurveState
  mut current_step : Int32
  forwards : Array[Double]
  displacements : Array[Double]
  log_forwards : Array[Double]
  initial_log_forwards : Array[Double]
  drifts1 : Array[Double]
  drifts2 : Array[Double]
  initial_drifts : Array[Double]
  brownians : Array[Double]
  alive : Array[Int32]
  calculators : Array[@driftcomputation.LMMDriftCalculator]
}

///|
fn ForwardRatePc::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step : Int32,
) -> Self raise {
  let evolution = market_model.evolution()
  let number_of_rates = market_model.number_of_rates()
  let steps = evolution.number_of_steps()
  @marketmodels.checkCompatibility(evolution, numeraires)
  let generator = factory.create(
    market_model.number_of_factors(),
    steps - initial_step,
  )
  let displacements = market_model.displacements().copy()
  let calculators = []
  let fixed_drifts = []
  let alive = evolution.first_alive_rate()
  let rate_taus = evolution.rate_taus()
  for step in 0..<steps {
    let root = market_model.pseudo_root(step)
    calculators.push(
      @driftcomputation.LMMDriftCalculator::new(
        root,
        displacements,
        rate_taus,
        numeraires[step],
        alive[step],
      ),
    )
    let fixed = Array::make(number_of_rates, 0.0)
    for rate in 0..<number_of_rates {
      let mut variance = 0.0
      for factor in 0..<root.columns() {
        let loading = root[(rate, factor)]
        variance += loading * loading
      }
      fixed[rate] = -0.5 * variance
    }
    fixed_drifts.push(fixed)
  }
  let initial_rates = market_model.initial_rates().copy()
  let self = {
    market_model,
    numeraires: numeraires.to_owned(),
    initial_step,
    generator,
    fixed_drifts,
    number_of_rates,
    curve_state: @curvestates.LMMCurveState::new(evolution.rate_times()),
    current_step: initial_step,
    forwards: initial_rates,
    displacements,
    log_forwards: Array::make(number_of_rates, 0.0),
    initial_log_forwards: Array::make(number_of_rates, 0.0),
    drifts1: Array::make(number_of_rates, 0.0),
    drifts2: Array::make(number_of_rates, 0.0),
    initial_drifts: Array::make(number_of_rates, 0.0),
    brownians: Array::make(market_model.number_of_factors(), 0.0),
    alive,
    calculators,
  }
  self.set_forwards(initial_rates)
  self
}

///|
fn ForwardRatePc::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(
    forwards.length() == self.number_of_rates,
    "mismatch between forwards and rateTimes",
  )
  for i in 0..<self.number_of_rates {
    self.initial_log_forwards[i] = @math.ln(forwards[i] + self.displacements[i])
  }
  self.calculators[self.initial_step].compute_forwards(
    forwards,
    self.initial_drifts,
  )
}

///|
pub fn LogNormalFwdRatePc::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  {
    forward: ForwardRatePc::new(market_model, factory, numeraires, initial_step),
  }
}

///|
fn LogNormalFwdRatePc::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  self.forward.set_forwards(forwards)
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRatePc with fn advance_step(
  self,
) -> Double raise {
  let path = self.forward
  let step = path.current_step
  let alive = path.alive[step]
  if step > path.initial_step {
    path.calculators[step].compute_forwards(path.forwards, path.drifts1)
  } else {
    for i in 0..<path.number_of_rates {
      path.drifts1[i] = path.initial_drifts[i]
    }
  }
  let weight = path.generator.next_step(path.brownians)
  let root = path.market_model.pseudo_root(step)
  let fixed = path.fixed_drifts[step]
  for i in alive..<path.number_of_rates {
    path.log_forwards[i] += path.drifts1[i] + fixed[i]
    for factor in 0..<root.columns() {
      path.log_forwards[i] += root[(i, factor)] * path.brownians[factor]
    }
    path.forwards[i] = @math.exp(path.log_forwards[i]) - path.displacements[i]
  }
  path.calculators[step].compute_forwards(path.forwards, path.drifts2)
  for i in alive..<path.number_of_rates {
    path.log_forwards[i] += (path.drifts2[i] - path.drifts1[i]) / 2.0
    path.forwards[i] = @math.exp(path.log_forwards[i]) - path.displacements[i]
  }
  path.curve_state.set_on_forward_rates(path.forwards)
  path.current_step += 1
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRatePc with fn numeraires(
  self,
) {
  self.forward.numeraires.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRatePc with fn start_new_path(
  self,
) -> Double raise {
  let path = self.forward
  path.current_step = path.initial_step
  for i in 0..<path.number_of_rates {
    path.log_forwards[i] = path.initial_log_forwards[i]
  }
  path.generator.next_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRatePc with fn current_step(
  self,
) {
  self.forward.current_step
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRatePc with fn current_state(
  self,
) {
  self.forward.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRatePc with fn set_initial_state(
  self,
  state,
) {
  self.forward.set_forwards(state.forward_rates())
}

///|
pub extend LogNormalFwdRatePc with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
