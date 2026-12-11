///|
priv struct ParametricDataProviderFixture {
  variable_counts : Array[Int32]
}

///|
impl @montecarlo.ParametricExercise for ParametricDataProviderFixture with fn number_of_variables(
  self,
) {
  self.variable_counts.copy()
}

///|
impl @montecarlo.ParametricExercise for ParametricDataProviderFixture with fn number_of_parameters(
  self,
) {
  Array::make(self.variable_counts.length(), 1)
}

///|
impl @montecarlo.ParametricExercise for ParametricDataProviderFixture with fn exercise(
  _,
  _,
  _,
  _,
) {
  false
}

///|
impl @montecarlo.ParametricExercise for ParametricDataProviderFixture with fn guess(
  _,
  _,
  _,
) {
  ()
}

///|
impl @callability.MarketModelParametricExercise for ParametricDataProviderFixture with fn clone(
  self,
) {
  let copy : ParametricDataProviderFixture = {
    variable_counts: self.variable_counts.copy(),
  }
  copy
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn number_of_exercises(
  self,
) {
  self.variable_counts.length()
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn number_of_data(
  self,
) {
  @callability.MarketModelParametricExercise::number_of_data_impl(self)
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn evolution(
  _,
) {
  @marketmodels.EvolutionDescription::default()
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn next_step(
  _,
  _,
) {
  ()
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn reset(
  _,
) {
  ()
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn is_exercise_time(
  _,
) {
  []
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn values(
  _,
  _,
  _,
) {
  ()
}

///|
test "MarketModelParametricExercise forwards variable counts through node data provider" {
  let fixture : ParametricDataProviderFixture = { variable_counts: [2, 4], }
  let exercise : &@callability.MarketModelParametricExercise = fixture
  let provider : &@callability.MarketModelNodeDataProvider = exercise
  assert_eq(provider.number_of_data(), [2, 4])
}
