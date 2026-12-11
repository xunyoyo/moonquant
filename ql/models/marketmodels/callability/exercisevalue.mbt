// Ported from QuantLib v1.44 ql/models/marketmodels/callability/exercisevalue.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub(open) trait MarketModelExerciseValue {
  fn number_of_exercises(Self) -> Int32
  fn evolution(Self) -> @marketmodels.EvolutionDescription
  fn possible_cash_flow_times(Self) -> Array[Double]
  fn next_step(Self, &@marketmodels.CurveState) -> Unit raise @base.QlError
  fn reset(Self) -> Unit
  fn is_exercise_time(Self) -> Array[Bool]
  fn value(Self, &@marketmodels.CurveState) -> @marketmodels.CashFlow raise @base.QlError
  fn clone(Self) -> &MarketModelExerciseValue
}
