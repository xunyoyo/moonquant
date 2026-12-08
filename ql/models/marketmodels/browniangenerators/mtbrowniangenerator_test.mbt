// Ported from QuantLib v1.44 ql/models/marketmodels/browniangenerators/mtbrowniangenerator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 StatPro Italia srl

///|
test "MT factory preserves seed, factor order, and whole-path advancement" {
  let factory = @browniangenerators.MTBrownianGeneratorFactory::new(seed=5489)
  let generator = factory.create(2, 2)
  assert_eq(@marketmodels.BrownianGenerator::number_of_factors(generator), 2)
  assert_eq(@marketmodels.BrownianGenerator::number_of_steps(generator), 2)
  let output = [0.0, 0.0, 23.0]
  // Standard MT19937 outputs for seed 5489, including the unread second step.
  for pair in [(3499211612U, 581869302U), (545404204U, 4161255391U)] {
    let (first, second) = pair
    assert_eq(@marketmodels.BrownianGenerator::next_path(generator), 1.0)
    assert_eq(
      @marketmodels.BrownianGenerator::next_step(generator, output),
      1.0,
    )
    for i, integer in [first, second] {
      let uniform = (integer.to_double() + 0.5) / 4294967296.0
      assert_eq(
        output[i],
        @distributions.InverseCumulativeNormal::standard_value(uniform),
      )
    }
    assert_eq(output[2], 23.0)
  }
}
