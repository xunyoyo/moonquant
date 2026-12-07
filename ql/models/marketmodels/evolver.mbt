// Ported from QuantLib v1.44 ql/models/marketmodels/evolver.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait MarketModelEvolver {
  fn numeraires(Self) -> Array[Int32]
  fn start_new_path(Self) -> Double raise
  fn advance_step(Self) -> Double raise
  fn current_step(Self) -> Int32
  fn current_state(Self) -> &CurveState
  fn set_initial_state(Self, &CurveState) -> Unit raise
}
