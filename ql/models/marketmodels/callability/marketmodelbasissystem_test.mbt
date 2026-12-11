///|
priv struct BasisDataProviderFixture {
  function_counts : Array[Int32]
  mut resets : Int32
}

///|
impl @callability.MarketModelBasisSystem for BasisDataProviderFixture with fn number_of_functions(
  self,
) {
  self.function_counts.copy()
}

///|
impl @callability.MarketModelBasisSystem for BasisDataProviderFixture with fn clone(
  self,
) {
  let copy : BasisDataProviderFixture = {
    function_counts: self.function_counts.copy(),
    resets: self.resets,
  }
  copy
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn number_of_exercises(
  self,
) {
  self.function_counts.length()
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn number_of_data(
  self,
) {
  @callability.MarketModelBasisSystem::number_of_data_impl(self)
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn evolution(
  _,
) {
  @marketmodels.EvolutionDescription::default()
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn next_step(
  _,
  _,
) {
  ()
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn reset(
  self,
) {
  self.resets += 1
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn is_exercise_time(
  _,
) {
  []
}

///|
impl @callability.MarketModelNodeDataProvider for BasisDataProviderFixture with fn values(
  _,
  _,
  _,
) {
  ()
}

///|
test "MarketModelBasisSystem forwards basis function counts through node data provider" {
  let fixture : BasisDataProviderFixture = {
    function_counts: [3, 2, 1],
    resets: 0,
  }
  let basis : &@callability.MarketModelBasisSystem = fixture
  let provider : &@callability.MarketModelNodeDataProvider = basis
  assert_eq(provider.number_of_data(), [3, 2, 1])
  fixture.function_counts[0] = 4
  assert_eq(provider.number_of_data(), [4, 2, 1])
  provider.reset()
  assert_eq(fixture.resets, 1)
}
