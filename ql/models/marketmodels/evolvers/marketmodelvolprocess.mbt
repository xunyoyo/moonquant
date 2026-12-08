// Ported from QuantLib v1.44 ql/models/marketmodels/evolvers/marketmodelvolprocess.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
/// External volatility process for a displaced-diffusion LMM.
pub(open) trait MarketModelVolProcess {
  fn variates_per_step(Self) -> Int32
  fn number_steps(Self) -> Int32
  fn next_path(Self) -> Unit
  fn next_step(Self, ArrayView[Double]) -> Double raise
  fn step_sd(Self) -> Double raise @base.QlError
  // Implementations return a copy of the current state variables (K0033).
  fn state_variables(Self) -> Array[Double]
  fn number_state_variables(Self) -> Int32
}
