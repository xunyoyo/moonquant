///|
priv struct BasketTestClaim {
  base : @instruments_credit.ClaimBase
  mut loss : Double
}

///|
impl @observe.Observable for BasketTestClaim with fn node(self) {
  self.base.node()
}

///|
impl @instruments_credit.Claim for BasketTestClaim with fn claim_base(self) {
  self.base
}

///|
impl @instruments_credit.Claim for BasketTestClaim with fn amount(self, _, _, _) {
  self.loss
}

///|
priv struct BasketTestModel {
  base : DefaultLossModelBase
  mut loss_fraction : Double?
}

///|
impl @observe.Observable for BasketTestModel with fn node(self) {
  self.base.node()
}

///|
impl DefaultLossModel for BasketTestModel with fn default_loss_model_base(self) {
  self.base
}

///|
impl DefaultLossModel for BasketTestModel with fn reset_model(_) {
  ()
}

///|
impl DefaultLossModel for BasketTestModel with fn probOverLoss(
  self,
  _,
  fraction,
) {
  self.loss_fraction = Some(fraction)
  0.25
}

///|
fn basket_notification_fixture() -> (Basket, BasketTestClaim, @time.Date) raise @base.QlError {
  let inception = @time.Date::new(2026, 1, 1)
  let default_date = @time.Date::new(2026, 1, 2)
  let today = @time.Date::new(2026, 1, 3)
  @observe.Settings::set(evaluation_date=Some(today))
  let claim = { base: @instruments_credit.ClaimBase::new(), loss: 5.0, }
  let currency : @currency.Currency = Default::default()
  let event = BankruptcyEvent::with_recovery_rate(
    default_date,
    currency,
    SnrFor,
    today,
    0.9,
  )
  let key = DefaultProbKey::new(
    [DefaultType::new(default_type=Bankruptcy)],
    currency,
    SnrFor,
  )
  let names = ["defaulted", "survivor"]
  let pool = Pool::new()
  pool.add(
    names[0],
    Issuer::new(events=DefaultEventSet::new(events=[event])),
    contract_trigger=key,
  )
  pool.add(names[1], Issuer::new(), contract_trigger=key)
  let basket = Basket::new(
    inception,
    names,
    [50.0, 50.0],
    pool,
    attachment_ratio=0.03,
    detachment_ratio=0.07,
    claim~,
  )
  (basket, claim, today)
}

///|
test "Basket refreshes attachment after a same-day Claim notification" {
  @observe.with_saved_settings(fn() raise {
    let (basket, claim, _) = basket_notification_fixture()
    basket.computeBasket()
    assert_eq(basket.remainingAttachmentAmount(), 5.0)
    claim.loss = 6.0
    assert_eq(basket.settledLoss(), 5.0)
    @instruments_credit.Claim::update(claim)
    assert_eq(basket.remainingAttachmentAmount(), 6.0)
    assert_eq(basket.settledLoss(), 6.0)
    assert_eq(basket.cumulatedLoss(), 6.0)
    assert_eq(basket.remainingNotional(), 50.0)
    assert_eq(basket.remainingNotionals(), [50.0])
    assert_eq(basket.remainingNames(), ["survivor"])
    assert_eq(basket.liveList(), [1])
    assert_eq(basket.remainingSize(), 1)
    assert_true(basket.remainingDefaultKeys() == [basket.defaultKeys()[1]])
  })
}

///|
test "Basket refreshes the constructor cache on the first Claim notification" {
  @observe.with_saved_settings(fn() raise {
    let (basket, claim, _) = basket_notification_fixture()
    assert_eq(basket.remainingDetachmentAmount(), 0.0)
    @instruments_credit.Claim::update(claim)
    assert_eq(basket.remainingDetachmentAmount(), basket.detachmentAmount())
    assert_true((basket.remainingDetachmentAmount() - 7.0).abs() < 1.0e-14)
  })
}

///|
test "Frozen Basket refreshes tranche notional and probability input" {
  @observe.with_saved_settings(fn() raise {
    let (tranche_basket, tranche_claim, _) = basket_notification_fixture()
    let model = { base: DefaultLossModelBase::new(), loss_fraction: None, }
    tranche_basket.setLossModel(Some(model))
    assert_eq(tranche_basket.remainingDetachmentAmount(), 0.0)
    assert_true(
      (tranche_basket.remainingTrancheNotional() - 2.0).abs() < 1.0e-14,
    )
    @observe.LazyObjectBehavior::freeze(tranche_basket)
    tranche_claim.loss = 6.0
    @instruments_credit.Claim::update(tranche_claim)
    assert_true(
      (tranche_basket.remainingTrancheNotional() - 1.0).abs() < 1.0e-14,
    )

    let (probability_basket, probability_claim, today) = basket_notification_fixture()
    probability_basket.setLossModel(Some(model))
    assert_eq(probability_basket.probOverLoss(today, 0.75), 0.25)
    guard model.loss_fraction is Some(before) else {
      fail("missing model input")
    }
    assert_true((before - 0.5).abs() < 1.0e-14)
    @observe.LazyObjectBehavior::freeze(probability_basket)
    probability_claim.loss = 6.0
    @instruments_credit.Claim::update(probability_claim)
    assert_eq(probability_basket.probOverLoss(today, 0.75), 0.25)
    guard model.loss_fraction is Some(after) else {
      fail("missing model input")
    }
    assert_true(after.abs() < 1.0e-14)
  })
}

///|
test "Basket follows Claim dependency revisions and evaluation dates" {
  @observe.with_saved_settings(fn() raise {
    let (basket, claim, _) = basket_notification_fixture()
    let source = @observe.Node::new()
    let dependency = @observe.Node::new()
    dependency.register_with(source)
    claim.base.node().register_with(dependency)
    basket.update()
    assert_eq(basket.remainingAttachmentAmount(), 5.0)
    claim.loss = 6.0
    source.touch()
    assert_eq(basket.remainingAttachmentAmount(), 6.0)
    @observe.Settings::set(evaluation_date=Some(basket.refDate()))
    assert_eq(basket.remainingAttachmentAmount(), 3.0)
    assert_eq(basket.remainingNotional(), 100.0)
    assert_eq(basket.liveList(), [0, 1])
  })
}

///|
fn basket_date_fixture(date : @time.Date) -> Basket raise @base.QlError {
  @observe.Settings::set(evaluation_date=Some(date))
  let pool = Pool::new()
  pool.add("survivor", Issuer::new())
  Basket::new(
    date,
    ["survivor"],
    [100.0],
    pool,
    attachment_ratio=0.03,
    detachment_ratio=0.07,
  )
}

///|
test "Basket refreshes each tranche amount after the evaluation date returns" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2026, 1, 1)
    let next_date = date.add_days(1)
    let readers : Array[((Basket) -> Double raise @base.QlError, Double)] = [
      (basket => basket.remainingAttachmentAmount(), 3.0),
      (basket => basket.remainingDetachmentAmount(), 7.0),
      (basket => basket.remainingTrancheNotional(), 4.0),
    ]
    for frozen in [false, true] {
      for entry in readers {
        let (read, expected) = entry
        let basket = basket_date_fixture(date)
        let model = { base: DefaultLossModelBase::new(), loss_fraction: None, }
        basket.setLossModel(Some(model))
        if frozen {
          @observe.LazyObjectBehavior::freeze(basket)
        }
        assert_eq(basket.remainingAttachmentAmount(), 0.0)
        assert_eq(basket.remainingDetachmentAmount(), 0.0)
        @observe.Settings::set(evaluation_date=Some(next_date))
        @observe.Settings::set(evaluation_date=Some(date))
        assert_true((read(basket) - expected).abs() < 1.0e-14)
        if frozen {
          assert_true(model.base.basket.empty())
        }
      }
    }
  })
}

///|
test "Frozen Basket passes the refreshed loss fraction after the date returns" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2026, 1, 1)
    let basket = basket_date_fixture(date)
    let model = { base: DefaultLossModelBase::new(), loss_fraction: None, }
    basket.setLossModel(Some(model))
    @observe.LazyObjectBehavior::freeze(basket)
    @observe.Settings::set(evaluation_date=Some(date.add_days(1)))
    @observe.Settings::set(evaluation_date=Some(date))
    assert_eq(basket.probOverLoss(date, 0.5), 0.25)
    guard model.loss_fraction is Some(fraction) else {
      fail("missing model input")
    }
    assert_true((fraction - 0.5).abs() < 1.0e-14)
    assert_true(model.base.basket.empty())
  })
}

///|
test "Basket refreshes only when the Settings revision advances" {
  @observe.with_saved_settings(fn() raise {
    let date = @time.Date::new(2026, 1, 1)
    let basket = basket_date_fixture(date)
    @observe.Settings::set(evaluation_date=Some(date))
    assert_eq(basket.remainingAttachmentAmount(), 0.0)
    let include_events = @observe.Settings::current().include_reference_date_events()
    @observe.Settings::set(include_reference_date_events=!include_events)
    assert_eq(basket.remainingAttachmentAmount(), 3.0)
  })
}

///|
test "Basket observes the assigned model and switches registrations" {
  @observe.with_saved_settings(fn() raise {
    let (basket, claim, _) = basket_notification_fixture()
    let first = { base: DefaultLossModelBase::new(), loss_fraction: None, }
    let second = { base: DefaultLossModelBase::new(), loss_fraction: None, }
    basket.setLossModel(Some(first))
    first.base.node().touch()
    basket.setLossModel(Some(second))
    assert_eq(basket.remainingAttachmentAmount(), 5.0)
    claim.loss = 6.0
    first.base.node().touch()
    assert_eq(basket.remainingAttachmentAmount(), 5.0)
    second.base.node().touch()
    assert_eq(basket.remainingAttachmentAmount(), 6.0)
    basket.setLossModel(None)
    claim.loss = 5.0
    second.base.node().touch()
    assert_eq(basket.remainingAttachmentAmount(), 6.0)
  })
}
