// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateballand.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateballand.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Sun Xiuxin

///|
/// Balland evolution with drift evaluated at geometric-mean forwards.
pub struct LogNormalFwdRateBalland {
  priv forward : ForwardRateEvolver
  priv corrected_drifts : Array[Double]
}

///|
pub fn LogNormalFwdRateBalland::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  let forward = ForwardRateEvolver::new(
    market_model,
    factory,
    numeraires,
    initial_step,
    use_covariance=true,
  )
  { forward, corrected_drifts: Array::make(forward.path.rates.length(), 0.0), }
}

///|
pub fn LogNormalFwdRateBalland::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  self.forward.set_forwards(forwards)
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateBalland with fn advance_step(
  self,
) {
  let path = self.forward.path
  path.require_step()
  let step = path.current_step
  let drifts = self.forward.compute_drifts()
  let weight = path.generator.next_step(path.brownians)
  let pseudo_root = path.market_model.pseudo_root(step)
  path.predict_rates(pseudo_root, drifts)

  let alive = path.alive[step]
  let initial_rates = path.market_model.initial_rates()
  for i in alive..<path.rates.length() {
    path.rates[i] = (path.rates[i] * initial_rates[i]).sqrt()
  }
  self.forward.calculators[step].compute_forwards(
    path.rates,
    self.corrected_drifts,
  )
  for i in alive..<path.rates.length() {
    path.log_rates[i] += self.corrected_drifts[i] - drifts[i]
    path.rates[i] = @math.exp(path.log_rates[i]) - path.displacements[i]
  }

  self.forward.finish_step()
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateBalland with fn numeraires(
  self,
) {
  // Snapshot of the C++ const reference (K0033).
  self.forward.path.numeraires.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateBalland with fn start_new_path(
  self,
) {
  self.forward.path.start_new_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateBalland with fn current_step(
  self,
) {
  self.forward.path.current_step
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateBalland with fn current_state(
  self,
) {
  self.forward.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateBalland with fn set_initial_state(
  self,
  state,
) {
  self.forward.set_forwards(state.forward_rates())
}

///|
pub extend LogNormalFwdRateBalland with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
