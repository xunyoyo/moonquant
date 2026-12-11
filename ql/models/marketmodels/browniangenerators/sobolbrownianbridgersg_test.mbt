// Ported from QuantLib v1.44 ql/math/randomnumbers/sobolbrownianbridgersg.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Klaus Spanderen

///|
fn assert_bridge_sequences(
  sequence : &@montecarlo.MonteCarloSequenceGenerator,
  generator : &@marketmodels.BrownianGenerator,
) -> Unit raise {
  let factors = @marketmodels.BrownianGenerator::number_of_factors(generator)
  let steps = @marketmodels.BrownianGenerator::number_of_steps(generator)
  let dimension = factors * steps
  assert_eq(
    @montecarlo.MonteCarloSequenceGenerator::dimension(sequence),
    dimension,
  )
  let initial = @montecarlo.MonteCarloSequenceGenerator::last_sequence(sequence)
  assert_eq(initial.value, Array::make(dimension, 0.0))
  assert_eq(initial.weight, 1.0)

  let output = Array::make(factors, 0.0)
  for _ in 0..<4 {
    let sample = @montecarlo.MonteCarloSequenceGenerator::next_sequence(
      sequence,
    )
    assert_eq(sample.weight, 1.0)
    assert_eq(sample.value.length(), dimension)
    ignore(@marketmodels.BrownianGenerator::next_path(generator))
    let expected = Array::new()
    for _ in 0..<steps {
      ignore(@marketmodels.BrownianGenerator::next_step(generator, output))
      for value in output {
        expected.push(value)
      }
    }
    assert_eq(sample.value, expected)

    let last = @montecarlo.MonteCarloSequenceGenerator::last_sequence(sequence)
    assert_eq(last.value, expected)
    assert_eq(last.weight, 1.0)
    sample.value[0] = 100.0
    sample.weight = 0.0
    last.value[0] = 200.0
    last.weight = 0.0
    let snapshot = @montecarlo.MonteCarloSequenceGenerator::last_sequence(
      sequence,
    )
    assert_eq(snapshot.value, expected)
    assert_eq(snapshot.weight, 1.0)
  }
  assert_eq(initial.value, Array::make(dimension, 0.0))
}

///|
test "Sobol bridge sequence defaults and step-major layout" {
  let sequence = @browniangenerators.SobolBrownianBridgeRsg::new(3, 2)
  let generator = @browniangenerators.SobolBrownianGenerator::new(
    3,
    2,
    Diagonal,
    seed=0,
    direction_integers=JoeKuoD7,
  )
  assert_bridge_sequences(sequence, generator)
}

///|
test "Burley Sobol bridge sequence defaults and step-major layout" {
  let sequence = @browniangenerators.Burley2020SobolBrownianBridgeRsg::new(3, 2)
  let generator = @browniangenerators.Burley2020SobolBrownianGenerator::new(
    3,
    2,
    Diagonal,
    seed=42,
    direction_integers=JoeKuoD7,
    scramble_seed=43,
  )
  assert_bridge_sequences(sequence, generator)
}

///|
test "Sobol bridge sequences honor explicit generator options" {
  let sobol = @browniangenerators.SobolBrownianBridgeRsg::new(
    2,
    3,
    ordering=Steps,
    seed=7,
    direction_integers=Unit,
  )
  let sobol_generator = @browniangenerators.SobolBrownianGenerator::new(
    2,
    3,
    Steps,
    seed=7,
    direction_integers=Unit,
  )
  assert_bridge_sequences(sobol, sobol_generator)
  let burley = @browniangenerators.Burley2020SobolBrownianBridgeRsg::new(
    2,
    3,
    ordering=Factors,
    seed=17,
    direction_integers=Jaeckel,
    scramble_seed=91,
  )
  let burley_generator = @browniangenerators.Burley2020SobolBrownianGenerator::new(
    2,
    3,
    Factors,
    seed=17,
    direction_integers=Jaeckel,
    scramble_seed=91,
  )
  assert_bridge_sequences(burley, burley_generator)
}
