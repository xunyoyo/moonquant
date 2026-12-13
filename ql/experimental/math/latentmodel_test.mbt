// Copyright (C) 2026 moonquant contributors

///|
test "latent model refreshes quote backed state on first read" {
  let quote = @quotes.SimpleQuote::new(Some(0.25))
  let quote_ref : &@quotes.Quote = quote
  let handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(value => {
    @observe.Observable::node(value)
  })
  handle.link_to(Some(quote_ref))
  let copula = GaussianCopulaPolicy::new(factor_weights=[[0.5]])
  let model = LatentModel::from_market_factor(handle, 2, copula)

  quote.set_value(0.64)

  @testkit.assert_close_fraction(
    model.latent_variable_correl(0, 1),
    0.64,
    1.0e-14,
  )
  @testkit.assert_close_fraction(model.factor_weights()[0][0], 0.8, 1.0e-14)
  @testkit.assert_close_fraction(model.idiosync_fctrs()[0], 0.6, 1.0e-14)

  let replacement = @quotes.SimpleQuote::new(Some(0.49))
  let replacement_ref : &@quotes.Quote = replacement
  handle.link_to(Some(replacement_ref))
  @testkit.assert_close_fraction(
    model.latent_variable_correl(0, 1),
    0.49,
    1.0e-14,
  )
}

///|
test "latent model copies weight rows and builds its copula from those weights" {
  let first_row = [0.5]
  let weights = [first_row, [0.5]]
  let gaussian = GaussianCopulaPolicy::new(factor_weights=weights)
  let model = LatentModel::new(weights, gaussian)

  first_row[0] = 0.9
  let returned = model.factor_weights()
  returned[0][0] = 0.8

  @testkit.assert_close_fraction(
    model.latent_variable_correl(0, 1),
    0.25,
    1.0e-14,
  )

  let traits : TCopulaInitTraits = { t_orders: [5, 9], }
  let old_policy = TCopulaPolicy::new(
    factor_weights=[[0.2]],
    init_traits=traits,
  )
  let t_model = LatentModel::new([[0.8]], old_policy)
  let expected_policy = TCopulaPolicy::new(
    factor_weights=[[0.8]],
    init_traits=traits,
  )
  @testkit.assert_close_fraction(
    t_model.cumulative_y(0.4, 0),
    expected_policy.cumulative_y(0.4, 0),
    1.0e-14,
  )
  @testkit.assert_close_fraction(
    t_model.inverse_cumulative_y(0.7, 0),
    expected_policy.inverse_cumulative_y(0.7, 0),
    1.0e-14,
  )
}

///|
test "multiply_v and vector expected values preserve callback arrays" {
  let input = [1.0, 2.0]
  let scaled = multiply_v(2.0, input)
  assert_eq(input, [1.0, 2.0])
  assert_eq(scaled, [2.0, 4.0])

  let reusable = [1.0]
  let integration = IntegrationBase::new(_f => 1.0, vector_integral=f => {
    let first = f([0.0])
    let second = f([0.0])
    assert_eq(reusable, [1.0])
    [first[0] + second[0]]
  })
  let model = LatentModel::new(
    [[0.0]],
    GaussianCopulaPolicy::new(factor_weights=[[0.0]]),
  )
  model.set_integration(integration)
  let result = model.integrated_expected_value_v(_x => reusable)
  assert_eq(result, [
    2.0 * GaussianCopulaPolicy::new(factor_weights=[[0.0]]).density([0.0]),
  ])
}

///|
test "Gaussian factor sampler uses direct seeded normal samples" {
  let copula = GaussianCopulaPolicy::new(factor_weights=[[0.0]])
  let sampler = FactorSampler::gaussian_from_seed(
    copula,
    seed => @randomnumbers.MersenneTwisterUniformRng::new(seed~),
    seed=123UL,
  )
  let actual = sampler.next_sequence().value
  let expected_rng = @distribution_generators.BoxMullerGaussianRng::new(
    @randomnumbers.MersenneTwisterUniformRng::new(seed=123UL),
  )
  let expected = [
    @distribution_generators.BoxMullerGaussianRng::next(expected_rng).value,
    @distribution_generators.BoxMullerGaussianRng::next(expected_rng).value,
  ]
  assert_eq(actual, expected)
}

///|
test "Student factor sampler emits systemic and idiosyncratic factors" {
  let copula = TCopulaPolicy::new(factor_weights=[[0.2]], init_traits={
    t_orders: [5, 9],
  })
  let sampler = StudentFactorSampler::new(
    copula,
    seed => @randomnumbers.MersenneTwisterUniformRng::new(seed~),
    rng => rng.copy(),
    seed=321UL,
  )
  let sample = sampler.next_sequence()
  assert_eq(sample.value.length(), 2)
  assert_eq(sample.weight, 1.0)
  assert_true(sample.value[0].is_finite())
  assert_true(sample.value[1].is_finite())

  let shared_rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=321UL)
  let first_generator = PolarStudentTRng::new(5.0, shared_rng.copy())
  let second_generator = PolarStudentTRng::new(9.0, shared_rng.copy())
  let expected_first = first_generator.next().value
  let expected_second = second_generator.next().value
  @testkit.assert_close_fraction(sample.value[0], expected_first, 1.0e-15)
  @testkit.assert_close_fraction(sample.value[1], expected_second, 1.0e-15)
}

///|
test "Student factor sampler initializes one default seeded URNG" {
  let copula = TCopulaPolicy::new(factor_weights=[[0.2]], init_traits={
    t_orders: [5, 9],
  })
  let mut make_rng_calls = 0
  let sampler = StudentFactorSampler::new(
    copula,
    seed => {
      make_rng_calls += 1
      @randomnumbers.MersenneTwisterUniformRng::new(seed~)
    },
    rng => rng.copy(),
  )
  ignore(sampler.next_sequence())
  assert_eq(make_rng_calls, 1)
}

///|
test "FactorSampler constructs a seeded Sobol sequence at copula dimension" {
  let copula = GaussianCopulaPolicy::new(factor_weights=[[0.5]])
  let sampler = FactorSampler::new(
    copula,
    (dimension, seed) => @randomnumbers.SobolRsg::new(dimension, seed~),
    seed=123UL,
  )
  let actual = sampler.next_sequence().value
  let expected_sobol = @randomnumbers.SobolRsg::new(2, seed=123UL)
  let expected_sequence = @randomnumbers.UniformRsg::next_sequence(
      expected_sobol,
    ).value
  assert_eq(actual, copula.all_factor_cumul_inverter(expected_sequence))
}

///|
struct ScalarOnlyLatentIntegration(Unit)

///|
impl LMIntegration for ScalarOnlyLatentIntegration with fn integrate(_self, _f) {
  0.0
}

///|
test "LMIntegration keeps vector integration optional" {
  let scalar_integration = ScalarOnlyLatentIntegration(())
  let result = Ok(LMIntegration::integrate_v(scalar_integration, _x => [1.0])) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Failure("No vector integration provided")),
  )
}

///|
test "fixed weight latent models preserve update failure on empty market handle" {
  let model = LatentModel::new(
    [[0.5]],
    GaussianCopulaPolicy::new(factor_weights=[[0.5]]),
  )
  let result = Ok(model.update()) catch { error => Err(error) }
  assert_true(
    result is Err(@base.QlError::Failure("empty Handle cannot be dereferenced")),
  )
}
