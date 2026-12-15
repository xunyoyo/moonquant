///|
test "Gaussian LHP prices a basket and refreshes live correlation and recovery quotes" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let horizon = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let pool = @credit.Pool::new()
    let key = @credit.DefaultProbKey::empty()
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    curve.link_to(
      Some(
        @credit_ts.FlatHazardRate::with_reference_date(
          today,
          Value(0.1),
          day_counter,
        ),
      ),
    )
    pool.add(
      "A",
      @credit.Issuer::new(probabilities=[(key, curve)]),
      contract_trigger=key,
    )
    let basket = @credit.Basket::new(today, ["A"], [100.0], pool)

    let correlation = @quotes.SimpleQuote::new(Some(0.25))
    let recovery = @credit.RecoveryRateQuote::new(value=0.4)
    let recovery_handle = @observe.Handle::new(@observe.Observable::node)
    recovery_handle.link_to(Some(recovery))
    let model = @credit.GaussianLHPLossModel::with_quote_handles(
      @quotes.quote_handle(correlation),
      [recovery_handle],
    )
    basket.setLossModel(Some(model))
    let probability = 1.0 - @core_math.exp(-0.1)
    let expected_loss = basket.expectedTrancheLoss(horizon)
    assert_true((expected_loss - 60.0 * probability).abs() < 1.0e-7)
    assert_true((model.averageProb(horizon) - probability).abs() < 1.0e-12)
    assert_true((model.averageRecovery(horizon) - 0.4).abs() < 1.0e-12)
    assert_eq(model.averageRecovery(today), 0.0)
    assert_eq(model.probOverLoss(horizon, 0.0), 1.0)
    assert_eq(model.probOverLoss(horizon, 0.9), 0.0)
    let loss = model.percentile(horizon, 0.95)
    assert_true(
      (model.probOverLoss(horizon, loss / 100.0) - 0.05).abs() < 1.0e-8,
    )
    assert_true(model.expectedShortfall(horizon, 0.95) > loss)
    correlation.set_value(0.5)
    assert_true(model.percentile(horizon, 0.95) > loss)
    assert_true(
      (model.latent_model().factor_weights()[0][0] - 0.5).abs() < 1.0e-12,
    )
    ignore(recovery.set_value(value=0.6))
    assert_true(
      (basket.expectedTrancheLoss(horizon) - 40.0 * probability).abs() < 1.0e-7,
    )
  })
}

///|
priv struct DerivedLhpLossModel {
  gaussian : @credit.GaussianLHPLossModel
  inner : &@credit.DefaultLossModel
  tail_probability : Double
  mut last_loss_fraction : Double?
}

///|
impl @observe.Observable for DerivedLhpLossModel with fn node(self) {
  @observe.Observable::node(self.inner)
}

///|
impl @credit.DefaultLossModel for DerivedLhpLossModel with fn default_loss_model_base(
  self,
) {
  @credit.DefaultLossModel::default_loss_model_base(self.inner)
}

///|
impl @credit.DefaultLossModel for DerivedLhpLossModel with fn reset_model(self) raise @base.QlError {
  @credit.DefaultLossModel::reset_model(self.inner)
}

///|
impl @credit.DefaultLossModel for DerivedLhpLossModel with fn probOverLoss(
  self,
  _date,
  loss_fraction,
) {
  self.last_loss_fraction = Some(loss_fraction)
  self.tail_probability
}

///|
impl @credit.DefaultLossModel for DerivedLhpLossModel with fn expectedShortfall(
  self,
  date,
  percentile,
) raise @base.QlError {
  self.gaussian.expected_shortfall_base(self, date, percentile)
}

///|
test "Gaussian LHP expected shortfall dispatches to the current loss model" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let horizon = today.add_days(365)
    @observe.Settings::set(evaluation_date=Some(today))
    let pool = @credit.Pool::new()
    let key = @credit.DefaultProbKey::empty()
    let curve : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    curve.link_to(
      Some(
        @credit_ts.FlatHazardRate::with_reference_date(
          today,
          Value(-@core_math.ln(0.9)),
          @daycounters.Actual365Fixed::new().to_day_counter(),
        ),
      ),
    )
    pool.add(
      "A",
      @credit.Issuer::new(probabilities=[(key, curve)]),
      contract_trigger=key,
    )
    let basket = @credit.Basket::new(today, ["A"], [100.0], pool)
    let gaussian = @credit.GaussianLHPLossModel::new(0.25, [0.4])
    basket.setLossModel(Some(gaussian))
    let confidence = 0.95
    let base_shortfall = basket.expectedShortfall(horizon, confidence)
    let loss = gaussian.percentile(horizon, confidence)
    let base_tail = gaussian.probOverLoss(horizon, loss / 100.0)
    assert_true((base_tail - 0.05).abs() < 1.0e-8)

    let derived : DerivedLhpLossModel = {
      gaussian,
      inner: gaussian,
      tail_probability: 0.1,
      last_loss_fraction: None,
    }
    let outer : DerivedLhpLossModel = {
      gaussian,
      inner: derived,
      tail_probability: 0.15,
      last_loss_fraction: None,
    }
    for model in [derived, outer] {
      basket.setLossModel(Some(model))
      let expected_shortfall = base_shortfall +
        loss * (model.tail_probability - base_tail) / (1.0 - confidence)
      assert_true(
        (basket.expectedShortfall(horizon, confidence) - expected_shortfall).abs() <
        1.0e-10,
      )
      guard model.last_loss_fraction is Some(fraction) else {
        fail("tail override was not called")
      }
      assert_true((fraction - loss / 100.0).abs() < 1.0e-12)
      model.last_loss_fraction = None
    }
    assert_true(derived.last_loss_fraction is None)
  })
}
