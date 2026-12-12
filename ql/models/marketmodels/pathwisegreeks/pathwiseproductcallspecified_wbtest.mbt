///|
struct DeflatedPathwiseProductFixture {
  cash_flow_times : Array[Double]
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn suggested_numeraires(
  _self,
) {
  [0, 1]
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn evolution(
  _self,
) {
  @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5], evolution_times=[
    0.5, 1.0,
  ]) catch {
    error => abort(error.message())
  }
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn possible_cash_flow_times(
  self,
) {
  self.cash_flow_times
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn number_of_products(
  _self,
) {
  1
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn max_number_of_cash_flows_per_product_per_step(
  _self,
) {
  1
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn already_deflated(
  _self,
) {
  true
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn reset(
  _self,
) {

}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn next_time_step(
  _self,
  _state,
  _counts,
  _cash_flows,
) {
  false
}

///|
impl @marketmodels.MarketModelPathwiseMultiProduct for DeflatedPathwiseProductFixture with fn clone(
  self,
) {
  let cloned : DeflatedPathwiseProductFixture = {
    cash_flow_times: self.cash_flow_times.copy(),
  }
  cloned as &@marketmodels.MarketModelPathwiseMultiProduct
}

///|
fn callspecified_test_strategy(
  exercise_time : Double,
) -> @montecarlo.ExerciseStrategy[&@marketmodels.CurveState] {
  @montecarlo.ExerciseStrategy::new(
    exercise_times=fn() { [exercise_time] },
    relevant_times=fn() { [] },
    reset=fn() {  },
    exercise=fn(_state) { false },
    next_step=fn(_state) {  },
    clone=fn() { callspecified_test_strategy(exercise_time) },
  )
}

///|
test "call-specified pathwise product allows implicit rebate for deflated underlying" {
  let underlying : DeflatedPathwiseProductFixture = {
    cash_flow_times: [1.0, 1.5],
  }
  let product = CallSpecifiedPathwiseMultiProduct::new(
    underlying as &@marketmodels.MarketModelPathwiseMultiProduct,
    callspecified_test_strategy(1.0),
  )
  assert_true(product.already_deflated())
}

///|
test "call-specified pathwise product appends rebate dates to an independent copy" {
  let underlying : DeflatedPathwiseProductFixture = {
    cash_flow_times: [1.0, 1.5],
  }
  let product = CallSpecifiedPathwiseMultiProduct::new(
    underlying as &@marketmodels.MarketModelPathwiseMultiProduct,
    callspecified_test_strategy(0.75),
  )
  assert_eq(product.possible_cash_flow_times(), [1.0, 1.5, 0.75])
  assert_eq(product.underlying().possible_cash_flow_times(), [1.0, 1.5])
}
