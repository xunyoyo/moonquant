///|
test "Constant loss models expose their shared default and recovery operations" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let horizon = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let key = @credit.DefaultProbKey::empty()
    let pool = @credit.Pool::new()
    let curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
      today,
      Value(0.1),
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let handle = @observe.Handle::new(@observe.Observable::node)
    handle.link_to(Some(curve))
    pool.add(
      "A",
      @credit.Issuer::new(probabilities=[(key, handle)]),
      contract_trigger=key,
    )
    let basket = @credit.Basket::new(today, ["A"], [100.0], pool)
    let copula = @experimental_math.GaussianCopulaPolicy::new()
    let quote = @quotes.make_quote_handle(0.0)
    let model = @credit.ConstantLossLatentmodel::new(
      [[0.0]],
      [0.4],
      GaussianQuadrature,
      copula,
    )
    let model_from_quote = @credit.ConstantLossLatentmodel::from_market_factor(
      quote,
      [0.4],
      GaussianQuadrature,
      1,
      copula,
    )
    let loss_model = @credit.ConstantLossModel::new(
      [[0.0]],
      [0.4],
      GaussianQuadrature,
      copula,
    )
    let loss_model_from_quote = @credit.ConstantLossModel::from_market_factor(
      quote,
      [0.4],
      GaussianQuadrature,
      1,
      copula,
    )
    let probability = 1.0 - @core_math.exp(-0.1)
    for latent in [model, model_from_quote] {
      latent.resetBasket(basket)
      let defaults = latent.default_latent_model()
      assert_true(physical_equal(defaults.basket(), basket))
      assert_true(
        (latent.probOfDefault(0, horizon) - probability).abs() < 1.0e-8,
      )
      let inverse = defaults.inverse_cumulative_y(probability, 0)
      let conditional = latent.conditionalDefaultProbability(probability, 0, [
        0.0,
      ])
      assert_true((conditional - probability).abs() < 1.0e-8)
      assert_eq(
        latent.conditionalDefaultProbabilityInvP(inverse, 0, [0.0]),
        conditional,
      )
    }
    for loss in [loss_model, loss_model_from_quote] {
      basket.setLossModel(Some(loss))
      assert_eq(basket.recoveryRate(horizon, 0), 0.4)
      assert_true(physical_equal(loss.default_latent_model().basket(), basket))
      assert_true((loss.probOfDefault(0, horizon) - probability).abs() < 1.0e-8)
      let other = @credit.Basket::new(today, ["A"], [50.0], pool)
      loss.resetBasket(other)
      assert_true(
        physical_equal(
          loss.constant_loss_latent_model().default_latent_model().basket(),
          other,
        ),
      )
      let inverse = loss
        .default_latent_model()
        .inverse_cumulative_y(probability, 0)
      assert_eq(
        loss.conditionalDefaultProbability(probability, 0, [0.0]),
        loss.conditionalDefaultProbabilityInvP(inverse, 0, [0.0]),
      )
      assert_eq(loss.recoveries(), [0.4])
      assert_eq(loss.conditionalRecovery(horizon, 0, [0.0]), 0.4)
      assert_eq(
        loss.conditional_recovery_probability(probability, 0, [0.0]),
        0.4,
      )
      assert_eq(loss.conditionalRecoveryInvP(inverse, 0, [0.0]), 0.4)
      assert_eq(
        loss.conditional_recovery_at_latent_sample(0.2, 0, horizon),
        0.4,
      )
      assert_eq(loss.expectedRecovery(horizon, 0, key), 0.4)
    }
  })
}
