// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/vegabumpcluster.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
priv struct BumpTestModel {
  evolution : @marketmodels.EvolutionDescription
  base : @marketmodels.MarketModelBase
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn base(self) {
  self.base
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn initial_rates(_) {
  [0.02, 0.03]
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn displacements(_) {
  [0.0, 0.0]
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn evolution(self) {
  self.evolution
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn number_of_rates(_) {
  2
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn number_of_steps(_) {
  2
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn number_of_factors(_) {
  2
}

///|
impl @marketmodels.MarketModel for BumpTestModel with fn pseudo_root(_, _) {
  @linear_algebra.Matrix::new(2, 2)
}

///|
test "vega bump coverage follows QuantLib v1.44 for explicit clusters" {
  let model = BumpTestModel::{
    evolution: @marketmodels.EvolutionDescription::new([0.5, 1.0, 1.5]),
    base: @marketmodels.MarketModelBase::new(),
  }
  let factorwise = VegaBumpCollection::new(model)
  assert_eq(factorwise.number_bumps(), 6)
  let generated = VegaBumpCollection::new(model, factorwise_bumping=false)
  assert_true(generated.is_full())
  assert_true(generated.is_non_overlapping())
  assert_true(generated.is_sensible())
  assert_eq(generated.number_bumps(), 3)

  let supplied = VegaBumpCollection::with_bumps(generated.all_bumps(), model)
  assert_false(supplied.is_full())
  assert_false(supplied.is_non_overlapping())
  assert_false(supplied.is_sensible())

  let first = generated.all_bumps()[0]
  let second = generated.all_bumps()[1]
  assert_false(first.does_intersect(second))
  assert_true(first.does_intersect(first))
  let expired = VegaBumpCluster::new(0, 2, 0, 1, 0, 2)
  assert_false(expired.is_compatible(model))
  let incomplete = VegaBumpCollection::with_bumps([first], model)
  assert_true(incomplete.is_full())
  assert_false(incomplete.is_non_overlapping())
  assert_false(incomplete.is_sensible())
  let overlapping = VegaBumpCollection::with_bumps([first, first], model)
  assert_true(overlapping.is_full())
  assert_true(overlapping.is_non_overlapping())
  assert_true(overlapping.is_sensible())
}
