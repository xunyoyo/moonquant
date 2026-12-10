///|
test "yield and Z-spread recover their inputs from clean and dirty prices per 100" {
  @observe.with_saved_settings(() => {
    let issue = @time.Date::new(2025, 1, 1)
    let settlement = issue.add_days(73)
    let maturity = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(
      evaluation_date=Some(settlement),
      include_todays_cash_flows=None,
    )
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let coupon = @core.FixedRateCoupon::new(
      maturity, 250.0, 0.05, dc, issue, maturity,
    )
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let bond : &@bonds.Bond = @bonds.BondBase::new(
      0,
      calendar,
      issue_date=issue,
      coupons=[coupon],
    )
    let dirty = @bonds.BondFunctions::dirtyPrice_with_rate(
      bond,
      0.04,
      dc,
      Continuous,
      Annual,
    )
    let clean = @bonds.BondFunctions::cleanPrice_with_rate(
      bond,
      0.04,
      dc,
      Continuous,
      Annual,
    )
    @testkit.assert_close_fraction(dirty - clean, 1.0, 1.0e-12)
    @testkit.assert_close_fraction(
      bond.settlement_value_from_clean_price(clean),
      dirty * 2.5,
      1.0e-12,
    )
    let curve = @yield.FlatForward::with_rate(settlement, 0.03, dc)
    @testkit.assert_close_fraction(
      @bonds.BondFunctions::atmRate(bond, curve),
      0.05,
      1.0e-12,
    )
    let spread_price = @bonds.BondFunctions::dirtyPrice_z_spread(
      bond,
      curve,
      0.01,
      Continuous,
      Annual,
    )
    @testkit.assert_close_fraction(spread_price, dirty, 1.0e-12)
    for
      quote in [
        @bonds.BondPrice::new(clean, Clean),
        @bonds.BondPrice::new(dirty, Dirty),
      ] {
      let rate = @bonds.BondFunctions::yield_rate(
        bond,
        quote,
        dc,
        Continuous,
        Annual,
      )
      @testkit.assert_close_fraction(rate, 0.04, 1.0e-8)
      let spread = @bonds.BondFunctions::zSpread(
        bond,
        quote,
        curve,
        Continuous,
        Annual,
      )
      @testkit.assert_close_fraction(spread, 0.01, 1.0e-8)
    }
  })
}
