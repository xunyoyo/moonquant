// Ported from QuantLib v1.44 test-suite/catbonds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012, 2013 Grzegorz Andruszkiewicz

///|
fn catbonds_test_date(
  year : Int32,
  month : Int32,
  day : Int32,
) -> @time.Date raise @base.QlError {
  @time.Date::new(year, month, day)
}

///|
fn catbonds_test_event_risk(
  events : Array[(@time.Date, Double)],
) -> EventSet raise @base.QlError {
  EventSet::new(
    events,
    catbonds_test_date(2011, 1, 1),
    catbonds_test_date(2014, 12, 31),
  )
}

///|
struct CatBondsTestNoOffset {}

///|
impl EventPaymentOffset for CatBondsTestNoOffset with fn paymentDate(
  _,
  event_date,
) {
  event_date
}

///|
fn catbonds_test_curve(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, rate, day_counter,
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn catbonds_test_schedule() -> @schedules.Schedule raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(market=@calendars.GovernmentBond),
    ),
  )
  @schedules.Schedule::new(
    catbonds_test_date(2004, 11, 30),
    catbonds_test_date(2008, 11, 30),
    @time.Period::new(6, @time.Months),
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Backward,
    false,
  )
}

///|
fn catbonds_test_cat_bond(
  engine : &CatBondEngine,
  notional_risk : &NotionalRisk,
  forwarding_curve : @observe.Handle[&@yield.YieldTermStructure],
  spreads~ : Array[Double] = [],
) -> FloatingCatBond raise @base.QlError {
  let index = @ibor.USDLibor::new(
    @time.Period::new(6, @time.Months),
    forwarding=forwarding_curve,
  ).as_ibor_index()
  let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
  let bond = FloatingCatBond::new(
    1,
    1000000.0,
    catbonds_test_schedule(),
    index,
    day_counter,
    Some(notional_risk),
    payment_convention=@time.ModifiedFollowing,
    fixing_days=1,
    gearings=[],
    spreads~,
    redemption=100.0,
    issue_date=catbonds_test_date(2004, 11, 30),
  )
  set_cat_bond_pricing_engine(bond, engine)
  let bond_view : &@bonds.Bond = bond
  @coupons.setCouponPricer(
    bond_view.cashflows(),
    @coupons.BlackIborCouponPricer::new(),
  )
  bond
}

///|
fn catbonds_test_clean_price(bond : FloatingCatBond) -> Double raise {
  let bond_view : &@bonds.Bond = bond
  bond_view.clean_price()
}

///|
fn catbonds_test_yield(
  bond : FloatingCatBond,
  day_counter : @time.DayCounter,
) -> Double raise {
  let bond_view : &@bonds.Bond = bond
  bond_view.yield_rate(day_counter, @curvebase.Simple, @time.Annual)
}

///|
fn catbonds_test_no_event_risk() -> EventSet raise @base.QlError {
  EventSet::new(
    [],
    catbonds_test_date(2000, 1, 1),
    catbonds_test_date(2010, 12, 31),
  )
}

///|
test "catbonds.cpp::testEventSetForWholeYears" {
  let risk = catbonds_test_event_risk([
    (catbonds_test_date(2012, 2, 1), 100.0),
    (catbonds_test_date(2013, 7, 1), 150.0),
    (catbonds_test_date(2014, 1, 5), 50.0),
  ])
  let simulation : &CatSimulation = CatRisk::newSimulation(
    risk,
    catbonds_test_date(2015, 1, 1),
    catbonds_test_date(2015, 12, 31),
  )
  let path : Array[(@time.Date, Double)] = []
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path.length(), 0)
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path, [(catbonds_test_date(2015, 2, 1), 100.0)])
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path, [(catbonds_test_date(2015, 7, 1), 150.0)])
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path, [(catbonds_test_date(2015, 1, 5), 50.0)])
  assert_false(CatSimulation::nextPath(simulation, path))
}

///|
test "catbonds.cpp::testEventSetForIrregularPeriods" {
  let risk = catbonds_test_event_risk([
    (catbonds_test_date(2012, 2, 1), 100.0),
    (catbonds_test_date(2013, 7, 1), 150.0),
    (catbonds_test_date(2014, 1, 5), 50.0),
  ])
  let simulation : &CatSimulation = CatRisk::newSimulation(
    risk,
    catbonds_test_date(2015, 1, 2),
    catbonds_test_date(2016, 1, 5),
  )
  let path : Array[(@time.Date, Double)] = []
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path.length(), 0)
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path, [
    (catbonds_test_date(2015, 7, 1), 150.0),
    (catbonds_test_date(2016, 1, 5), 50.0),
  ])
  assert_false(CatSimulation::nextPath(simulation, path))
}

///|
test "catbonds.cpp::testEventSetForNoEvents" {
  let risk = catbonds_test_event_risk([])
  let simulation : &CatSimulation = CatRisk::newSimulation(
    risk,
    catbonds_test_date(2015, 1, 2),
    catbonds_test_date(2016, 1, 5),
  )
  let path : Array[(@time.Date, Double)] = []
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path.length(), 0)
  assert_true(CatSimulation::nextPath(simulation, path))
  assert_eq(path.length(), 0)
  assert_false(CatSimulation::nextPath(simulation, path))
}

///|
test "catbonds.cpp::testBetaRisk" {
  let risk = BetaRisk::new(100.0, 100.0, 10.0, 15.0)
  let simulation : &CatSimulation = CatRisk::newSimulation(
    risk,
    catbonds_test_date(2015, 1, 2),
    catbonds_test_date(2018, 1, 2),
  )
  let path : Array[(@time.Date, Double)] = []
  let mut sum = 0.0
  let mut sum_squares = 0.0
  let mut event_count = 0.0
  let mut event_count_squares = 0.0
  let paths = 1000000.0
  for _ in 0..<1000000 {
    assert_true(CatSimulation::nextPath(simulation, path))
    let mut process_value = 0.0
    for event in path {
      process_value += event.1
    }
    sum += process_value
    sum_squares += process_value * process_value
    let count = path.length().to_double()
    event_count += count
    event_count_squares += count * count
  }
  let poisson_mean = event_count / paths
  let poisson_variance = event_count_squares / paths -
    poisson_mean * poisson_mean
  @testkit.assert_close_percent(poisson_mean, 3.0 / 100.0, 2.0)
  @testkit.assert_close_percent(poisson_variance, 3.0 / 100.0, 5.0)
  let actual_mean = sum / paths
  @testkit.assert_close_percent(actual_mean, 3.0 * 10.0 / 100.0, 1.0)
  let actual_variance = sum_squares / paths - actual_mean * actual_mean
  @testkit.assert_close_percent(
    actual_variance,
    3.0 * (15.0 * 15.0 + 10.0 * 10.0) / 100.0,
    1.0,
  )
}

///|
test "catbonds.cpp::testCatBondInDoomScenario" {
  @observe.with_saved_settings(() => {
    let today = catbonds_test_date(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let forwarding_curve = catbonds_test_curve(today, 0.025)
    let discount_curve = catbonds_test_curve(today, 0.03)
    let events = [(catbonds_test_date(2004, 11, 30), 1000.0)]
    let event_risk : &CatRisk = EventSet::new(
      events,
      catbonds_test_date(2004, 11, 30),
      catbonds_test_date(2008, 11, 30),
    )
    let payment_offset : &EventPaymentOffset = CatBondsTestNoOffset::{ }
    let notional_risk : &NotionalRisk = DigitalNotionalRisk::new(
      payment_offset, 100.0,
    )
    let bond = catbonds_test_cat_bond(
      MonteCarloCatBondEngine::new(event_risk, discount_curve~),
      notional_risk,
      forwarding_curve,
    )
    assert_eq(catbonds_test_clean_price(bond), 0.0)
    @testkit.assert_close_percent(CatBond::lossProbability(bond), 1.0, 1.0e-6)
    @testkit.assert_close_percent(
      CatBond::exhaustionProbability(bond),
      1.0,
      1.0e-6,
    )
    @testkit.assert_close_percent(CatBond::expectedLoss(bond), 1.0, 1.0e-6)
  })
}

///|
test "catbonds.cpp::testCatBondWithDoomOnceInTenYears" {
  @observe.with_saved_settings(() => {
    let today = catbonds_test_date(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let forwarding_curve = catbonds_test_curve(today, 0.025)
    let discount_curve = catbonds_test_curve(today, 0.03)
    let events = [(catbonds_test_date(2008, 11, 30), 1000.0)]
    let event_risk : &CatRisk = EventSet::new(
      events,
      catbonds_test_date(2004, 11, 30),
      catbonds_test_date(2044, 11, 30),
    )
    let payment_offset : &EventPaymentOffset = CatBondsTestNoOffset::{ }
    let notional_risk : &NotionalRisk = DigitalNotionalRisk::new(
      payment_offset, 100.0,
    )
    let bond = catbonds_test_cat_bond(
      MonteCarloCatBondEngine::new(event_risk, discount_curve~),
      notional_risk,
      forwarding_curve,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let price = catbonds_test_clean_price(bond)
    let yield_rate = catbonds_test_yield(bond, day_counter)
    @testkit.assert_close_percent(CatBond::lossProbability(bond), 0.1, 1.0e-6)
    @testkit.assert_close_percent(
      CatBond::exhaustionProbability(bond),
      0.1,
      1.0e-6,
    )
    @testkit.assert_close_percent(CatBond::expectedLoss(bond), 0.1, 1.0e-6)

    let no_event_risk : &CatRisk = catbonds_test_no_event_risk()
    set_cat_bond_pricing_engine(
      bond,
      MonteCarloCatBondEngine::new(no_event_risk, discount_curve~),
    )
    let risk_free_price = catbonds_test_clean_price(bond)
    let risk_free_yield = catbonds_test_yield(bond, day_counter)
    @testkit.assert_close_percent(CatBond::lossProbability(bond), 0.0, 1.0e-6)
    @testkit.assert_close_percent(
      CatBond::exhaustionProbability(bond),
      0.0,
      1.0e-6,
    )
    assert_true(CatBond::expectedLoss(bond).abs() < 1.0e-6)
    @testkit.assert_close_percent(price, risk_free_price * 0.9, 1.0e-6)
    assert_true(risk_free_yield < yield_rate)
  })
}

///|
test "catbonds.cpp::testCatBondWithDoomOnceInTenYearsProportional" {
  @observe.with_saved_settings(() => {
    let today = catbonds_test_date(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let forwarding_curve = catbonds_test_curve(today, 0.025)
    let discount_curve = catbonds_test_curve(today, 0.03)
    let events = [(catbonds_test_date(2008, 11, 30), 1000.0)]
    let event_risk : &CatRisk = EventSet::new(
      events,
      catbonds_test_date(2004, 11, 30),
      catbonds_test_date(2044, 11, 30),
    )
    let payment_offset : &EventPaymentOffset = CatBondsTestNoOffset::{ }
    let notional_risk : &NotionalRisk = ProportionalNotionalRisk::new(
      payment_offset, 500.0, 1500.0,
    )
    let bond = catbonds_test_cat_bond(
      MonteCarloCatBondEngine::new(event_risk, discount_curve~),
      notional_risk,
      forwarding_curve,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let price = catbonds_test_clean_price(bond)
    let yield_rate = catbonds_test_yield(bond, day_counter)
    @testkit.assert_close_percent(CatBond::lossProbability(bond), 0.1, 1.0e-6)
    @testkit.assert_close_percent(
      CatBond::exhaustionProbability(bond),
      0.0,
      1.0e-6,
    )
    @testkit.assert_close_percent(CatBond::expectedLoss(bond), 0.05, 1.0e-6)

    let no_event_risk : &CatRisk = catbonds_test_no_event_risk()
    set_cat_bond_pricing_engine(
      bond,
      MonteCarloCatBondEngine::new(no_event_risk, discount_curve~),
    )
    let risk_free_price = catbonds_test_clean_price(bond)
    let risk_free_yield = catbonds_test_yield(bond, day_counter)
    @testkit.assert_close_percent(CatBond::lossProbability(bond), 0.0, 1.0e-6)
    assert_true(CatBond::expectedLoss(bond).abs() < 1.0e-6)
    @testkit.assert_close_percent(price, risk_free_price * 0.95, 1.0e-6)
    assert_true(risk_free_yield < yield_rate)
  })
}

///|
test "catbonds.cpp::testCatBondWithGeneratedEventsProportional" {
  @observe.with_saved_settings(() => {
    let today = catbonds_test_date(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let forwarding_curve = catbonds_test_curve(today, 0.025)
    let discount_curve = catbonds_test_curve(today, 0.03)
    let event_risk : &CatRisk = BetaRisk::new(5000.0, 50.0, 500.0, 500.0)
    let payment_offset : &EventPaymentOffset = CatBondsTestNoOffset::{ }
    let notional_risk : &NotionalRisk = ProportionalNotionalRisk::new(
      payment_offset, 500.0, 1500.0,
    )
    let bond = catbonds_test_cat_bond(
      MonteCarloCatBondEngine::new(event_risk, discount_curve~),
      notional_risk,
      forwarding_curve,
    )
    let day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let price = catbonds_test_clean_price(bond)
    let yield_rate = catbonds_test_yield(bond, day_counter)
    assert_true(CatBond::lossProbability(bond) < 1.0)
    assert_true(CatBond::lossProbability(bond) > 0.0)
    assert_true(CatBond::exhaustionProbability(bond) < 1.0)
    assert_true(CatBond::exhaustionProbability(bond) > 0.0)
    assert_true(CatBond::expectedLoss(bond) > 0.0)

    let no_event_risk : &CatRisk = catbonds_test_no_event_risk()
    set_cat_bond_pricing_engine(
      bond,
      MonteCarloCatBondEngine::new(no_event_risk, discount_curve~),
    )
    let risk_free_price = catbonds_test_clean_price(bond)
    let risk_free_yield = catbonds_test_yield(bond, day_counter)
    @testkit.assert_close_percent(CatBond::lossProbability(bond), 0.0, 1.0e-6)
    assert_true(CatBond::expectedLoss(bond).abs() < 1.0e-6)
    assert_true(risk_free_price > price)
    assert_true(risk_free_yield < yield_rate)
  })
}

///|
test "catbonds.cpp::testRiskFreeAgainstFloatingRateBond" {
  @observe.with_saved_settings(() => {
    let today = catbonds_test_date(2004, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let forwarding_curve = catbonds_test_curve(today, 0.025)
    let discount_curve = catbonds_test_curve(today, 0.03)
    let index = @ibor.USDLibor::new(
      @time.Period::new(6, @time.Months),
      forwarding=forwarding_curve,
    ).as_ibor_index()
    let schedule = catbonds_test_schedule()
    let accrual_day_counter = @daycounters.ActualActual::new(@daycounters.ISMA).to_day_counter()
    let pricer = @coupons.BlackIborCouponPricer::new()
    let no_event_risk : &CatRisk = catbonds_test_no_event_risk()
    let payment_offset : &EventPaymentOffset = CatBondsTestNoOffset::{ }
    let notional_risk : &NotionalRisk = DigitalNotionalRisk::new(
      payment_offset, 100.0,
    )
    let tolerance = 1.0e-6

    let bond1 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule,
      index,
      accrual_day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      issue_date=catbonds_test_date(2004, 11, 30),
    )
    @bonds.set_bond_pricing_engine(
      bond1,
      @bonds.DiscountingBondEngine::new(discount_curve=forwarding_curve),
    )
    @coupons.setCouponPricer(bond1.cashflows(), pricer)
    let cat_bond1 = catbonds_test_cat_bond(
      MonteCarloCatBondEngine::new(
        no_event_risk,
        discount_curve=forwarding_curve,
      ),
      notional_risk,
      forwarding_curve,
    )
    let cached_price1 = if @coupons.usingAtParCoupons() {
      99.874646
    } else {
      99.874645
    }
    let price1 = bond1.clean_price()
    let cat_price1 = catbonds_test_clean_price(cat_bond1)
    @testkit.assert_golden(price1, cached_price1, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(price1, cat_price1, atol=tolerance, rtol=0.0)

    let bond2 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule,
      index,
      accrual_day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      issue_date=catbonds_test_date(2004, 11, 30),
    )
    let bond_engine2 = @bonds.DiscountingBondEngine::new(discount_curve~)
    @bonds.set_bond_pricing_engine(bond2, bond_engine2)
    @coupons.setCouponPricer(bond2.cashflows(), pricer)
    let cat_engine2 = MonteCarloCatBondEngine::new(
      no_event_risk,
      discount_curve~,
    )
    let cat_bond2 = catbonds_test_cat_bond(
      cat_engine2, notional_risk, forwarding_curve,
    )
    let cached_price2 = 97.955904
    let price2 = bond2.clean_price()
    let cat_price2 = catbonds_test_clean_price(cat_bond2)
    @testkit.assert_golden(price2, cached_price2, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(price2, cat_price2, atol=tolerance, rtol=0.0)

    let spreads = [0.001, 0.0012, 0.0014, 0.0016]
    let bond3 : &@bonds.Bond = @bonds.FloatingRateBond::new(
      1,
      1000000.0,
      schedule,
      index,
      accrual_day_counter,
      payment_convention=@time.ModifiedFollowing,
      fixing_days=1,
      spreads~,
      issue_date=catbonds_test_date(2004, 11, 30),
    )
    @bonds.set_bond_pricing_engine(bond3, bond_engine2)
    @coupons.setCouponPricer(bond3.cashflows(), pricer)
    let cat_bond3 = catbonds_test_cat_bond(
      cat_engine2,
      notional_risk,
      forwarding_curve,
      spreads~,
    )
    let cached_price3 = if @coupons.usingAtParCoupons() {
      98.495459
    } else {
      98.495458
    }
    let price3 = bond3.clean_price()
    let cat_price3 = catbonds_test_clean_price(cat_bond3)
    @testkit.assert_golden(price3, cached_price3, atol=tolerance, rtol=0.0)
    @testkit.assert_golden(price3, cat_price3, atol=tolerance, rtol=0.0)
  })
}
