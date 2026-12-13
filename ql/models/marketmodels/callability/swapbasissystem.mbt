// Ported from QuantLib v1.44 ql/models/marketmodels/callability/swapbasissystem.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/swapbasissystem.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
// K0033: rebuild an independent snapshot from the private, validated grid.
fn clone_callability_evolution(
  evolution : @marketmodels.EvolutionDescription,
) -> @marketmodels.EvolutionDescription {
  if evolution.number_of_rates() == 0 {
    return @marketmodels.EvolutionDescription::default()
  }
  try! @marketmodels.EvolutionDescription::new(
    evolution.rate_times(),
    evolution_times=evolution.evolution_times(),
    relevance_rates=evolution.relevance_rates(),
  )
}

///|
pub struct SwapBasisSystem {
  priv rate_times : Array[Double]
  priv exercise_times : Array[Double]
  priv mut current_index : Int32
  priv rate_index : Array[Int32]
  priv evolution : @marketmodels.EvolutionDescription
}

///|
pub fn SwapBasisSystem::new(
  rate_times : Array[Double],
  exercise_times : Array[Double],
) -> Self raise @base.QlError {
  let rate_index = Array::make(exercise_times.length(), 0)
  let mut j = 0
  for i = 0; i < exercise_times.length(); i = i + 1 {
    while j < rate_times.length() && rate_times[j] < exercise_times[i] {
      j = j + 1
    }
    rate_index[i] = j
  }
  {
    rate_times: rate_times.copy(),
    exercise_times: exercise_times.copy(),
    current_index: 0,
    rate_index,
    evolution: @marketmodels.EvolutionDescription::new(
      rate_times[:],
      evolution_times=exercise_times[:],
    ),
  }
}

///|
pub fn SwapBasisSystem::number_of_exercises(self : Self) -> Int32 {
  self.exercise_times.length()
}

///|
pub fn SwapBasisSystem::number_of_functions(self : Self) -> Array[Int32] {
  let sizes = Array::make(self.exercise_times.length(), 3)
  if self.rate_index[self.exercise_times.length() - 1] ==
    self.rate_times.length() - 2 {
    sizes[sizes.length() - 1] = 2
  }
  sizes
}

///|
pub fn SwapBasisSystem::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  clone_callability_evolution(self.evolution)
}

///|
pub fn SwapBasisSystem::next_step(
  self : Self,
  _state : &@marketmodels.CurveState,
) -> Unit {
  self.current_index = self.current_index + 1
}

///|
pub fn SwapBasisSystem::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn SwapBasisSystem::is_exercise_time(self : Self) -> Array[Bool] {
  Array::make(self.exercise_times.length(), true)
}

///|
pub fn SwapBasisSystem::values(
  self : Self,
  state : &@marketmodels.CurveState,
  results : Array[Double],
) -> Unit raise @base.QlError {
  let rate_index = self.rate_index[self.current_index - 1]
  results.clear()
  results.push(1.0)
  results.push(state.forward_rate(rate_index))
  if rate_index < self.rate_times.length() - 2 {
    results.push(state.coterminal_swap_rate(rate_index + 1))
  }
}

///|
pub fn SwapBasisSystem::clone(self : Self) -> &MarketModelBasisSystem {
  let cloned : SwapBasisSystem = {
    rate_times: self.rate_times.copy(),
    exercise_times: self.exercise_times.copy(),
    current_index: self.current_index,
    rate_index: self.rate_index.copy(),
    evolution: clone_callability_evolution(self.evolution),
  }
  cloned as &MarketModelBasisSystem
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn number_of_exercises(
  self,
) {
  self.number_of_exercises()
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn number_of_data(
  self,
) {
  self.number_of_functions()
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn evolution(self) {
  self.evolution()
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn next_step(
  self,
  state,
) {
  self.next_step(state)
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn reset(self) {
  self.reset()
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn is_exercise_time(
  self,
) {
  self.is_exercise_time()
}

///|
pub impl MarketModelNodeDataProvider for SwapBasisSystem with fn values(
  self,
  state,
  results,
) {
  self.values(state, results)
}

///|
pub impl MarketModelBasisSystem for SwapBasisSystem with fn number_of_functions(
  self,
) {
  self.number_of_functions()
}

///|
pub impl MarketModelBasisSystem for SwapBasisSystem with fn clone(self) {
  self.clone()
}
