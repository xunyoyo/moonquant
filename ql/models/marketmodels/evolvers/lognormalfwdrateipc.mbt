// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateipc.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalfwdrateipc.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Mark Joshi

///|
/// Iterative predictor-corrector evolution in the terminal measure.
pub struct LogNormalFwdRateIpc {
  priv forward : ForwardRateEvolver
  priv g : Array[Double]
}

///|
pub fn LogNormalFwdRateIpc::new(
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
    terminal_requirement="terminal measure required for ipc ",
  )
  { forward, g: Array::make(forward.path.rates.length(), 0.0), }
}

///|
pub fn LogNormalFwdRateIpc::set_forwards(
  self : Self,
  forwards : ArrayView[Double],
) -> Unit raise @base.QlError {
  self.forward.set_forwards(forwards)
}

///|
fn terminal_drift(
  covariance : @linear_algebra.Matrix,
  g : Array[Double],
  i : Int32,
) -> Double {
  let mut drift = 0.0
  for j in (i + 1)..<g.length() {
    drift -= g[j] * covariance[(i, j)]
  }
  drift
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateIpc with fn advance_step(
  self,
) {
  let path = self.forward.path
  path.require_step()
  let step = path.current_step
  let drifts = if step > path.initial_step {
    self.forward.calculators[step].compute_plain_forwards(
      path.rates,
      path.drifts,
    )
    path.drifts
  } else {
    path.initial_drifts
  }

  let weight = path.generator.next_step(path.brownians)
  let pseudo_root = path.market_model.pseudo_root(step)
  let covariance = path.market_model.covariance(step)
  let fixed = path.fixed_drifts[step]
  for i in (path.rates.length() - 1)>=..path.alive[step] {
    let corrected_drift = terminal_drift(covariance, self.g, i)
    path.evolve_rate(
      pseudo_root,
      i,
      0.5 * (drifts[i] + corrected_drift) + fixed[i],
    )
    let tau = self.forward.rate_taus[i]
    let rate = path.rates[i]
    self.g[i] = tau * (rate + path.displacements[i]) / (1.0 + tau * rate)
  }

  self.forward.finish_step()
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateIpc with fn numeraires(
  self,
) {
  // Snapshot of the C++ const reference (K0033).
  self.forward.path.numeraires.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateIpc with fn start_new_path(
  self,
) {
  self.forward.path.start_new_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateIpc with fn current_step(
  self,
) {
  self.forward.path.current_step
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateIpc with fn current_state(
  self,
) {
  self.forward.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalFwdRateIpc with fn set_initial_state(
  self,
  state,
) {
  self.forward.set_forwards(state.forward_rates())
}

///|
pub extend LogNormalFwdRateIpc with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
