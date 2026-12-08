// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalcotswapratepc.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/lognormalcotswapratepc.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006, 2007 Mark Joshi
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Cristina Duminuco

///|
/// Predictor-corrector evolution of coterminal swap rates.
pub struct LogNormalCotSwapRatePc {
  priv path : LogNormalEvolver
  priv curve_state : @curvestates.CoterminalSwapCurveState
  priv calculators : Array[@driftcomputation.SMMDriftCalculator]
  priv corrected_drifts : Array[Double]
}

///|
pub fn LogNormalCotSwapRatePc::new(
  market_model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  numeraires : ArrayView[Int32],
  initial_step~ : Int32 = 0,
) -> Self raise {
  let evolution = market_model.evolution()
  let curve_state = @curvestates.CoterminalSwapCurveState::new(
    evolution.rate_times(),
  )
  let path = LogNormalEvolver::new(
    market_model, factory, numeraires, initial_step, evolution,
  )
  let taus = evolution.rate_taus()
  let calculators = []
  for step in 0..<evolution.number_of_steps() {
    let pseudo_root = market_model.pseudo_root(step)
    calculators.push(
      @driftcomputation.SMMDriftCalculator::new(
        pseudo_root,
        path.displacements,
        taus,
        path.numeraires[step],
        path.alive[step],
      ),
    )
    path.add_fixed_drifts(pseudo_root)
  }
  let self = {
    path,
    curve_state,
    calculators,
    corrected_drifts: Array::make(path.log_rates.length(), 0.0),
  }
  self.set_coterminal_swap_rates(market_model.initial_rates())
  self
}

///|
pub fn LogNormalCotSwapRatePc::set_coterminal_swap_rates(
  self : Self,
  rates : ArrayView[Double],
) -> Unit raise @base.QlError {
  let path = self.path
  let logs = path.displaced_logs(
    rates, "mismatch between swapRates and rateTimes",
  )
  self.curve_state.set_on_coterminal_swap_rates(rates)
  self.calculators[path.initial_step].compute(
    self.curve_state,
    path.initial_drifts,
  )
  path.initial_log_rates = logs
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalCotSwapRatePc with fn advance_step(
  self,
) {
  let path = self.path
  path.require_step()
  let step = path.current_step
  let calculator = self.calculators[step]
  let drifts = if step > path.initial_step {
    calculator.compute(self.curve_state, path.drifts)
    path.drifts
  } else {
    path.initial_drifts
  }

  let weight = path.generator.next_step(path.brownians)
  let pseudo_root = path.market_model.pseudo_root(step)
  path.predict_rates(pseudo_root, drifts)
  self.curve_state.set_on_coterminal_swap_rates(path.rates)
  calculator.compute(self.curve_state, self.corrected_drifts)

  path.correct_swap_rates(drifts, self.corrected_drifts)
  self.curve_state.set_on_coterminal_swap_rates(path.rates)
  path.current_step += 1
  weight
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalCotSwapRatePc with fn numeraires(
  self,
) {
  // Snapshot of the C++ const reference (K0033).
  self.path.numeraires.copy()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalCotSwapRatePc with fn start_new_path(
  self,
) {
  self.path.start_new_path()
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalCotSwapRatePc with fn current_step(
  self,
) {
  self.path.current_step
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalCotSwapRatePc with fn current_state(
  self,
) {
  self.curve_state
}

///|
pub impl @marketmodels.MarketModelEvolver for LogNormalCotSwapRatePc with fn set_initial_state(
  self,
  state,
) {
  // The C++ downcast is followed by a virtual call to coterminalSwapRates.
  self.set_coterminal_swap_rates(state.coterminal_swap_rates())
}

///|
pub extend LogNormalCotSwapRatePc with @marketmodels.MarketModelEvolver::{
  numeraires,
  start_new_path,
  advance_step,
  current_step,
  current_state,
  set_initial_state,
}
