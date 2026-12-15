///|
fn base_correlation_loss_model_fixture() -> (
  Basket,
  BaseCorrelationTermStructure,
  @time.Date,
) raise @base.QlError {
  let today = @time.Date::new(2026, 1, 1)
  let horizon = today.add_days(365)
  @observe.Settings::set(evaluation_date=Some(today))
  let pool = Pool::new()
  let key = DefaultProbKey::empty()
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  for name in ["A", "B"] {
    let probability : @observe.Handle[
      &@credit_ts.DefaultProbabilityTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    probability.link_to(
      Some(
        @credit_ts.FlatHazardRate::with_reference_date(
          today,
          Value(0.1),
          day_counter,
        ),
      ),
    )
    pool.add(
      name,
      Issuer::new(probabilities=[(key, probability)]),
      contract_trigger=key,
    )
  }
  let basket = Basket::new(
    today,
    ["A", "B"],
    [100.0, 100.0],
    pool,
    attachment_ratio=0.1,
    detachment_ratio=0.9,
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let quote_grid = [
    [@quotes.make_quote_handle(0.2), @quotes.make_quote_handle(0.25)],
    [@quotes.make_quote_handle(0.3), @quotes.make_quote_handle(0.35)],
  ]
  let curve = BaseCorrelationTermStructure::new(
    0,
    calendar,
    @time.Following,
    [@time.Period::new(1, @time.Years), @time.Period::new(2, @time.Years)],
    [0.05, 1.0],
    quote_grid,
    day_counter~,
  )
  (basket, curve, horizon)
}

///|
fn base_correlation_loss_model_smoke(
  base_model : BaseCorrelationBaseModel,
) -> Unit raise {
  let (basket, curve, horizon) = base_correlation_loss_model_fixture()
  let curve_handle : @observe.Handle[BaseCorrelationTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  curve_handle.link_to(Some(curve))
  let model = BaseCorrelationLossModel::new(
    curve_handle,
    [0.4, 0.4],
    base_model,
  ) catch {
    error => fail(@base.QlError::message(error))
  }
  basket.setLossModel(Some(model))
  let expected_loss = basket.expectedTrancheLoss(horizon) catch {
    error => fail(@base.QlError::message(error))
  }
  assert_true(expected_loss >= 0.0)
  assert_true(expected_loss.is_finite())
}

///|
test "Base correlation loss model constructs Gaussian LHP specialization" {
  @observe.with_saved_settings(fn() raise {
    base_correlation_loss_model_smoke(GaussianLHP)
  })
}

///|
test "Base correlation loss model constructs Gaussian binomial specialization" {
  @observe.with_saved_settings(fn() raise {
    base_correlation_loss_model_smoke(GaussianBinomial(0))
  })
}

///|
test "Base correlation loss model constructs t binomial specialization" {
  @observe.with_saved_settings(fn() raise {
    base_correlation_loss_model_smoke(TBinomial({ t_orders: [3, 3], }))
  })
}

///|
fn base_correlation_t_binomial_expected_loss(
  change_after_model_creation : Bool,
) -> Double raise {
  let (basket, curve, horizon) = base_correlation_loss_model_fixture()
  let curve_handle : @observe.Handle[BaseCorrelationTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  curve_handle.link_to(Some(curve))
  let traits : @experimental_math.TCopulaInitTraits = { t_orders: [3, 3], }
  let model = BaseCorrelationLossModel::new(
    curve_handle,
    [0.4, 0.4],
    TBinomial(traits),
  )
  if change_after_model_creation {
    traits.t_orders[0] = 5
  }
  basket.setLossModel(Some(model))
  basket.expectedTrancheLoss(horizon)
}

///|
test "Base correlation loss model copies t copula initialization traits" {
  @observe.with_saved_settings(fn() raise {
    let copied_parameters_loss = base_correlation_t_binomial_expected_loss(true)
    let original_parameters_loss = base_correlation_t_binomial_expected_loss(
      false,
    )
    assert_true(
      (copied_parameters_loss - original_parameters_loss).abs() < 1.0e-12,
    )
  })
}

///|
test "Base correlation loss model constructs inhomogeneous Gaussian specialization" {
  @observe.with_saved_settings(fn() raise {
    base_correlation_loss_model_smoke(IHGaussPool(0))
  })
}

///|
test "Base correlation quote changes rebuild submodels and notify the basket" {
  @observe.with_saved_settings(fn() raise {
    let (basket, _, horizon) = base_correlation_loss_model_fixture()
    let old_quote = @quotes.SimpleQuote::new(Some(0.2))
    let old_handle = @quotes.quote_handle(old_quote)
    // Build a second surface so the first quote can be changed in place.
    let today = @time.Date::new(2026, 1, 1)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let surface = BaseCorrelationTermStructure::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Following,
      [@time.Period::new(1, @time.Years), @time.Period::new(2, @time.Years)],
      [0.05, 1.0],
      [
        [old_handle, @quotes.make_quote_handle(0.25)],
        [@quotes.make_quote_handle(0.3), @quotes.make_quote_handle(0.35)],
      ],
      day_counter~,
    )
    let surface_handle : @observe.Handle[BaseCorrelationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    surface_handle.link_to(Some(surface))
    let model = BaseCorrelationLossModel::new(
      surface_handle,
      [0.4, 0.4],
      GaussianBinomial(0),
    )
    basket.setLossModel(Some(model))
    ignore(basket.expectedTrancheLoss(horizon))
    let basket_revision = @observe.Observable::node(basket).changed_at()
    old_quote.set_value(0.8)
    ignore(@credit.DefaultLossModel::expectedTrancheLoss(model, horizon))
    assert_true(
      @observe.Observable::node(basket).changed_at() > basket_revision,
    )
    assert_eq(@observe.Settings::current().evaluation_date(), Some(today))
  })
}
