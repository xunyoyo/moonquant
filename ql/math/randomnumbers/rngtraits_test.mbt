// Ported from QuantLib v1.44 test-suite/rngtraits.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004 StatPro Italia srl
// Copyright (C) 2004 Walter Penschke

///|
test "rngtraits.cpp::testGaussian" {
  let policy = @randomnumbers.pseudo_random()
  let rsg = policy.make_sequence_generator(100, seed=1234UL)
  let mut sum = 0.0
  for value in rsg.next_sequence().value {
    sum += value
  }
  @testkit.assert_golden(sum, 4.09916, atol=1.0e-5, rtol=0.0)
}

///|
test "rngtraits.cpp::testDefaultPoisson" {
  let policy = @randomnumbers.poisson_pseudo_random()
  policy.set_ic_instance(None)
  let rsg = policy.make_sequence_generator(100, seed=1234UL)
  let mut sum = 0.0
  for value in rsg.next_sequence().value {
    sum += value
  }
  assert_true(@math.close(sum, 108.0))
}

///|
test "rngtraits.cpp::testCustomPoisson" {
  let policy = @randomnumbers.poisson_pseudo_random()
  let inverse = @distributions.InverseCumulativePoisson::new(lambda=4.0)
  policy.set_ic_instance(Some(inverse))
  defer policy.set_ic_instance(None)
  let rsg = policy.make_sequence_generator(100, seed=1234UL)
  let mut sum = 0.0
  for value in rsg.next_sequence().value {
    sum += value
  }
  assert_true(@math.close(sum, 409.0))
}

///|
test "rngtraits.cpp::testRanLux" {
  let ranlux3 = @randomnumbers.ranlux3_uniform_rng(seed=2938723UL)
  let ranlux4 = @randomnumbers.ranlux4_uniform_rng(seed=4390109UL)
  let ranlux3_expected = [
    0.307448851544538826, 0.666313657894363587, 0.698528013702823358, 0.0217381272445322793,
    0.862964516238161394, 0.909193419106014034, 0.674484308686746914, 0.849607570377191479,
    0.054626078713596371, 0.416474163715683687,
  ]
  let ranlux4_expected = [
    0.222209169374078641, 0.420181950405986271, 0.0302156663005135329, 0.0836259809475237148,
    0.480549766594993599, 0.723472021829124401, 0.905819507194266293, 0.54072519936540786,
    0.445908421479817463, 0.651084788437518824,
  ]
  for _ in 0..<10010 {
    ignore(ranlux3.next())
    ignore(ranlux4.next())
  }
  for i in 0..<10 {
    assert_true(@math.close_enough(ranlux3.next().value, ranlux3_expected[i]))
    assert_true(@math.close_enough(ranlux4.next().value, ranlux4_expected[i]))
  }
}

///|
test "Ranlux3 and Ranlux4 policies defer their factories until sequence construction" {
  let standard = @distributions.InverseCumulativeNormal::new()
  let ranlux3_seeds : Array[UInt64] = []
  let ranlux4_seeds : Array[UInt64] = []
  let ranlux3 = @randomnumbers.GenericPseudoRandom::new(
    seed => {
      let stream = ranlux3_seeds.length().to_uint64()
      ranlux3_seeds.push(seed)
      @randomnumbers.ranlux3_uniform_rng(seed=seed + stream)
    },
    standard,
  )
  let ranlux4 = @randomnumbers.GenericPseudoRandom::new(
    seed => {
      let stream = ranlux4_seeds.length().to_uint64()
      ranlux4_seeds.push(seed)
      @randomnumbers.ranlux4_uniform_rng(seed=seed + stream)
    },
    standard,
  )
  assert_eq(ranlux3_seeds, [])
  assert_eq(ranlux4_seeds, [])
  let first3 = ranlux3.make_sequence_generator(1, seed=4390109UL)
  let first4 = ranlux4.make_sequence_generator(1, seed=4390109UL)
  assert_eq(ranlux3_seeds, [4390109UL])
  assert_eq(ranlux4_seeds, [4390109UL])
  let direct3 = @randomnumbers.ranlux3_uniform_rng(seed=4390109UL)
  let direct4 = @randomnumbers.ranlux4_uniform_rng(seed=4390109UL)
  assert_eq(first3.next_sequence().value, [
    standard.evaluate(direct3.next().value),
  ])
  assert_eq(first4.next_sequence().value, [
    standard.evaluate(direct4.next().value),
  ])
}

///|
test "Ranlux3 and Ranlux4 policies have independent inverse cumulative overrides" {
  let standard = @distributions.InverseCumulativeNormal::new()
  let shifted = @distributions.InverseCumulativeNormal::new(average=4.0)
  let ranlux3 = @randomnumbers.GenericPseudoRandom::new(
    seed => @randomnumbers.ranlux3_uniform_rng(seed~),
    standard,
  )
  let other_ranlux3 = @randomnumbers.GenericPseudoRandom::new(
    seed => @randomnumbers.ranlux3_uniform_rng(seed~),
    standard,
  )
  let ranlux4 = @randomnumbers.GenericPseudoRandom::new(
    seed => @randomnumbers.ranlux4_uniform_rng(seed~),
    standard,
  )
  ranlux3.set_ic_instance(Some(shifted))
  defer ranlux3.set_ic_instance(None)
  ranlux4.set_ic_instance(None)
  let first3 = other_ranlux3.make_sequence_generator(1, seed=4390109UL)
  let first4 = ranlux4.make_sequence_generator(1, seed=4390109UL)
  let direct3 = @randomnumbers.ranlux3_uniform_rng(seed=4390109UL)
  let direct4 = @randomnumbers.ranlux4_uniform_rng(seed=4390109UL)
  assert_eq(first3.next_sequence().value, [
    shifted.evaluate(direct3.next().value),
  ])
  assert_eq(first4.next_sequence().value, [
    standard.evaluate(direct4.next().value),
  ])
}

///|
test "Both policies pass zero when the seed is omitted" {
  let standard = @distributions.InverseCumulativeNormal::new()
  let pseudo_seeds : Array[UInt64] = []
  let low_seeds : Array[UInt64] = []
  let pseudo = @randomnumbers.GenericPseudoRandom::new(
    seed => {
      pseudo_seeds.push(seed)
      @randomnumbers.MersenneTwisterUniformRng::new(seed=42UL)
    },
    standard,
  )
  let low = @randomnumbers.GenericLowDiscrepancy::new(
    (dimension, seed) => {
      low_seeds.push(seed)
      @randomnumbers.SobolRsg::new(dimension, seed=42UL)
    },
    standard,
  )
  assert_true(pseudo.allows_error_estimate())
  assert_false(low.allows_error_estimate())
  let pseudo_rsg = pseudo.make_sequence_generator(0)
  assert_eq(pseudo_rsg.next_sequence().value, [])
  let low_rsg = low.make_sequence_generator(1)
  assert_eq(low_rsg.next_sequence().value, [0.0])
  assert_eq(pseudo_seeds, [0UL])
  assert_eq(low_seeds, [0UL])
}
