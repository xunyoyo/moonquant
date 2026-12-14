// Ported from QuantLib v1.44 ql/models/marketmodels/callability/lsstrategy.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/callability/lsstrategy.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Mark Joshi

///|
pub struct LongstaffSchwartzExerciseStrategy {
  priv basis_system : &MarketModelBasisSystem
  priv basis_coefficients : Array[Array[Double]]
  priv exercise : &MarketModelExerciseValue
  priv control : &MarketModelExerciseValue
  priv numeraires : Array[Int32]
  priv mut current_index : Int32
  priv mut principal_in_numeraire_portfolio : Double
  priv mut new_principal : Double
  priv exercise_times : Array[Double]
  priv relevant_times : Array[Double]
  priv is_basis_time : Array[Bool]
  priv is_rebate_time : Array[Bool]
  priv is_control_time : Array[Bool]
  priv is_exercise_time : Array[Bool]
  priv rebate_discounters : Array[@marketmodels.MarketModelDiscounter]
  priv control_discounters : Array[@marketmodels.MarketModelDiscounter]
  priv basis_values : Array[Array[Double]]
  priv exercise_index : Array[Int32]
}

///|
pub fn LongstaffSchwartzExerciseStrategy::new(
  basis_system : &MarketModelBasisSystem,
  basis_coefficients : Array[Array[Double]],
  evolution : @marketmodels.EvolutionDescription,
  numeraires : Array[Int32],
  exercise : &MarketModelExerciseValue,
  control : &MarketModelExerciseValue,
) -> Self raise @base.QlError {
  let basis_system = MarketModelBasisSystem::clone(basis_system)
  let exercise = MarketModelExerciseValue::clone(exercise)
  let control = MarketModelExerciseValue::clone(control)
  @marketmodels.checkCompatibility(evolution, numeraires[:])
  let relevant_times = evolution.evolution_times()
  let is_basis_time = @marketmodels.isInSubset(
    relevant_times[:],
    MarketModelNodeDataProvider::evolution(basis_system).evolution_times()[:],
  )
  let is_rebate_time = @marketmodels.isInSubset(
    relevant_times[:],
    MarketModelExerciseValue::evolution(exercise).evolution_times()[:],
  )
  let is_control_time = @marketmodels.isInSubset(
    relevant_times[:],
    MarketModelExerciseValue::evolution(control).evolution_times()[:],
  )
  let exercise_flags = MarketModelExerciseValue::is_exercise_time(exercise)
  let exercise_index = Array::make(relevant_times.length(), 0)
  let is_exercise_time = Array::make(relevant_times.length(), false)
  let exercise_times = []
  let mut exercises = 0
  let mut idx = 0
  for i = 0; i < relevant_times.length(); i = i + 1 {
    exercise_index[i] = exercises
    if is_rebate_time[i] {
      is_exercise_time[i] = exercise_flags[idx]
      idx += 1
      if is_exercise_time[i] {
        exercise_times.push(relevant_times[i])
        exercises += 1
      }
    }
  }
  let rate_times = evolution.rate_times()
  let rebate_discounters = MarketModelExerciseValue::possible_cash_flow_times(
    exercise,
  ).map(fn(time) {
    @marketmodels.MarketModelDiscounter::new(time, rate_times[:])
  })
  let control_discounters = MarketModelExerciseValue::possible_cash_flow_times(
    control,
  ).map(fn(time) {
    @marketmodels.MarketModelDiscounter::new(time, rate_times[:])
  })
  let basis_sizes = MarketModelBasisSystem::number_of_functions(basis_system)
  let basis_values = Array::make(
    MarketModelNodeDataProvider::number_of_exercises(basis_system),
    [],
  )
  for i = 0; i < basis_values.length(); i = i + 1 {
    basis_values[i] = Array::make(basis_sizes[i], 0.0)
  }
  {
    basis_system,
    basis_coefficients: basis_coefficients.map(fn(row) { row.copy() }),
    exercise,
    control,
    numeraires: numeraires.copy(),
    current_index: 0,
    principal_in_numeraire_portfolio: 1.0,
    new_principal: 1.0,
    exercise_times,
    relevant_times,
    is_basis_time,
    is_rebate_time,
    is_control_time,
    is_exercise_time,
    rebate_discounters,
    control_discounters,
    basis_values,
    exercise_index,
  }
}

///|
pub fn LongstaffSchwartzExerciseStrategy::exercise_times(
  self : Self,
) -> Array[Double] {
  self.exercise_times.copy()
}

///|
pub fn LongstaffSchwartzExerciseStrategy::relevant_times(
  self : Self,
) -> Array[Double] {
  self.relevant_times.copy()
}

///|
pub fn LongstaffSchwartzExerciseStrategy::reset(self : Self) -> Unit {
  MarketModelExerciseValue::reset(self.exercise)
  MarketModelExerciseValue::reset(self.control)
  MarketModelNodeDataProvider::reset(self.basis_system)
  self.current_index = 0
  self.principal_in_numeraire_portfolio = 1.0
  self.new_principal = 1.0
}

///|
pub fn LongstaffSchwartzExerciseStrategy::exercise(
  self : Self,
  current_state : &@marketmodels.CurveState,
) -> Bool raise @base.QlError {
  let exercise_index = self.exercise_index[self.current_index - 1]
  let exercise_cf = MarketModelExerciseValue::value(
    self.exercise,
    current_state,
  )
  let exercise_value = exercise_cf.amount() *
    self.rebate_discounters[exercise_cf.time_index()].numeraireBonds(
      current_state,
      self.numeraires[self.current_index - 1],
    ) /
    self.principal_in_numeraire_portfolio
  let control_cf = MarketModelExerciseValue::value(self.control, current_state)
  let control_value = control_cf.amount() *
    self.control_discounters[control_cf.time_index()].numeraireBonds(
      current_state,
      self.numeraires[self.current_index - 1],
    ) /
    self.principal_in_numeraire_portfolio
  MarketModelNodeDataProvider::values(
    self.basis_system,
    current_state,
    self.basis_values[exercise_index],
  )
  let alphas = self.basis_coefficients[exercise_index]
  let basis = self.basis_values[exercise_index]
  let mut continuation_value = control_value
  for i = 0; i < alphas.length(); i = i + 1 {
    continuation_value += alphas[i] * basis[i]
  }
  exercise_value >= continuation_value
}

///|
pub fn LongstaffSchwartzExerciseStrategy::next_step(
  self : Self,
  current_state : &@marketmodels.CurveState,
) -> Unit raise @base.QlError {
  self.principal_in_numeraire_portfolio = self.new_principal
  if self.is_rebate_time[self.current_index] {
    MarketModelExerciseValue::next_step(self.exercise, current_state)
  }
  if self.is_control_time[self.current_index] {
    MarketModelExerciseValue::next_step(self.control, current_state)
  }
  if self.is_basis_time[self.current_index] {
    MarketModelNodeDataProvider::next_step(self.basis_system, current_state)
  }
  if self.current_index < self.numeraires.length() - 1 {
    let numeraire = self.numeraires[self.current_index]
    let next_numeraire = self.numeraires[self.current_index + 1]
    self.new_principal *= current_state.discount_ratio(
      numeraire, next_numeraire,
    )
  }
  self.current_index += 1
}

///|
pub fn LongstaffSchwartzExerciseStrategy::clone(self : Self) -> Self {
  {
    basis_system: MarketModelBasisSystem::clone(self.basis_system),
    basis_coefficients: self.basis_coefficients.map(fn(row) { row.copy() }),
    exercise: MarketModelExerciseValue::clone(self.exercise),
    control: MarketModelExerciseValue::clone(self.control),
    numeraires: self.numeraires.copy(),
    current_index: self.current_index,
    principal_in_numeraire_portfolio: self.principal_in_numeraire_portfolio,
    new_principal: self.new_principal,
    exercise_times: self.exercise_times.copy(),
    relevant_times: self.relevant_times.copy(),
    is_basis_time: self.is_basis_time.copy(),
    is_rebate_time: self.is_rebate_time.copy(),
    is_control_time: self.is_control_time.copy(),
    is_exercise_time: self.is_exercise_time.copy(),
    rebate_discounters: self.rebate_discounters.copy(),
    control_discounters: self.control_discounters.copy(),
    basis_values: self.basis_values.map(fn(row) { row.copy() }),
    exercise_index: self.exercise_index.copy(),
  }
}

///|
pub fn LongstaffSchwartzExerciseStrategy::as_exercise_strategy(
  self : Self,
) -> @montecarlo.ExerciseStrategy[&@marketmodels.CurveState] {
  @montecarlo.ExerciseStrategy::new(
    exercise_times=fn() { self.exercise_times() },
    relevant_times=fn() { self.relevant_times() },
    reset=fn() { self.reset() },
    exercise=fn(state) raise { self.exercise(state) },
    next_step=fn(state) raise { self.next_step(state) },
    clone=fn() { self.clone().as_exercise_strategy() },
  )
}
