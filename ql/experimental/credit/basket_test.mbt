///|
test "Empty Basket exposes zero notional without an evaluation date" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    let basket = @credit.Basket::empty()
    assert_eq(basket.notional(), 0.0)
    assert_true(basket.notionals().is_empty())
    assert_true(@observe.Settings::current().evaluation_date() is None)
  })
}

///|
priv struct BindingTestModel {
  base : @credit.DefaultLossModelBase
  mut reset_count : Int32
  mut reset_basket : @credit.Basket?
}

///|
impl @observe.Observable for BindingTestModel with fn node(self) {
  self.base.node()
}

///|
impl @credit.DefaultLossModel for BindingTestModel with fn default_loss_model_base(
  self,
) {
  self.base
}

///|
impl @credit.DefaultLossModel for BindingTestModel with fn reset_model(self) raise {
  self.reset_basket = Some(self.base.basket())
  self.reset_count += 1
}

///|
impl @credit.DefaultLossModel for BindingTestModel with fn expectedTrancheLoss(
  self,
  _,
) raise {
  self.base.basket().notional()
}

///|
fn binding_test_basket(
  date : @time.Date,
  notional : Double,
) -> @credit.Basket raise @base.QlError {
  let pool = @credit.Pool::new()
  pool.add("issuer", @credit.Issuer::new())
  @credit.Basket::new(date, ["issuer"], [notional], pool)
}

///|
test "Basket links a downstream loss model before reset and rebinds by identity" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(date))
    let first = binding_test_basket(date, 100.0)
    let second = binding_test_basket(date, 200.0)
    let model = {
      base: @credit.DefaultLossModelBase::new(),
      reset_count: 0,
      reset_basket: None,
    }
    first.setLossModel(Some(model))
    assert_eq(model.reset_count, 0)
    assert_eq(first.expectedTrancheLoss(date), 100.0)
    assert_true(
      model.reset_basket is Some(basket) && physical_equal(basket, first),
    )
    assert_eq(model.reset_count, 1)
    @observe.LazyObjectBehavior::recalculate(first)
    assert_eq(model.reset_count, 1)

    second.setLossModel(Some(model))
    @observe.LazyObjectBehavior::calculate(second)
    assert_true(
      model.reset_basket is Some(basket) && physical_equal(basket, second),
    )
    assert_eq(model.reset_count, 2)
    assert_eq(second.expectedTrancheLoss(date), 200.0)
    @observe.LazyObjectBehavior::recalculate(first)
    assert_true(
      model.reset_basket is Some(basket) && physical_equal(basket, first),
    )
    assert_eq(model.reset_count, 3)
  })
}

///|
test "Each Basket statistic initializes its loss model on first calculation" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(date))
    let entries : Array[
      (String, (@credit.Basket) -> Unit raise @base.QlError, String?),
    ] = [
      (
        "remainingTrancheNotional",
        basket => ignore(basket.remainingTrancheNotional()),
        None,
      ),
      (
        "dated remainingTrancheNotional",
        basket => ignore(basket.remainingTrancheNotional(end_date=date)),
        None,
      ),
      (
        "probOverLoss",
        basket => ignore(basket.probOverLoss(date, 0.5)),
        Some("probOverLoss Not implemented for this model."),
      ),
      (
        "percentile",
        basket => ignore(basket.percentile(date, 0.5)),
        Some("percentile Not implemented for this model."),
      ),
      (
        "expectedShortfall",
        basket => ignore(basket.expectedShortfall(date, 0.5)),
        Some("eSF Not implemented for this model."),
      ),
      (
        "splitVaRLevel",
        basket => ignore(basket.splitVaRLevel(date, 0.5)),
        Some("splitVaRLevel Not implemented for this model."),
      ),
      (
        "lossDistribution",
        basket => ignore(basket.lossDistribution(date)),
        Some("lossDistribution Not implemented for this model."),
      ),
      (
        "densityTrancheLoss",
        basket => ignore(basket.densityTrancheLoss(date, 0.5)),
        Some("densityTrancheLoss Not implemented for this model."),
      ),
      (
        "defaultCorrelation",
        basket => ignore(basket.defaultCorrelation(date, 0, 0)),
        Some("defaultCorrelation Not implemented for this model."),
      ),
      (
        "probsBeingNthEvent",
        basket => ignore(basket.probsBeingNthEvent(1, date)),
        Some("probsBeingNthEvent Not implemented for this model."),
      ),
      (
        "probAtLeastNEvents",
        basket => ignore(basket.probAtLeastNEvents(1, date)),
        Some("probAtLeastNEvents Not implemented for this model."),
      ),
      (
        "recoveryRate",
        basket => ignore(basket.recoveryRate(date, 0)),
        Some("expected recovery Not implemented for this model."),
      ),
    ]
    for entry in entries {
      let (name, calculate, expected_failure) = entry
      let basket = binding_test_basket(date, 100.0)
      let model = {
        base: @credit.DefaultLossModelBase::new(),
        reset_count: 0,
        reset_basket: None,
      }
      basket.setLossModel(Some(model))
      let failure = try {
        calculate(basket)
        None
      } catch {
        @base.QlError::Failure(message) => Some(message)
        error => raise error
      }
      assert_true(failure == expected_failure, msg=name)
      assert_eq(model.reset_count, 1)
      assert_true(
        model.reset_basket is Some(linked) && physical_equal(linked, basket),
      )
    }
  })
}
