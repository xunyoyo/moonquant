///|
test "CashFlows date range uses coupon accrual dates and payment dates" {
  let coupon = FixedRateCoupon::new(
    @time.Date::new(2025, 7, 1),
    100.0,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @time.Date::new(2025, 1, 1),
    @time.Date::new(2025, 7, 1),
  )
  let redemption = SimpleCashFlow::new(100.0, @time.Date::new(2025, 12, 31))
  let leg : Leg = [coupon, redemption]
  assert_eq(CashFlows::startDate(leg), @time.Date::new(2025, 1, 1))
  assert_eq(CashFlows::maturityDate(leg), @time.Date::new(2025, 12, 31))
}

///|
test "CashFlows select and aggregate flows on settlement dates" {
  let before = SimpleCashFlow::new(10.0, @time.Date::new(2025, 6, 1))
  let same_day_coupon = FixedRateCoupon::new(
    @time.Date::new(2025, 7, 1),
    100.0,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    @time.Date::new(2025, 1, 1),
    @time.Date::new(2025, 7, 1),
  )
  let same_day_redemption = SimpleCashFlow::new(
    100.0,
    @time.Date::new(2025, 7, 1),
  )
  let leg : Leg = [before, same_day_coupon, same_day_redemption]
  let settlement = @time.Date::new(2025, 7, 1)
  assert_eq(
    CashFlows::previousCashFlowDate(
      leg,
      include_settlement_date_flows=Some(true),
      settlement_date=settlement,
    ),
    @time.Date::new(2025, 6, 1),
  )
  assert_eq(
    CashFlows::nextCashFlowAmount(
      leg,
      include_settlement_date_flows=Some(true),
      settlement_date=settlement,
    ),
    100.0 + same_day_coupon.amount(),
  )
  assert_false(
    CashFlows::isExpired(
      leg,
      include_settlement_date_flows=Some(true),
      settlement_date=settlement,
    ),
  )
  assert_true(
    CashFlows::isExpired(
      leg,
      include_settlement_date_flows=Some(false),
      settlement_date=settlement,
    ),
  )
}

///|
test "CashFlows constant-yield NPV, duration, convexity, and IRR" {
  let settlement = @time.Date::new(2025, 1, 1)
  let payment = @time.Date::new(2026, 1, 1)
  let cashflow = SimpleCashFlow::new(100.0, payment)
  let leg : Leg = [cashflow]
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let interest_rate = @curvebase.InterestRate::from_rate(
    0.05,
    day_counter,
    @curvebase.Compounding::Compounded,
    @time.Frequency::Annual,
  )
  let price = CashFlows::npv_at_yield(
    leg,
    interest_rate,
    settlement_date=settlement,
    npv_date=settlement,
  )
  assert_true((price - 100.0 / 1.05).abs() < 1.0e-10)
  assert_true(
    (CashFlows::duration(
      leg,
      interest_rate,
      Simple,
      settlement_date=settlement,
      npv_date=settlement,
    ) -
    1.0).abs() <
    1.0e-10,
  )
  assert_true(
    (CashFlows::duration(
      leg,
      interest_rate,
      Modified,
      settlement_date=settlement,
      npv_date=settlement,
    ) -
    1.0 / 1.05).abs() <
    1.0e-10,
  )
  assert_true(
    (CashFlows::yield_rate(
      leg,
      price,
      day_counter,
      @curvebase.Compounding::Compounded,
      @time.Frequency::Annual,
      settlement_date=settlement,
      npv_date=settlement,
      guess=0.05,
    ) -
    0.05).abs() <
    1.0e-8,
  )
}

///|
test "CashFlows z-spread pricing and calibration agree" {
  let settlement = @time.Date::new(2025, 1, 1)
  let payment = @time.Date::new(2026, 1, 1)
  let cashflow = SimpleCashFlow::new(100.0, payment)
  let leg : Leg = [cashflow]
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    settlement,
    0.05,
    day_counter,
    compounding=@curvebase.Compounding::Compounded,
    frequency=@time.Frequency::Annual,
  )
  let price = CashFlows::npv_z_spread(
    leg,
    curve,
    0.02,
    @curvebase.Compounding::Compounded,
    @time.Frequency::Annual,
    settlement_date=settlement,
    npv_date=settlement,
  )
  assert_true((price - 100.0 / 1.07).abs() < 1.0e-8)
  let spread = CashFlows::zSpread(
    leg,
    price,
    curve,
    @curvebase.Compounding::Compounded,
    @time.Frequency::Annual,
    settlement_date=settlement,
    npv_date=settlement,
    guess=0.02,
  )
  assert_true((spread - 0.02).abs() < 1.0e-8)
}
