// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateiballand.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateiballand.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Sun Xiuxin

///|
/// Iterative Balland evolution in the terminal measure.
pub struct LogNormalFwdRateiBalland {
  priv forward : ForwardRateEvolver
}

///|
pub fn LogNormalFwdRateiBalland::new(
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
    terminal_requirement="terminal measure required for iBalland ",
  )
  { forward, }
}

///|
pub fn LogNormalFwdRateiBalland::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  self.forward.set_forwards(forwards)
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateiBalland with fn advance_step(
  self,
) {
  let path = self.forward.path
  path.require_step()
  let step = path.current_step
  let weight = path.generator.next_step(path.brownians)
  let pseudo_root = path.market_model.pseudo_root(step)
  let covariance = path.market_model.covariance(step)
  let fixed = path.fixed_drifts[step]
  let initial_rates = path.market_model.initial_rates()
  let g = Array::make(path.rates.length(), 0.0)
  let last = path.rates.length() - 1
  for i in last>=..path.alive[step] {
    let drift = if i == last {
      fixed[i]
    } else {
      terminal_drift(covariance, g, i) + fixed[i]
    }
    path.evolve_rate(pseudo_root, i, drift)
    let blended = (initial_rates[i] * path.rates[i]).sqrt()
    let tau = self.forward.rate_taus[i]
    g[i] = tau * (blended + path.displacements[i]) / (1.0 + tau * blended)
  }

  self.forward.finish_step()
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateiBalland with fn numeraires(
  self,
) {
  // Snapshot of the C++ const reference (K0033).
  self.forward.path.numeraires.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateiBalland with fn start_new_path(
  self,
) {
  self.forward.path.start_new_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateiBalland with fn current_step(
  self,
) {
  self.forward.path.current_step
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateiBalland with fn current_state(
  self,
) {
  self.forward.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateiBalland with fn set_initial_state(
  self,
  state,
) {
  self.forward.set_forwards(state.forward_rates())
}

///|
pub extend LogNormalFwdRateiBalland with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
