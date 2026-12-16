// Tests for the QuantLib v1.44 saddlepoint loss model.

///|
priv struct SaddlePointLossExtension {
  state : @credit.SaddlePointLossModelBase[
    @experimental_math.GaussianCopulaPolicy,
  ]
  fixed_percentile : Double?
  mut last_probability_query : Double?
}

///|
impl @observe.Observable for SaddlePointLossExtension with fn node(self) {
  self.state.default_loss_model_base().node()
}

///|
impl @credit.DefaultLossModel for SaddlePointLossExtension with fn default_loss_model_base(
  self,
) {
  self.state.default_loss_model_base()
}

///|
impl @credit.DefaultLossModel for SaddlePointLossExtension with fn reset_model(
  self,
) raise @base.QlError {
  self.state.reset_model()
}

///|
impl @credit.DefaultLossModel for SaddlePointLossExtension with fn probOverLoss(
  self,
  _date,
  loss_fraction,
) {
  self.last_probability_query = Some(loss_fraction)
  0.8 - 0.7 * loss_fraction
}

///|
impl @credit.DefaultLossModel for SaddlePointLossExtension with fn percentile(
  self,
  date,
  percentile,
) raise @base.QlError {
  match self.fixed_percentile {
    Some(value) => value
    None => self.state.as_model().percentileBase(self, date, percentile)
  }
}

///|
impl @credit.DefaultLossModel for SaddlePointLossExtension with fn expectedShortfall(
  self,
  date,
  percentile,
) raise @base.QlError {
  self.state.as_model().expectedShortfallBase(self, date, percentile)
}

///|
fn saddlepoint_extension(
  latent : @credit.GaussianConstantLossLM,
  fixed_percentile : Double?,
) -> SaddlePointLossExtension {
  {
    state: @credit.SaddlePointLossModelBase::new(latent),
    fixed_percentile,
    last_probability_query: None,
  }
}

///|
test "saddlepoint percentile uses the effective evaluation date before basket access" {
  @observe.with_saved_settings(() => {
    let inception = @time.Date::new(2026, 1, 1)
    let today = @time.Date::todays_date()
    let (basket, latent, _) = credit_loss_fixture(1, 0.1, 0, inception, today)
    @observe.Settings::reset_evaluation_date()

    let unbound = @credit.SaddlePointLossModel::new(latent)
    assert_eq(unbound.percentile(today, 0.5), 0.0)
    @observe.Settings::set(evaluation_date=Some(today))
    let explicitly_dated = @credit.SaddlePointLossModel::new(latent)
    assert_eq(explicitly_dated.percentile(today, 0.5), 0.0)

    let model = @credit.SaddlePointLossModel::new(latent)
    let erased : &@credit.DefaultLossModel = model
    basket.setLossModel(Some(erased))
    assert_eq(model.percentile(today, 1.0), 0.0)
    assert_eq(@credit.DefaultLossModel::percentile(erased, today, 1.0), 0.0)
    assert_eq(basket.percentile(today, 1.0), 0.0)

    let shortfall = model.expectedShortfall(today, 1.0)
    assert_true(shortfall.is_inf() && shortfall > 0.0)
    assert_true(basket.expectedShortfall(today, 1.0).is_inf())
  })
}

///|
test "saddlepoint empty remaining names raise a located error from root search" {
  @observe.with_saved_settings(() => {
    let inception = @time.Date::new(2026, 1, 1)
    let today = inception.add_days(2)
    let default_date = inception.add_days(1)
    let (basket, latent, _) = credit_loss_fixture(
      1, 0.1, 1, default_date, today,
    )
    let model = @credit.SaddlePointLossModel::new(latent)
    basket.setLossModel(Some(model))
    @observe.LazyObjectBehavior::calculate(basket)
    let result = Ok(model.probDensity(today.add_days(365), 0.01)) catch {
      error => Err(error)
    }
    guard result is Err(error) else {
      fail("Expected a QlError for the empty remaining basket")
    }
    assert_true(error.message().contains("saddlepointlossmodel.hpp:789"))
  })
}

///|
test "saddlepoint protected state and solver objectives are reusable by extensions" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let horizon = today.add_days(365)
    let (basket, latent, _) = credit_loss_fixture(1, 0.1, 0, today, today)
    let extension = saddlepoint_extension(latent, None)
    let erased : &@credit.DefaultLossModel = extension
    basket.setLossModel(Some(erased))
    @observe.LazyObjectBehavior::calculate(basket)

    let notionals = extension.state.remaining_notionals()
    assert_eq(notionals.length(), 1)
    assert_eq(notionals[0], 100.0)
    let probabilities = basket.remainingProbabilities(horizon)
    let inverse_probability = @credit.BinomialLossLatentModel::inverse_cumulative_y(
      extension.state.copula(),
      probabilities[0],
      0,
    )
    let inverse_probabilities = [inverse_probability]
    let factors = [0.0]
    assert_true(
      extension.state.cum_gen_1st_derivative_cond(
        inverse_probabilities, 0.0, factors,
      ) >
      0.0,
    )

    let objective = @credit.SaddlePointObjective::new(
      extension.state,
      inverse_probabilities,
      0.05,
      factors,
    )
    guard @solvers1d.SolverFunction::derivative(objective, 0.0) is Some(_) else {
      fail("SaddlePointObjective must provide the source derivative")
    }

    assert_true(
      (extension.state.as_model().percentileBase(extension, horizon, 0.5) -
      100.0 * ((0.8 - 0.5) / 0.7)).abs() <
      1.0e-5,
    )
    guard extension.last_probability_query is Some(fraction) else {
      fail("Percentile objective did not dispatch through DefaultLossModel")
    }
    assert_true((fraction - (0.8 - 0.5) / 0.7).abs() < 1.0e-5)

    let fixed = saddlepoint_extension(latent, Some(100.0))
    let fixed_erased : &@credit.DefaultLossModel = fixed
    basket.setLossModel(Some(fixed_erased))
    assert_eq(basket.expectedShortfall(horizon, 0.95), 100.0)
  })
}
