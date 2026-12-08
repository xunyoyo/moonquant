// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerators/sobolbrowniangenerator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
test "Sobol dimension orderings and independent index snapshots" {
  for
    entry in [
      (@browniangenerators.Ordering::Factors, [[0, 1], [2, 3], [4, 5]]),
      (@browniangenerators.Ordering::Steps, [[0, 3], [1, 4], [2, 5]]),
      (@browniangenerators.Ordering::Diagonal, [[0, 2], [1, 4], [3, 5]]),
    ] {
    let (ordering, expected) = entry
    let generator = @browniangenerators.SobolBrownianGenerator::new(
      3, 2, ordering,
    )
    let indices = generator.ordered_indices()
    assert_eq(indices, expected)
    indices[0][0] = 99
    assert_eq(generator.ordered_indices(), expected)
  }
}

///|
test "Sobol batch layout and stepped path sequence" {
  let generator = @browniangenerators.SobolBrownianGenerator::new(2, 2, Steps)
  let q = @distributions.InverseCumulativeNormal::standard_value(0.75)
  let batch = generator.transform([[0.0, q], [0.0, -q], [0.0, q], [0.0, -q]])
  let midpoint = 0.5 * (2.0.sqrt() * q) + 0.5.sqrt() * q
  let negative_midpoint = 0.5 * (2.0.sqrt() * -q) - 0.5.sqrt() * q
  assert_eq(batch, [
    [0.0, 0.0, midpoint, 2.0.sqrt() * q - midpoint],
    [0.0, 0.0, negative_midpoint, 2.0.sqrt() * -q - negative_midpoint],
  ])
  let factory = @browniangenerators.SobolBrownianGeneratorFactory::new(Steps)
  let stepped = factory.create(2, 2)
  let output = Array::make(2, 0.0)
  for path in 0..<2 {
    assert_eq(@marketmodels.BrownianGenerator::next_path(stepped), 1.0)
    for step in 0..<2 {
      assert_eq(
        @marketmodels.BrownianGenerator::next_step(stepped, output),
        1.0,
      )
      for factor in 0..<2 {
        assert_eq(output[factor], batch[factor][path * 2 + step])
      }
    }
  }
}

///|
test "Burley factory uses the default seed and scramble seed" {
  let factory = @browniangenerators.Burley2020SobolBrownianGeneratorFactory::new(
    Factors,
  )
  let generator = factory.create(2, 1)
  let reference = @randomnumbers.Burley2020SobolRsg::new(
    2,
    seed=42,
    scramble_seed=43,
  )
  let output = Array::make(2, 0.0)
  for _ in 0..<2 {
    let sample = reference.nextSequence()
    assert_eq(
      @marketmodels.BrownianGenerator::next_path(generator),
      sample.weight,
    )
    assert_eq(
      @marketmodels.BrownianGenerator::next_step(generator, output),
      1.0,
    )
    for i, value in sample.value {
      assert_eq(
        output[i],
        @distributions.InverseCumulativeNormal::standard_value(value),
      )
    }
  }
}

///|
struct WeightedSobolSource {
  state : @browniangenerators.SobolBrownianGeneratorBase
  mut fail_next : Bool
}

///|
impl @browniangenerators.SobolBrownianSequence for WeightedSobolSource with fn base(
  self,
) {
  self.state
}

///|
impl @browniangenerators.SobolBrownianSequence for WeightedSobolSource with fn next_sequence(
  self,
) {
  @base.ql_require(!self.fail_next, "sequence unavailable")
  @randomnumbers.Sample::new([2.0], 0.25)
}

///|
impl @marketmodels.BrownianGenerator for WeightedSobolSource with fn next_path(
  self,
) {
  @browniangenerators.SobolBrownianSequence::next_bridged_path(self)
}

///|
impl @marketmodels.BrownianGenerator for WeightedSobolSource with fn next_step(
  self,
  output,
) {
  self.state.next_step(output)
}

///|
impl @marketmodels.BrownianGenerator for WeightedSobolSource with fn number_of_factors(
  self,
) {
  self.state.number_of_factors()
}

///|
impl @marketmodels.BrownianGenerator for WeightedSobolSource with fn number_of_steps(
  self,
) {
  self.state.number_of_steps()
}

///|
test "external Sobol source propagates weight and sequence errors" {
  let source = {
    state: @browniangenerators.SobolBrownianGeneratorBase::new(1, 1, Diagonal),
    fail_next: false,
  }
  let generator : &@browniangenerators.SobolBrownianSequence = source
  assert_eq(@marketmodels.BrownianGenerator::next_path(generator), 0.25)
  source.fail_next = true
  let failed = Ok(@marketmodels.BrownianGenerator::next_path(generator)) catch {
    error => Err(error)
  }
  assert_true(failed is Err(_))
  let output = [0.0]
  assert_eq(@marketmodels.BrownianGenerator::next_step(generator, output), 1.0)
  assert_eq(output[0], 2.0)
}
