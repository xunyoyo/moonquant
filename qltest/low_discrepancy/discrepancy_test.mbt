// Ported from QuantLib v1.44 test-suite/lowdiscrepancysequences.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
test "lowdiscrepancysequences.cpp::testSeedGenerator" {
  let _seed = @randomnumbers.SeedGenerator::instance().get()
}

///|
test "lowdiscrepancysequences.cpp::testPolynomialsModuloTwo" {
  let expected_counts = [
    1, 1, 2, 2, 6, 6, 18, 16, 48, 60, 176, 144, 630, 756, 1800, 2048, 7710, 7776,
  ]
  let polynomials = @randomnumbers.primitive_polynomials()
  for degree_index in 0..<expected_counts.length() {
    assert_eq(
      polynomials[degree_index].length(),
      expected_counts[degree_index] + 1,
    )
  }
}

///|
test "lowdiscrepancysequences.cpp::testRandomizedLowDiscrepancySequence" {
  let randomized = @randomnumbers.RandomizedLDS::from_dimension(
    21200,
    lds_seed=0UL,
    prs_seed=43UL,
  )
  let first = randomized.nextSequence()
  assert_eq(first.value.length(), 21200)
  assert_eq(randomized.lastSequence().value, first.value)
  randomized.nextRandomizer()
  assert_eq(randomized.nextSequence().value.length(), 21200)

  let sobol = @randomnumbers.SobolRsg::new(21200)
  let random = @randomnumbers.RandomSequenceGenerator::from_seed(21200)
  let combined = @randomnumbers.RandomizedLDS::new(sobol, random, copy_lds=fn(
    rsg,
  ) {
    rsg.copy()
  })
  assert_eq(combined.nextSequence().value.length(), 21200)
  assert_eq(combined.lastSequence().value.length(), 21200)
  combined.nextRandomizer()
  assert_eq(combined.nextSequence().value.length(), 21200)
}

///|
test "lowdiscrepancysequences.cpp::testRandomizedLattices" {
  let max_dimension = 30
  let point_count = 1024
  let batch_count = 32
  for
    rule in [
      @randomnumbers.LatticeRuleType::A,
      @randomnumbers.LatticeRuleType::B,
      @randomnumbers.LatticeRuleType::C,
      @randomnumbers.LatticeRuleType::D,
    ] {
    let z = @randomnumbers.LatticeRule::get_rule(rule, point_count)
    let lattice = @randomnumbers.LatticeRsg::new(max_dimension, z, point_count)
    let random = @randomnumbers.RandomSequenceGenerator::from_seed(
      max_dimension,
      seed=12345678UL,
    )
    let randomized = @randomnumbers.RandomizedLDS::new(lattice, random, copy_lds=fn(
      rsg,
    ) {
      @randomnumbers.LatticeRsg::new(rsg.dimension(), rsg.z, rsg.modulus)
    })
    let outer : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
      dimension=max_dimension,
    )
    for _ in 0..<batch_count {
      let inner : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
        dimension=max_dimension,
      )
      for _ in 0..<point_count {
        inner.add(randomized.nextSequence().value)
      }
      outer.add(inner.mean())
      randomized.nextRandomizer()
    }
    let means = outer.mean()
    let errors = outer.errorEstimate()
    for index in 0..<max_dimension {
      assert_true(((means[index] - 0.5) / errors[index]).abs() <= 4.0)
    }
  }
}

///|
test "lowdiscrepancysequences.cpp::testSobol" {
  let tolerance = 1.0e-15
  let high_dimension = @randomnumbers.SobolRsg::new(21200, seed=123456UL)
  for _ in 0..<100 {
    assert_eq(high_dimension.nextSequence().value.length(), 21200)
  }

  let dimension = 33
  let sobol = @randomnumbers.SobolRsg::new(dimension, seed=123456UL)
  let stats : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
    dimension~,
  )
  let mut completed = 0
  for cycle in 1..<5 {
    let mut points = 1
    for _ in 0..<cycle {
      points *= 2
    }
    points -= 1
    while completed < points {
      stats.add(sobol.nextSequence().value)
      completed += 1
    }
    for mean in stats.mean() {
      assert_true((mean - 0.5).abs() <= tolerance)
    }
  }

  let van_der_corput = [
    0.5, 0.75, 0.25, 0.375, 0.875, 0.625, 0.125, 0.1875, 0.6875, 0.9375, 0.4375,
    0.3125, 0.8125, 0.5625, 0.0625, 0.09375, 0.59375, 0.84375, 0.34375, 0.46875,
    0.96875, 0.71875, 0.21875, 0.15625, 0.65625, 0.90625, 0.40625, 0.28125, 0.78125,
    0.53125, 0.03125,
  ]
  let one_dimensional = @randomnumbers.SobolRsg::new(1)
  for expected in van_der_corput {
    assert_true(
      (one_dimensional.nextSequence().value[0] - expected).abs() <= tolerance,
    )
  }
}

///|
test "lowdiscrepancysequences.cpp::testFaure" {
  let tolerance = 1.0e-15
  let high_dimension = @randomnumbers.FaureRsg::new(21200)
  for _ in 0..<100 {
    assert_eq(high_dimension.nextSequence().value.length(), 21200)
  }
  let van_der_corput = [
    0.5, 0.75, 0.25, 0.375, 0.875, 0.625, 0.125, 0.1875, 0.6875, 0.9375, 0.4375,
    0.3125, 0.8125, 0.5625, 0.0625, 0.09375, 0.59375, 0.84375, 0.34375, 0.46875,
    0.96875, 0.71875, 0.21875, 0.15625, 0.65625, 0.90625, 0.40625, 0.28125, 0.78125,
    0.53125, 0.03125,
  ]
  let one_dimensional = @randomnumbers.FaureRsg::new(1)
  for expected in van_der_corput {
    assert_true(
      (one_dimensional.nextSequence().value[0] - expected).abs() <= tolerance,
    )
  }
  let second_dimension = [
    0.5, 0.25, 0.75, 0.375, 0.875, 0.125, 0.625, 0.3125, 0.8125, 0.0625, 0.5625,
    0.1875, 0.6875, 0.4375, 0.9375, 0.46875, 0.96875, 0.21875, 0.71875, 0.09375,
    0.59375, 0.34375, 0.84375, 0.15625, 0.65625, 0.40625, 0.90625, 0.28125, 0.78125,
    0.03125, 0.53125,
  ]
  let two_dimensional = @randomnumbers.FaureRsg::new(2)
  for index, expected in second_dimension {
    let point = two_dimensional.nextSequence().value
    assert_true((point[0] - van_der_corput[index]).abs() <= tolerance)
    assert_true((point[1] - expected).abs() <= tolerance)
  }

  let base_three_first = [
    1.0 / 3.0,
    2.0 / 3.0,
    7.0 / 9.0,
    1.0 / 9.0,
    4.0 / 9.0,
    5.0 / 9.0,
    8.0 / 9.0,
    2.0 / 9.0,
  ]
  let base_three_second = [
    1.0 / 3.0,
    2.0 / 3.0,
    1.0 / 9.0,
    4.0 / 9.0,
    7.0 / 9.0,
    2.0 / 9.0,
    5.0 / 9.0,
    8.0 / 9.0,
  ]
  let base_three_third = [
    1.0 / 3.0,
    2.0 / 3.0,
    4.0 / 9.0,
    7.0 / 9.0,
    1.0 / 9.0,
    8.0 / 9.0,
    2.0 / 9.0,
    5.0 / 9.0,
  ]
  let three_dimensional = @randomnumbers.FaureRsg::new(3)
  for index in 0..<base_three_first.length() {
    let point = three_dimensional.nextSequence().value
    assert_true((point[0] - base_three_first[index]).abs() <= tolerance)
    assert_true((point[1] - base_three_second[index]).abs() <= tolerance)
    assert_true((point[2] - base_three_third[index]).abs() <= tolerance)
  }
}

///|
test "lowdiscrepancysequences.cpp::testHalton" {
  let tolerance = 1.0e-15
  let high_dimension = @randomnumbers.HaltonRsg::new(
    21200,
    seed=0UL,
    random_start=false,
    random_shift=false,
  )
  for _ in 0..<100 {
    assert_eq(high_dimension.nextSequence().value.length(), 21200)
  }
  let base_two = [
    0.5, 0.25, 0.75, 0.125, 0.625, 0.375, 0.875, 0.0625, 0.5625, 0.3125, 0.8125,
    0.1875, 0.6875, 0.4375, 0.9375, 0.03125, 0.53125, 0.28125, 0.78125, 0.15625,
    0.65625, 0.40625, 0.90625, 0.09375, 0.59375, 0.34375, 0.84375, 0.21875, 0.71875,
    0.46875, 0.96875,
  ]
  let one_dimensional = @randomnumbers.HaltonRsg::new(
    1,
    seed=0UL,
    random_start=false,
    random_shift=false,
  )
  for expected in base_two {
    assert_true(
      (one_dimensional.nextSequence().value[0] - expected).abs() <= tolerance,
    )
  }
  let base_three = [
    1.0 / 3.0,
    2.0 / 3.0,
    1.0 / 9.0,
    4.0 / 9.0,
    7.0 / 9.0,
    2.0 / 9.0,
    5.0 / 9.0,
    8.0 / 9.0,
    1.0 / 27.0,
    10.0 / 27.0,
    19.0 / 27.0,
    4.0 / 27.0,
    13.0 / 27.0,
    22.0 / 27.0,
    7.0 / 27.0,
    16.0 / 27.0,
    25.0 / 27.0,
    2.0 / 27.0,
    11.0 / 27.0,
    20.0 / 27.0,
    5.0 / 27.0,
    14.0 / 27.0,
    23.0 / 27.0,
    8.0 / 27.0,
    17.0 / 27.0,
    26.0 / 27.0,
  ]
  let two_dimensional = @randomnumbers.HaltonRsg::new(
    2,
    seed=0UL,
    random_start=false,
    random_shift=false,
  )
  for index, expected in base_three {
    let point = two_dimensional.nextSequence().value
    assert_true((point[0] - base_two[index]).abs() <= tolerance)
    assert_true((point[1] - expected).abs() <= tolerance)
  }
  let stats : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
    dimension=33,
  )
  let halton = @randomnumbers.HaltonRsg::new(
    33,
    seed=0UL,
    random_start=false,
    random_shift=false,
  )
  for _ in 0..<15 {
    stats.add(halton.nextSequence().value)
  }
  assert_true((stats.mean()[0] - 0.5).abs() <= tolerance)
  let base_three_stats : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new(
    dimension=33,
  )
  let halton_three = @randomnumbers.HaltonRsg::new(
    33,
    seed=0UL,
    random_start=false,
    random_shift=false,
  )
  for _ in 0..<8 {
    base_three_stats.add(halton_three.nextSequence().value)
  }
  assert_true((base_three_stats.mean()[1] - 0.5).abs() <= tolerance)
}

///|
fn check_discrepancy_point(
  generator : &@randomnumbers.UniformRsg,
  dimension : Int32,
  expected : Double,
) -> Unit raise {
  let stats = @statistics.DiscrepancyStatistics::new(dimension)
  for _ in 0..<1023 {
    stats.add(@randomnumbers.UniformRsg::next_sequence(generator).value)
  }
  let discrepancy = stats.discrepancy()
  assert_true((discrepancy - expected).abs() <= 1.0e-2 * discrepancy)
}

///|
fn check_discrepancy_table(
  expected : Array[Double],
  make_generator : (Int32) -> &@randomnumbers.UniformRsg raise,
) -> Unit raise {
  let dimensions = [2, 3, 5, 10, 15, 30, 50, 100]
  for index, dimension in dimensions {
    check_discrepancy_point(
      make_generator(dimension),
      dimension,
      expected[index],
    )
  }
}

///|
test "lowdiscrepancysequences.cpp::testMersenneTwisterDiscrepancy" {
  check_discrepancy_table(
    [8.84e-3, 7.02e-3, 4.28e-3, 8.83e-4, 1.63e-4, 4.38e-7, 3.27e-10, 5.30e-19],
    fn(dimension) {
      @randomnumbers.RandomSequenceGenerator::from_seed(
        dimension,
        seed=123456UL,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testPlainHaltonDiscrepancy" {
  check_discrepancy_table(
    [1.26e-3, 1.63e-3, 1.93e-3, 1.23e-3, 5.75e-4, 4.45e-4, 4.04e-4, 3.63e-4],
    fn(dimension) raise {
      @randomnumbers.HaltonRsg::new(
        dimension,
        seed=123456UL,
        random_start=false,
        random_shift=false,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testRandomStartHaltonDiscrepancy" {
  check_discrepancy_table(
    [1.08e-3, 1.48e-3, 1.74e-3, 7.89e-4, 2.09e-4, 4.42e-7, 1.93e-10, 9.85e-20],
    fn(dimension) raise {
      @randomnumbers.HaltonRsg::new(
        dimension,
        seed=123456UL,
        random_start=true,
        random_shift=false,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testRandomShiftHaltonDiscrepancy" {
  check_discrepancy_table(
    [1.32e-3, 1.96e-3, 2.02e-3, 9.25e-4, 1.75e-4, 8.11e-7, 1.14e-10, 3.36e-19],
    fn(dimension) raise {
      @randomnumbers.HaltonRsg::new(
        dimension,
        seed=123456UL,
        random_start=false,
        random_shift=true,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testRandomStartRandomShiftHaltonDiscrepancy" {
  check_discrepancy_table(
    [1.35e-3, 2.17e-3, 2.11e-3, 8.41e-4, 1.66e-4, 1.85e-6, 2.92e-10, 4.44e-19],
    fn(dimension) raise {
      @randomnumbers.HaltonRsg::new(
        dimension,
        seed=123456UL,
        random_start=true,
        random_shift=true,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testJackelSobolDiscrepancy" {
  check_discrepancy_table(
    [8.33e-4, 1.21e-3, 1.59e-3, 7.08e-4, 1.59e-4, 6.43e-7, 2.98e-10, 1.26e-18],
    fn(dimension) raise {
      @randomnumbers.SobolRsg::new(
        dimension,
        seed=123456UL,
        direction_integers=@randomnumbers.DirectionIntegers::Jaeckel,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testSobolLevitanSobolDiscrepancy" {
  check_discrepancy_table(
    [8.33e-4, 1.21e-3, 1.59e-3, 7.01e-4, 1.48e-4, 1.03e-6, 3.11e-10, 1.17e-18],
    fn(dimension) raise {
      @randomnumbers.SobolRsg::new(
        dimension,
        seed=123456UL,
        direction_integers=@randomnumbers.DirectionIntegers::SobolLevitan,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testSobolLevitanLemieuxSobolDiscrepancy" {
  check_discrepancy_table(
    [8.33e-4, 1.21e-3, 1.59e-3, 7.01e-4, 1.48e-4, 1.03e-6, 4.57e-10, 8.79e-19],
    fn(dimension) raise {
      @randomnumbers.SobolRsg::new(
        dimension,
        seed=123456UL,
        direction_integers=@randomnumbers.DirectionIntegers::SobolLevitanLemieux,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testUnitSobolDiscrepancy" {
  check_discrepancy_table(
    [8.33e-4, 1.21e-3, 1.85e-3, 7.67e-4, 2.24e-4, 4.35e-5, 1.63e-5, 4.97e-6],
    fn(dimension) raise {
      @randomnumbers.SobolRsg::new(
        dimension,
        seed=123456UL,
        direction_integers=@randomnumbers.DirectionIntegers::Unit,
      )
      as &@randomnumbers.UniformRsg
    },
  )
}

///|
test "lowdiscrepancysequences.cpp::testSobolSkipping" {
  let dimensions = [1, 10, 100, 1000]
  let skips = [0U, 1U, 42U, 512U, 100000U]
  let schemes = [
    @randomnumbers.DirectionIntegers::Unit,
    @randomnumbers.DirectionIntegers::Jaeckel,
    @randomnumbers.DirectionIntegers::SobolLevitan,
    @randomnumbers.DirectionIntegers::SobolLevitanLemieux,
  ]
  for scheme in schemes {
    for dimension in dimensions {
      for skip in skips {
        let sequential = @randomnumbers.SobolRsg::new(
          dimension,
          seed=42UL,
          direction_integers=scheme,
        )
        for _ in 0..<skip.reinterpret_as_int() {
          let _ = sequential.nextInt32Sequence()
        }
        let jumped = @randomnumbers.SobolRsg::new(
          dimension,
          seed=42UL,
          direction_integers=scheme,
        )
        let _ = jumped.skipTo(skip)
        for _ in 0..<100 {
          assert_eq(sequential.nextInt32Sequence(), jumped.nextInt32Sequence())
        }
      }
    }
  }
}

///|
test "lowdiscrepancysequences.cpp::testSobolBurleySkipping" {
  let dimensions = [1, 10, 100, 1000]
  let skips = [0U, 1U, 42U, 512U, 10000U]
  let schemes = [
    @randomnumbers.DirectionIntegers::Jaeckel,
    @randomnumbers.DirectionIntegers::SobolLevitan,
    @randomnumbers.DirectionIntegers::SobolLevitanLemieux,
  ]
  for scheme in schemes {
    for dimension in dimensions {
      for skip in skips {
        let sequential = @randomnumbers.Burley2020SobolRsg::new(
          dimension,
          seed=42UL,
          direction_integers=scheme,
          scramble_seed=43UL,
        )
        for _ in 0..<skip.reinterpret_as_int() {
          let _ = sequential.nextInt32Sequence()
        }
        let jumped = @randomnumbers.Burley2020SobolRsg::new(
          dimension,
          seed=42UL,
          direction_integers=scheme,
          scramble_seed=43UL,
        )
        let _ = jumped.skipTo(skip)
        for _ in 0..<100 {
          assert_eq(sequential.nextInt32Sequence(), jumped.nextInt32Sequence())
        }
      }
    }
  }
}

///|
test "lowdiscrepancysequences.cpp::testHighDimensionalIntegrals" {
  let samples = 30031
  let dimensions = [1000, 2000, 5000]
  let expected = [(-3.0, -3.0, -4.5), (-2.5, -2.5, -4.0), (-2.0, -2.0, -4.0)]
  for index, dimension in dimensions {
    let gray = @randomnumbers.SobolRsg::new(
      dimension,
      seed=42UL,
      direction_integers=@randomnumbers.DirectionIntegers::Kuo,
      use_gray_code=true,
    )
    let binary = @randomnumbers.SobolRsg::new(
      dimension,
      seed=42UL,
      direction_integers=@randomnumbers.DirectionIntegers::Kuo,
      use_gray_code=false,
    )
    let scrambled = @randomnumbers.Burley2020SobolRsg::new(
      dimension,
      seed=42UL,
      direction_integers=@randomnumbers.DirectionIntegers::Kuo,
      scramble_seed=43UL,
    )
    let integrals = [0.0, 0.0, 0.0]
    for _ in 0..<samples {
      let products = [1.0, 1.0, 1.0]
      let x1 = gray.nextSequence().value
      let x2 = binary.nextSequence().value
      let x3 = scrambled.nextSequence().value
      for coordinate in 0..<dimension {
        products[0] *= 1.0 + 0.01 * (x1[coordinate] - 0.5)
        products[1] *= 1.0 + 0.01 * (x2[coordinate] - 0.5)
        products[2] *= 1.0 + 0.01 * (x3[coordinate] - 0.5)
      }
      integrals[0] += products[0] / samples.to_double()
      integrals[1] += products[1] / samples.to_double()
      integrals[2] += products[2] / samples.to_double()
    }
    let orders = (
      @core_math.log10((integrals[0] - 1.0).abs()),
      @core_math.log10((integrals[1] - 1.0).abs()),
      @core_math.log10((integrals[2] - 1.0).abs()),
    )
    assert_true(orders.0 < expected[index].0)
    assert_true(orders.1 < expected[index].1)
    assert_true(orders.2 < expected[index].2)
  }
}

///|
test "lowdiscrepancysequences.cpp::testBurley2020SobolRsgOutputBounds" {
  let generator = @randomnumbers.Burley2020SobolRsg::new(
    1551,
    seed=42UL,
    direction_integers=@randomnumbers.DirectionIntegers::JoeKuoD7,
    scramble_seed=43UL,
  )
  for _ in 0..<100000 {
    let sequence = generator.nextSequence().value
    for value in sequence {
      assert_true(value > 0.0 && value < 1.0)
    }
  }
}
