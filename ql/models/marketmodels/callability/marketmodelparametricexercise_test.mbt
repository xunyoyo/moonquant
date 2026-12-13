///|
priv struct ParametricDataProviderFixture {
  flags : Array[Bool]
  variable_counts : Array[Int32]
  grid : @marketmodels.EvolutionDescription
  mut step : Int32
}

///|
impl @montecarlo.ParametricExercise for ParametricDataProviderFixture with fn number_of_variables(
  self,
) {
  self.variable_counts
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
  exercise_index,
  parameters,
  variables,
) {
  exercise_index == 0 && variables[0] >= parameters[0]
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
    ..self,
    flags: self.flags.copy(),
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
  self,
) {
  self.grid
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn next_step(
  self,
  _,
) {
  self.step += 1
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn reset(
  self,
) {
  self.step = 0
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn is_exercise_time(
  self,
) {
  self.flags
}

///|
impl @callability.MarketModelNodeDataProvider for ParametricDataProviderFixture with fn values(
  self,
  _,
  results,
) {
  @base.ql_require(
    results.length() == self.variable_counts[self.step - 1],
    "unexpected variable buffer length",
  )
  for i in 0..<results.length() {
    results[i] = 1.0
  }
}

///|
fn parametric_provider_fixture(
  counts : Array[Int32],
) -> ParametricDataProviderFixture raise @base.QlError {
  {
    flags: [true, true],
    variable_counts: counts,
    grid: @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5]),
    step: 0,
  }
}

///|
test "MarketModelParametricExercise forwards variable counts through node data provider" {
  let fixture = parametric_provider_fixture([2, 4])
  let exercise : &@callability.MarketModelParametricExercise = fixture
  let provider : &@callability.MarketModelNodeDataProvider = exercise
  assert_eq(provider.number_of_data(), [2, 4])
}
