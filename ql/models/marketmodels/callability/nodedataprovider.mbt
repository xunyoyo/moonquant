// Ported from QuantLib v1.44 ql/models/marketmodels/callability/nodedataprovider.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait MarketModelNodeDataProvider {
  fn number_of_exercises(Self) -> Int32
  fn number_of_data(Self) -> Array[Int32]
  fn evolution(Self) -> @marketmodels.EvolutionDescription
  fn next_step(Self, &@marketmodels.CurveState) -> Unit raise @base.QlError
  fn reset(Self) -> Unit
  fn is_exercise_time(Self) -> Array[Bool]
  fn values(Self, &@marketmodels.CurveState, Array[Double]) -> Unit raise @base.QlError
}
