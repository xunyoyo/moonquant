///|
test "CDO snapshots its integration period and leaves valuation date unset" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = @time.Date::new(2027, 1, 1)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let schedule = @schedules.Schedule::from_dates([today, maturity])
    let probability : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
      today,
      Value(0.2),
      day_counter,
    )
    let default_handle = @observe.Handle::new(@observe.Observable::node)
    default_handle.link_to(Some(probability))
    let discount_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.05, day_counter,
    )
    let discount_handle = @observe.Handle::new(@observe.Observable::node)
    discount_handle.link_to(Some(discount_curve))
    let gaussian : &@credit.OneFactorCopula = @credit.OneFactorGaussianCopula::new(
      @quotes.make_quote_handle(0.0),
    )
    let copula_handle = @observe.Handle::new(@observe.Observable::node)
    copula_handle.link_to(Some(gaussian))
    let make_cdo = fn(step : @time.Period) raise {
      @credit.CDO::new(
        0.0,
        1.0,
        [100.0],
        [default_handle],
        copula_handle,
        true,
        schedule,
        0.05,
        day_counter,
        0.4,
        0.0,
        discount_handle,
        25,
        integration_step=step,
      )
    }
    let step = @time.Period::new(1, @time.Months)
    let contract = make_cdo(step)
    let monthly = make_cdo(step.copy())
    step.mul_assign(3)
    let quarterly = make_cdo(step)
    assert_true(monthly.premiumValue() != quarterly.premiumValue())
    assert_eq(contract.premiumValue(), monthly.premiumValue())
    assert_eq(contract.protectionValue(), monthly.protectionValue())
    assert_eq(contract.fairPremium(), monthly.fairPremium())
    assert_eq(contract.error(), monthly.error())
    let npv = @valuation.Instrument::npv(contract)
    assert_eq(npv, @valuation.Instrument::npv(monthly))
    @valuation.Instrument::recalculate(contract)
    assert_eq(@valuation.Instrument::npv(contract), npv)
    let valuation_date = Ok(@valuation.Instrument::valuation_date(contract)) catch {
      error => Err(error)
    }
    assert_true(
      valuation_date is Err(@base.Requirement("valuation date not provided")),
    )
  })
}

///|
test "CDO rejects an integration period that cannot reach the next coupon date" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let schedule = @schedules.Schedule::from_dates([today, today.add_days(30)])
    let defaults : @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let copula : @observe.Handle[&@credit.OneFactorCopula] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
    )
    let contract = @credit.CDO::new(
      0.0,
      1.0,
      [100.0],
      [defaults],
      copula,
      true,
      schedule,
      0.05,
      day_counter,
      0.4,
      0.0,
      discount,
      20,
      integration_step=@time.Period::new(0, @time.Days),
    )
    assert_credit_loss_error(
      () => contract.premiumValue(),
      "integration step does not advance",
    )
  })
}
