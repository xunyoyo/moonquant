// Ported from QuantLib v1.44 ql/methods/montecarlo/earlyexercisepathpricer.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Klaus Spanderen

///|
/// Path-state type information and path-size operation for early exercise.
pub struct EarlyExerciseTraits[PathType, StateType] {
  path_length : (PathType) -> Int32
  copy_state : (StateType) -> StateType
}

///|
/// Traits for scalar paths whose state is the current asset value.
pub fn EarlyExerciseTraits::for_path() -> EarlyExerciseTraits[Path, Double] {
  { path_length: path => path.length(), copy_state: state => state, }
}

///|
/// Traits for multi-asset paths whose state is an asset-value array.
pub fn EarlyExerciseTraits::for_multi_path() -> EarlyExerciseTraits[
  MultiPath,
  @linear_algebra.QlArray,
] {
  { path_length: path => path.path_size(), copy_state: state => state.copy(), }
}

///|
/// Number of time points in a path.
pub fn[PathType, StateType] EarlyExerciseTraits::path_length(
  self : EarlyExerciseTraits[PathType, StateType],
  path : PathType,
) -> Int32 {
  (self.path_length)(path)
}

///|
/// Early-exercise pricer callbacks for path value, state, and regression basis.
pub struct EarlyExercisePathPricer[PathType, StateType, TimeType, ValueType] {
  priv call : (PathType, TimeType) -> ValueType raise
  priv state : (PathType, TimeType) -> StateType raise
  priv basis_system : () -> Array[(StateType) -> ValueType raise] raise
}

///|
/// Copies the state values passed by value to QuantLib's basis functions.
pub(open) trait EarlyExerciseState {
  fn copy_state(self : Self) -> Self
}

///|
pub impl EarlyExerciseState for Double with fn copy_state(self) {
  self
}

///|
pub impl EarlyExerciseState for @linear_algebra.QlArray with fn copy_state(self) {
  self.copy()
}

///|
/// Creates an early-exercise path pricer from its virtual-method callbacks.
pub fn[PathType, StateType, TimeType, ValueType] EarlyExercisePathPricer::new(
  call~ : (PathType, TimeType) -> ValueType raise,
  state~ : (PathType, TimeType) -> StateType raise,
  basis_system~ : () -> Array[(StateType) -> ValueType raise] raise,
) -> EarlyExercisePathPricer[PathType, StateType, TimeType, ValueType] {
  { call, state, basis_system, }
}

///|
/// Prices a path at the supplied time.
pub fn[PathType, StateType, TimeType, ValueType] EarlyExercisePathPricer::call(
  self : EarlyExercisePathPricer[PathType, StateType, TimeType, ValueType],
  path : PathType,
  time : TimeType,
) -> ValueType raise {
  (self.call)(path, time)
}

///|
/// Returns the exercise state at the supplied time.
pub fn[PathType, StateType : EarlyExerciseState, TimeType, ValueType] EarlyExercisePathPricer::state(
  self : EarlyExercisePathPricer[PathType, StateType, TimeType, ValueType],
  path : PathType,
  time : TimeType,
) -> StateType raise {
  EarlyExerciseState::copy_state((self.state)(path, time))
}

///|
/// Returns the regression basis functions.
pub fn[PathType, StateType : EarlyExerciseState, TimeType, ValueType] EarlyExercisePathPricer::basis_system(
  self : EarlyExercisePathPricer[PathType, StateType, TimeType, ValueType],
) -> Array[(StateType) -> ValueType raise] raise {
  let functions = (self.basis_system)()
  functions.map(fn(basis_function) {
    fn(state) raise { basis_function(EarlyExerciseState::copy_state(state)) }
  })
}
