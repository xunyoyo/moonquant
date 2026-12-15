///|
test "NthToDefault engine arguments reject explicitly supplied QuantLib null values" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    let (basket, _, _) = credit_loss_fixture(2, 0.1, 0, today, today)
    let args = @credit.NthToDefaultArguments::new()
    args.basket = Some(basket)
    args.side = Some(Buyer)
    args.premium_rate = Some(@base.null())
    assert_credit_loss_error(() => args.validate(), "no premium rate given")
    args.premium_rate = Some(0.05)
    args.upfront_rate = Some(@base.null())
    assert_credit_loss_error(() => args.validate(), "no upfront rate given")
    args.upfront_rate = Some(0.0)
    args.notional = Some(@base.null())
    assert_credit_loss_error(() => args.validate(), "no notional given")
    args.notional = Some(100.0)
    args.ntd_order = Some(@base.null())
    assert_credit_loss_error(() => args.validate(), "no NTD order given")
    args.ntd_order = Some(1)
    args.validate()
  })
}
