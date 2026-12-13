// Ported from QuantLib v1.44 test-suite/convertiblebonds.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2008, 2009 StatPro Italia srl
// Copyright (C) 2007 Ferdinando Ametrano

///|
test "convertiblebonds.cpp::testDividendsSpanningSettlementDate" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    risk_free.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
    let dividend_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    dividend_yield.link_to(Some(@yield.FlatForward::with_rate(today, 0.02, dc)))
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::new(today, @time.Calendar::new(), 0.15, dc),
      ),
    )
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(50.0),
      dividend_yield,
      risk_free,
      volatility,
    )
    let maturity = today.add_days(3650)
    let args = @bond.ConvertibleBondArguments::new()
    args.exercise = Some(@valuation.EuropeanExercise::new(maturity))
    args.conversion_ratio = 2.0
    args.cashflows = [@core.SimpleCashFlow::new(100.0, maturity)]
    args.issue_date = today
    args.settlement_date = today.add_days(3)
    args.settlement_days = 3
    args.redemption = 100.0
    let before_settlement = today.add_days(1)
    let after_settlement = args.settlement_date.add_period(
      @time.Period::new(1, @time.Years),
    )
    let future_amount = 10.0
    let dividends : @instruments.DividendSchedule = [
      @core.FixedDividend::new(1.0, before_settlement),
      @core.FixedDividend::new(future_amount, after_settlement),
    ]
    let convertible = @convertible.DiscretizedConvertible::new(
      args,
      process,
      dividends,
      @quotes.make_quote_handle(0.005),
    )
    let actual = convertible.dividend_values()
    assert_eq(actual.length(), 1)
    let expected = future_amount * risk_free.get().discount(after_settlement)
    assert_true((actual[0] - expected).abs() <= expected.abs() * 1.0e-14)
  })
}

///|
fn convertible_test_tree_factory(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@lattices.BinomialTree raise {
  let tree : &@lattices.BinomialTree = @lattices.CoxRossRubinstein::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
// Price the reference European option on the same CRR tree as the vanilla
// engine. The flat fixture already has the constant coefficients it extracts.
fn convertible_test_crr_call(
  process : @equity.GeneralizedBlackScholesProcess,
  maturity_date : @time.Date,
  steps : Int32,
  strike : Double,
) -> Double raise {
  let risk_free = process.risk_free_rate().get()
  let day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let maturity = day_counter.year_fraction(reference_date, maturity_date)
  let rate = @curvebase.InterestRate::rate(
    risk_free.zero_rate_date(
      maturity_date,
      day_counter,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ),
  )
  let tree = convertible_test_tree_factory(process, maturity, steps, strike)
  let lattice = @lattices.BlackScholesLattice::new(tree, rate, maturity, steps)
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, strike)
  let mut values = @linear_algebra.QlArray::new(steps + 1)
  for node in 0..<=steps {
    let spot = lattice.underlying(steps, node)
    values[node] = @valuation.Payoff::evaluate(payoff, spot)
  }
  for index = steps - 1; index >= 0; index = index - 1 {
    let previous_values = @linear_algebra.QlArray::new(index + 1)
    lattice.stepback(index, values, previous_values)
    values = previous_values
  }
  values[0]
}

///|
priv struct ConvertibleBondTestData {
  issue_date : @time.Date
  maturity_date : @time.Date
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  fixing_days : Int32
  risk_free : @observe.Handle[&@yield.YieldTermStructure]
  credit_spread : @observe.Handle[&@quotes.Quote]
  process : @equity.GeneralizedBlackScholesProcess
  face_amount : Double
  redemption : Double
  conversion_ratio : Double
}

///|
fn ConvertibleBondTestData::new(today : @time.Date) -> Self raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let initial_issue_date = calendar.advance(today, 2, @time.Days)
  let maturity_date = calendar.advance(initial_issue_date, 10, @time.Years)
  // Recover the issue date from maturity as in the backward-schedule fixture.
  let issue_date = calendar.advance(maturity_date, -10, @time.Years)
  let fixing_days = calendar.business_days_between(today, issue_date)
  let underlying = @quotes.make_quote_handle(50.0)
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  risk_free.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)),
  )
  let dividend_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  dividend_yield.link_to(
    Some(@yield.FlatForward::with_rate(today, 0.02, day_counter)),
  )
  let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let null_calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  volatility.link_to(
    Some(
      @equityfx.BlackConstantVol::new(today, null_calendar, 0.15, day_counter),
    ),
  )
  let merton = @equity.BlackScholesMertonProcess::new(
    underlying, dividend_yield, risk_free, volatility,
  )
  guard @equity.as_generalized_black_scholes_process(merton) is Some(process) else {
    fail("expected Black-Scholes Merton process")
  }
  let redemption = 100.0
  {
    issue_date,
    maturity_date,
    calendar,
    day_counter,
    fixing_days,
    risk_free,
    credit_spread: @quotes.make_quote_handle(0.005),
    process,
    face_amount: 100.0,
    redemption,
    conversion_ratio: redemption / @quotes.Quote::value(underlying.get()),
  }
}

///|
priv suberror ConvertibleTreeFactoryError {
  TreeRejected(Int32)
}

///|
test "convertible engine propagates a custom tree factory error" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let vars = ConvertibleBondTestData::new(today)
    let time_steps = 10
    let engine = @convertible.BinomialConvertibleEngine::new(
      vars.process,
      time_steps,
      vars.credit_spread,
      tree_factory=fn(_, _, steps, _) raise { raise TreeRejected(steps) },
    )
    let schedule = @schedules.Schedule::new(
      vars.issue_date,
      vars.maturity_date,
      @time.Period::from_frequency(@time.Once),
      vars.calendar,
      @time.Following,
      @time.Following,
      @time.Backward,
      false,
    )
    let convertible = @bond.ConvertibleZeroCouponBond::new(
      Some(@valuation.EuropeanExercise::new(vars.maturity_date)),
      vars.conversion_ratio,
      [],
      vars.issue_date,
      3,
      vars.day_counter,
      schedule,
      redemption=vars.redemption,
    )
    let arguments = @bond.ConvertibleBondEngine::core(engine).get_arguments()
    @bond.ConvertibleBond::setup_convertible_arguments(convertible, arguments)
    try engine.calculate() catch {
      TreeRejected(steps) => assert_eq(steps, time_steps)
      other => raise other
    } noraise {
      _ => fail("calculate should propagate the tree factory error")
    }
    @bond.set_convertible_bond_pricing_engine(convertible, engine)
    try @valuation.Instrument::npv(convertible) catch {
      TreeRejected(steps) => assert_eq(steps, time_steps)
      other => raise other
    } noraise {
      _ => fail("NPV should propagate the tree factory error")
    }
  })
}

///|
test "convertiblebonds.cpp::testOption" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let vars = ConvertibleBondTestData::new(today)
    let time_steps = 2001
    let engine = @convertible.BinomialConvertibleEngine::new(
      vars.process,
      time_steps,
      vars.credit_spread,
      tree_factory=convertible_test_tree_factory,
    )
    vars.credit_spread.link_to(Some(@quotes.SimpleQuote::new(Some(0.0))))
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      vars.maturity_date,
    )
    let strike = vars.redemption / vars.conversion_ratio
    let schedule = @schedules.Schedule::new(
      vars.issue_date,
      vars.maturity_date,
      @time.Period::from_frequency(@time.Once),
      vars.calendar,
      @time.Following,
      @time.Following,
      @time.Backward,
      false,
    )
    let convertible = @bond.ConvertibleZeroCouponBond::new(
      Some(exercise),
      vars.conversion_ratio,
      [],
      vars.issue_date,
      0,
      vars.day_counter,
      schedule,
      redemption=vars.redemption,
    )
    @bond.set_convertible_bond_pricing_engine(convertible, engine)
    let option_value = convertible_test_crr_call(
      vars.process,
      vars.maturity_date,
      time_steps,
      strike,
    )
    let face_scale = vars.face_amount / 100.0
    let expected = face_scale *
      (
        vars.redemption * vars.risk_free.get().discount(vars.maturity_date) +
        vars.conversion_ratio * option_value
      )
    let actual = @valuation.Instrument::npv(convertible)
    @testkit.assert_golden(actual, expected, atol=5.0e-2 * face_scale, rtol=0.0)
  })
}

///|
test "convertiblebonds.cpp::testBond" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 1, 15)
    @observe.Settings::set(evaluation_date=Some(today))
    let vars = ConvertibleBondTestData::new(today)
    let {
      issue_date,
      maturity_date,
      day_counter,
      calendar,
      fixing_days,
      redemption,
      face_amount,
      ..
    } = vars
    let settlement_days = 3
    let face_scale = face_amount / 100.0
    let annual_schedule = @schedules.Schedule::new(
      issue_date,
      maturity_date,
      @time.Period::from_frequency(@time.Annual),
      calendar,
      @time.Following,
      @time.Following,
      @time.Backward,
      false,
    )
    let zero_schedule = @schedules.Schedule::new(
      issue_date,
      maturity_date,
      @time.Period::from_frequency(@time.Once),
      calendar,
      @time.Following,
      @time.Following,
      @time.Backward,
      false,
    )
    let discount_curve = @yield.ForwardSpreadedTermStructure::new(
      vars.risk_free,
      vars.credit_spread,
    )
    let discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount_handle.link_to(Some(discount_curve))
    let engine = @convertible.BinomialConvertibleEngine::new(
      vars.process,
      1001,
      vars.credit_spread,
      tree_factory=convertible_test_tree_factory,
    )
    let bond_engine = @bonds.DiscountingBondEngine::new(
      discount_curve=discount_handle,
    )
    let conversion_ratio = 1.0e-16
    let european_exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      maturity_date,
    )
    let american_exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
      issue_date, maturity_date,
    )

    let european_zero = @bond.ConvertibleZeroCouponBond::new(
      Some(european_exercise),
      conversion_ratio,
      [],
      issue_date,
      settlement_days,
      day_counter,
      zero_schedule,
      redemption~,
    )
    let american_zero = @bond.ConvertibleZeroCouponBond::new(
      Some(american_exercise),
      conversion_ratio,
      [],
      issue_date,
      settlement_days,
      day_counter,
      zero_schedule,
      redemption~,
    )
    @bond.set_convertible_bond_pricing_engine(european_zero, engine)
    @bond.set_convertible_bond_pricing_engine(american_zero, engine)
    let zero : &@bonds.Bond = @bonds.ZeroCouponBond::new(
      settlement_days,
      calendar,
      100.0,
      maturity_date,
      payment_convention=@time.Following,
      redemption~,
      issue_date~,
    )
    @bonds.set_bond_pricing_engine(zero, bond_engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(european_zero),
      zero.settlement_value(),
      atol=1.0e-2 * face_scale,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(american_zero),
      zero.settlement_value(),
      atol=1.0e-2 * face_scale,
      rtol=0.0,
    )

    let coupons = [0.05]
    let european_fixed = @bond.ConvertibleFixedCouponBond::new(
      Some(european_exercise),
      conversion_ratio,
      [],
      issue_date,
      settlement_days,
      coupons,
      day_counter,
      annual_schedule,
      redemption~,
    )
    let american_fixed = @bond.ConvertibleFixedCouponBond::new(
      Some(american_exercise),
      conversion_ratio,
      [],
      issue_date,
      settlement_days,
      coupons,
      day_counter,
      annual_schedule,
      redemption~,
    )
    @bond.set_convertible_bond_pricing_engine(european_fixed, engine)
    @bond.set_convertible_bond_pricing_engine(american_fixed, engine)
    let fixed : &@bonds.Bond = @bonds.FixedRateBond::new(
      settlement_days,
      face_amount,
      annual_schedule,
      coupons,
      day_counter,
      payment_convention=@time.Following,
      redemption~,
      issue_date~,
    )
    @bonds.set_bond_pricing_engine(fixed, bond_engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(european_fixed),
      fixed.settlement_value(),
      atol=2.0e-2 * face_scale,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(american_fixed),
      fixed.settlement_value(),
      atol=2.0e-2 * face_scale,
      rtol=0.0,
    )

    let index = @ibor.Euribor1Y::new(forwarding=discount_handle).as_ibor_index()
    let spreads = []
    let european_float = @bond.ConvertibleFloatingRateBond::new(
      Some(european_exercise),
      conversion_ratio,
      [],
      issue_date,
      settlement_days,
      index,
      fixing_days,
      spreads,
      day_counter,
      annual_schedule,
      redemption~,
    )
    let american_float = @bond.ConvertibleFloatingRateBond::new(
      Some(american_exercise),
      conversion_ratio,
      [],
      issue_date,
      settlement_days,
      index,
      fixing_days,
      spreads,
      day_counter,
      annual_schedule,
      redemption~,
    )
    @bond.set_convertible_bond_pricing_engine(european_float, engine)
    @bond.set_convertible_bond_pricing_engine(american_float, engine)
    let floating : &@bonds.Bond = @bonds.FloatingRateBond::new(
      settlement_days,
      face_amount,
      annual_schedule,
      index,
      day_counter,
      payment_convention=@time.Following,
      fixing_days~,
      gearings=[1.0],
      spreads~,
      redemption~,
      issue_date~,
    )
    @bonds.set_bond_pricing_engine(floating, bond_engine)
    let pricer = @coupons_swaps.BlackIborCouponPricer::new()
    @coupons_swaps.setCouponPricer(floating.cashflows(), pricer)
    @testkit.assert_golden(
      @valuation.Instrument::npv(european_float),
      floating.settlement_value(),
      atol=2.0e-2 * face_scale,
      rtol=0.0,
    )
    @testkit.assert_golden(
      @valuation.Instrument::npv(american_float),
      floating.settlement_value(),
      atol=2.0e-2 * face_scale,
      rtol=0.0,
    )
  })
}

///|
test "convertiblebonds.cpp::testRegression" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2008, 12, 23)
    let tomorrow = today.add_days(1)
    @observe.Settings::set(evaluation_date=Some(tomorrow))
    let maturity_date = @time.Date::new(2013, 8, 1)
    let issue_date = @time.Date::new(2008, 7, 23)
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(market=@calendars.GovernmentBond),
      ),
    )
    let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
    let forward_dates = [
      @time.Date::new(2008, 12, 29),
      @time.Date::new(2009, 1, 5),
      @time.Date::new(2009, 1, 29),
      @time.Date::new(2009, 2, 27),
      @time.Date::new(2009, 3, 30),
      @time.Date::new(2009, 6, 29),
      @time.Date::new(2009, 12, 29),
      @time.Date::new(2010, 12, 29),
      @time.Date::new(2011, 12, 29),
      @time.Date::new(2012, 12, 31),
      @time.Date::new(2013, 12, 30),
      @time.Date::new(2014, 12, 29),
      @time.Date::new(2015, 12, 29),
      @time.Date::new(2016, 12, 29),
      @time.Date::new(2017, 12, 29),
      @time.Date::new(2018, 12, 31),
      @time.Date::new(2019, 12, 30),
      @time.Date::new(2020, 12, 29),
      @time.Date::new(2021, 12, 29),
      @time.Date::new(2022, 12, 29),
      @time.Date::new(2023, 12, 29),
      @time.Date::new(2028, 12, 29),
      @time.Date::new(2033, 12, 29),
      @time.Date::new(2038, 12, 29),
      @time.Date::new(2199, 12, 31),
    ]
    let forward_rates = [
      0.0025999342800, 0.0025999342800, 0.0053123275500, 0.0197049598721, 0.0220524845296,
      0.0217076395643, 0.0230349627478, 0.0087631647476, 0.0219084299499, 0.0244798766219,
      0.0267885498456, 0.0266922867562, 0.0271052126386, 0.0268829891648, 0.0264594744498,
      0.0273450367424, 0.0294852614749, 0.0285556119719, 0.0305557764659, 0.0292244738422,
      0.0263917004194, 0.0239626970243, 0.0216417108090, 0.0228343838422, 0.0228343838422,
    ]
    let risk_free_curve = @yield.InterpolatedForwardCurve::new(
      forward_dates,
      forward_rates,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    risk_free.link_to(Some(risk_free_curve))
    let volatility : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::new(
          tomorrow,
          @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
          21.685235548092248,
          day_counter,
        ),
      ),
    )
    let black = @equity.BlackProcess::new(
      @quotes.make_quote_handle(2.9084382818797443),
      risk_free,
      volatility,
    )
    guard @equity.as_generalized_black_scholes_process(black) is Some(process) else {
      fail("expected Black process")
    }
    let spread = @quotes.make_quote_handle(0.11498700678012874)
    let engine = @convertible.BinomialConvertibleEngine::new(
      process,
      600,
      spread,
      tree_factory=convertible_test_tree_factory,
    )
    let schedule = @schedules.Schedule::new(
      issue_date,
      maturity_date,
      @time.Period::new(6, @time.Months),
      calendar,
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
    )
    let coupons = Array::make(schedule.size() - 1, 0.05)
    let convertible = @bond.ConvertibleFixedCouponBond::new(
      Some(@valuation.EuropeanExercise::new(maturity_date)),
      100.0 / 20.3175,
      [],
      issue_date,
      3,
      coupons,
      day_counter,
      schedule,
      redemption=100.0,
    )
    @bond.set_convertible_bond_pricing_engine(convertible, engine)
    try @valuation.Instrument::npv(convertible) catch {
      @base.QlError::Postcondition(message) =>
        assert_eq(message, "floating-point overflow on tree grid")
      other => raise other
    } noraise {
      value => fail("INF result was not detected: \{value} returned")
    }
  })
}
