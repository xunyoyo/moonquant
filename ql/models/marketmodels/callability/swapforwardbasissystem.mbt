// Ported from QuantLib v1.44 ql/models/marketmodels/callability/swapforwardbasissystem.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/swapforwardbasissystem.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Mark Joshi

///|
pub struct SwapForwardBasisSystem {
  priv rate_times : Array[Double]
  priv exercise_times : Array[Double]
  priv mut current_index : Int32
  priv rate_index : Array[Int32]
  priv evolution : @marketmodels.EvolutionDescription
}

///|
pub fn SwapForwardBasisSystem::new(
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
pub fn SwapForwardBasisSystem::number_of_exercises(self : Self) -> Int32 {
  self.exercise_times.length()
}

///|
pub fn SwapForwardBasisSystem::number_of_functions(self : Self) -> Array[Int32] {
  let sizes = Array::make(self.exercise_times.length(), 10)
  if self.rate_index[self.exercise_times.length() - 1] ==
    self.rate_times.length() - 3 {
    sizes[sizes.length() - 1] = 6
  }
  if self.rate_index[self.exercise_times.length() - 1] ==
    self.rate_times.length() - 2 {
    sizes[sizes.length() - 1] = 3
  }
  sizes
}

///|
pub fn SwapForwardBasisSystem::evolution(
  self : Self,
) -> @marketmodels.EvolutionDescription {
  clone_callability_evolution(self.evolution)
}

///|
pub fn SwapForwardBasisSystem::next_step(
  self : Self,
  _state : &@marketmodels.CurveState,
) -> Unit {
  self.current_index = self.current_index + 1
}

///|
pub fn SwapForwardBasisSystem::reset(self : Self) -> Unit {
  self.current_index = 0
}

///|
pub fn SwapForwardBasisSystem::is_exercise_time(self : Self) -> Array[Bool] {
  Array::make(self.exercise_times.length(), true)
}

///|
pub fn SwapForwardBasisSystem::values(
  self : Self,
  state : &@marketmodels.CurveState,
  results : Array[Double],
) -> Unit raise @base.QlError {
  let rate_index = self.rate_index[self.current_index - 1]
  results.clear()
  if rate_index < self.rate_times.length() - 3 {
    let x = state.forward_rate(rate_index)
    let y = state.coterminal_swap_rate(rate_index + 1)
    let z = state.discount_ratio(rate_index, self.rate_times.length() - 1)
    results.push(1.0)
    results.push(x)
    results.push(y)
    results.push(z)
    results.push(x * y)
    results.push(y * z)
    results.push(z * x)
    results.push(x * x)
    results.push(y * y)
    results.push(z * z)
  } else if rate_index == self.rate_times.length() - 3 {
    let x = state.forward_rate(rate_index)
    let y = state.forward_rate(rate_index + 1)
    results.push(1.0)
    results.push(x)
    results.push(y)
    results.push(x * x)
    results.push(x * y)
    results.push(y * y)
  } else {
    let x = state.forward_rate(rate_index)
    results.push(1.0)
    results.push(x)
    results.push(x * x)
  }
}

///|
pub fn SwapForwardBasisSystem::clone(self : Self) -> &MarketModelBasisSystem {
  let cloned : SwapForwardBasisSystem = {
    rate_times: self.rate_times.copy(),
    exercise_times: self.exercise_times.copy(),
    current_index: self.current_index,
    rate_index: self.rate_index.copy(),
    evolution: clone_callability_evolution(self.evolution),
  }
  cloned as &MarketModelBasisSystem
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn number_of_exercises(
  self,
) {
  self.number_of_exercises()
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn number_of_data(
  self,
) {
  self.number_of_functions()
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn evolution(
  self,
) {
  self.evolution()
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn next_step(
  self,
  state,
) {
  self.next_step(state)
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn reset(
  self,
) {
  self.reset()
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn is_exercise_time(
  self,
) {
  self.is_exercise_time()
}

///|
pub impl MarketModelNodeDataProvider for SwapForwardBasisSystem with fn values(
  self,
  state,
  results,
) {
  self.values(state, results)
}

///|
pub impl MarketModelBasisSystem for SwapForwardBasisSystem with fn number_of_functions(
  self,
) {
  self.number_of_functions()
}

///|
pub impl MarketModelBasisSystem for SwapForwardBasisSystem with fn clone(self) {
  self.clone()
}
