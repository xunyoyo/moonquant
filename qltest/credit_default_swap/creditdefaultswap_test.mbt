// Ported from QuantLib v1.44 test-suite/creditdefaultswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
struct HazardNpvFunction {
  today : @time.Date
  trade_date : @time.Date
  maturity : @time.Date
  spread : Double
  coupon : Double
  schedule : @schedules.Schedule?
  nominal : Double
  recovery : Double
  discount : &@yield.YieldTermStructure
  target : Double
  isda : Bool
}

///|
fn HazardNpvFunction::hazard_trade(
  self : HazardNpvFunction,
  hazard : Double,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let probability_curve = @credit_term.FlatHazardRate::with_reference_date(
    self.today,
    @quotes.QuoteHandleInput::Value(hazard),
    dc,
  )
  let probability : @observe.Handle[
    &@credit_term.DefaultProbabilityTermStructure,
  ] = @observe.Handle::new(@observe.Observable::node)
  probability.link_to(Some(probability_curve))
  let discount : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount.link_to(Some(self.discount))
  match self.schedule {
    Some(schedule) => {
      let trade = @credit_inst.CreditDefaultSwap::new(
        @base.Seller,
        self.nominal,
        if self.isda {
          self.spread
        } else {
          self.coupon
        },
        schedule,
        @time.ModifiedFollowing,
        @daycounters.Actual360::new().to_day_counter(),
        settles_accrual=true,
        pays_at_default_time=true,
      )
      trade.set_pricing_engine(
        @credit_engines.MidPointCdsEngine::new(
          probability,
          self.recovery,
          discount,
        ),
      )
      trade
    }
    None => {
      let builder = @builders.MakeCreditDefaultSwap::new_with_term_date(
          self.maturity,
          if self.isda {
            self.spread
          } else {
            self.coupon
          },
        )
        .with_nominal(self.nominal)
        .with_trade_date(self.trade_date)
        .with_protection_start(self.trade_date)
      if self.isda {
        builder
        .with_pricing_engine(
          Some(
            @credit_engines.IsdaCdsEngine::new(
              probability,
              self.recovery,
              discount,
            ),
          ),
        )
        .build()
      } else {
        builder
        .with_pricing_engine(
          Some(
            @credit_engines.MidPointCdsEngine::new(
              probability,
              self.recovery,
              discount,
            ),
          ),
        )
        .build()
      }
    }
  }
}

///|
impl @solvers1d.SolverFunction for HazardNpvFunction with fn value(self, hazard) raise {
  let trade = HazardNpvFunction::hazard_trade(self, hazard)
  @valuation.Instrument::npv(trade) - self.target
}

///|
impl @solvers1d.SolverFunction for HazardNpvFunction with fn derivative(_, _) {
  None
}

///|
fn solve_hazard(
  today : @time.Date,
  trade_date : @time.Date,
  maturity : @time.Date,
  spread : Double,
  nominal : Double,
  recovery : Double,
  discount : &@yield.YieldTermStructure,
  isda : Bool,
  target : Double,
  schedule? : @schedules.Schedule,
  coupon? : Double,
) -> Double raise {
  let function : &@solvers1d.SolverFunction = HazardNpvFunction::{
    today,
    trade_date,
    maturity,
    spread,
    coupon: coupon.unwrap_or(0.01),
    schedule,
    nominal,
    recovery,
    discount,
    target,
    isda,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_lower_bound(0.0)
  solver.set_upper_bound(2.0)
  solver.solve_with_bracket(function, 1.0e-10, 0.03, 0.0, 2.0)
}

///|
fn flat_probability(
  today : @time.Date,
  hazard : Double,
) -> @observe.Handle[&@credit_term.DefaultProbabilityTermStructure] raise @base.QlError {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @credit_term.FlatHazardRate::with_reference_date(
    today,
    @quotes.QuoteHandleInput::Value(hazard),
    dc,
  )
  let handle : @observe.Handle[&@credit_term.DefaultProbabilityTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn market_discount_curve(
  today : @time.Date,
  euro : Bool,
) -> &@yield.YieldTermStructure raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.WeekendsOnly::new()),
  )
  let actual360 = @daycounters.Actual360::new().to_day_counter()
  let instruments : Array[&@termstructures.BootstrapHelper] = []
  let deposit_tenors = if euro {
    [(1, -0.0056), (3, -0.005440), (6, -0.005190), (12, -0.004930)]
  } else {
    [
      (1, 0.003081),
      (2, 0.005525),
      (3, 0.007163),
      (6, 0.012413),
      (9, 0.014),
      (12, 0.015488),
    ]
  }
  for (months, quote) in deposit_tenors {
    instruments.push(
      @helpers.DepositRateHelper::new(
        @quotes.Value(quote),
        @time.Period::new(months, @time.Months),
        2,
        calendar,
        @time.ModifiedFollowing,
        false,
        actual360,
      ),
    )
  }
  let ibor = @indexes.IborIndex::new(
    if euro {
      "IsdaEuribor"
    } else {
      "IsdaIbor"
    },
    @time.Period::new(if euro { 6 } else { 3 }, @time.Months),
    2,
    if euro {
      @currencies.eur_currency()
    } else {
      @currencies.usd_currency()
    },
    calendar,
    @time.ModifiedFollowing,
    false,
    actual360,
  )
  let swap_tenors = if euro {
    [
      (2, -0.004820),
      (3, -0.004420),
      (4, -0.003990),
      (5, -0.003520),
      (6, -0.002970),
      (7, -0.002370),
      (8, -0.001760),
      (9, -0.001140),
      (10, -0.000540),
      (12, 0.000570),
      (15, 0.001880),
      (20, 0.002940),
      (30, 0.002820),
    ]
  } else {
    [
      (2, 0.011907),
      (3, 0.01699),
      (4, 0.021198),
      (5, 0.02444),
      (6, 0.026937),
      (7, 0.028967),
      (8, 0.030504),
      (9, 0.031719),
      (10, 0.03279),
      (12, 0.034535),
      (15, 0.036217),
      (20, 0.036981),
      (25, 0.037246),
      (30, 0.037605),
    ]
  }
  for (years, quote) in swap_tenors {
    instruments.push(
      @helpers.SwapRateHelper::with_index(
        @quotes.Value(quote),
        @time.Period::new(years, @time.Years),
        calendar,
        if euro {
          @time.Annual
        } else {
          @time.Semiannual
        },
        @time.ModifiedFollowing,
        @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
        ibor,
      ),
    )
  }
  @piecewise.PiecewiseYieldCurve::new_with_settlement_days(
    0,
    calendar,
    instruments,
    @daycounters.Actual365Fixed::new().to_day_counter(),
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
}

///|
fn conventional_trade(
  today : @time.Date,
  trade_date : @time.Date,
  maturity : @time.Date,
  coupon : Double,
  nominal : Double,
  recovery : Double,
  discount : &@yield.YieldTermStructure,
  hazard : Double,
  side~ : @base.Side = @base.Buyer,
  upfront~ : Double = 0.0,
) -> @credit_inst.CreditDefaultSwap raise @base.QlError {
  let probability = flat_probability(today, hazard)
  let discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  discount_handle.link_to(Some(discount))
  let engine : &@credit_inst.CreditDefaultSwapEngine = @credit_engines.IsdaCdsEngine::new(
    probability, recovery, discount_handle,
  )
  @builders.MakeCreditDefaultSwap::new_with_term_date(maturity, coupon)
  .with_nominal(nominal)
  .with_side(side)
  .with_upfront_rate(upfront)
  .with_trade_date(trade_date)
  .with_protection_start(trade_date)
  .with_pricing_engine(Some(engine))
  .build()
}

///|
test "creditdefaultswap.cpp::testImpliedHazardRate" {
  @observe.with_saved_settings(fn() raise {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let today = calendar.adjust(@time.Date::todays_date())
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let interpolator = @interpolations.InterpolationFactory::without_update_flag(
      (x, y) => @interpolations.BackwardFlat::interpolate(x, y),
      kind=@interpolations.InterpolationKind::BackwardFlatKind,
    )
    let segmented = @credit_term.InterpolatedHazardRateCurve::new(
      [
        today,
        today.add_period(@time.Period::new(5, @time.Years)),
        today.add_period(@time.Period::new(10, @time.Years)),
      ],
      [0.30, 0.30, 0.40],
      dc,
      interpolator~,
    )
    let discount = @yield.FlatForward::with_rate(
      today,
      0.03,
      @daycounters.Actual360::new().to_day_counter(),
    )
    let probability : @observe.Handle[
      &@credit_term.DefaultProbabilityTermStructure,
    ] = @observe.Handle::new(@observe.Observable::node)
    probability.link_to(Some(segmented))
    let discount_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    discount_handle.link_to(Some(discount))
    let issue_date = calendar.advance(today, -6, @time.Months)
    let mut previous = 0.0
    for n in 6..<11 {
      let maturity = calendar.advance(issue_date, n, @time.Years)
      let schedule = @schedules.Schedule::new(
        issue_date,
        maturity,
        @time.Period::new(6, @time.Months),
        calendar,
        @time.ModifiedFollowing,
        @time.ModifiedFollowing,
        @time.Forward,
        false,
      )
      let source_trade = @credit_inst.CreditDefaultSwap::new(
        @base.Seller,
        10_000.0,
        0.012,
        schedule,
        @time.ModifiedFollowing,
        @daycounters.Actual360::new().to_day_counter(),
        settles_accrual=true,
        pays_at_default_time=true,
      )
      source_trade.set_pricing_engine(
        @credit_engines.MidPointCdsEngine::new(
          probability, 0.4, discount_handle,
        ),
      )
      let target = @valuation.Instrument::npv(source_trade)
      let hazard = solve_hazard(
        today,
        issue_date,
        maturity,
        0.012,
        10_000.0,
        0.4,
        discount,
        false,
        target,
        schedule~,
        coupon=0.012,
      )
      assert_true(hazard >= 0.30 && hazard <= 0.40)
      if n > 6 {
        assert_true(hazard >= previous)
      }
      previous = hazard
      let flat = flat_probability(today, hazard)
      let reproduced = @credit_inst.CreditDefaultSwap::new(
        @base.Seller,
        10_000.0,
        0.012,
        schedule,
        @time.ModifiedFollowing,
        @daycounters.Actual360::new().to_day_counter(),
        settles_accrual=true,
        pays_at_default_time=true,
      )
      reproduced.set_pricing_engine(
        @credit_engines.MidPointCdsEngine::new(flat, 0.4, discount_handle),
      )
      assert_true(
        (@valuation.Instrument::npv(reproduced) - target).abs() <= 1.0,
      )
    }
  })
}

///|
test "creditdefaultswap.cpp::testIsdaEngine" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2009, 5, 21)
    @observe.Settings::set(evaluation_date=Some(today))
    let discount = market_discount_curve(today, false)
    let terms = [
      @time.Date::new(2010, 6, 20),
      @time.Date::new(2011, 6, 20),
      @time.Date::new(2012, 6, 20),
      @time.Date::new(2016, 6, 20),
      @time.Date::new(2019, 6, 20),
    ]
    let markit = [
      -97798.29358, -97776.11889, 914971.5977, 894985.6298, -186921.3594, -186839.8148,
      1646623.672, 1579803.626, -274298.9203, -274122.4725, 2279730.93, 2147972.527,
      -592420.2297, -591571.2294, 3993550.206, 3545843.418, -797501.1422, -795915.9787,
      4702034.688, 4042340.999,
    ]
    let mut i = 0
    for maturity in terms {
      for spread in [0.001, 0.1] {
        for recovery in [0.2, 0.4] {
          let hazard = solve_hazard(
            today, today, maturity, spread, 10_000_000.0, recovery, discount, true,
            0.0,
          )
          let trade = conventional_trade(
            today, today, maturity, 0.01, 10_000_000.0, recovery, discount, hazard,
          )
          let amount = trade.notional() * trade.fairUpfront()
          assert_true(
            (amount - markit[i]).abs() <= markit[i].abs() * 1.0e-3 * 1.0e-2,
          )
          let buyer = conventional_trade(
            today,
            today,
            maturity,
            0.01,
            10_000_000.0,
            recovery,
            discount,
            hazard,
            side=@base.Buyer,
            upfront=trade.fairUpfront(),
          )
          let seller = conventional_trade(
            today,
            today,
            maturity,
            0.01,
            10_000_000.0,
            recovery,
            discount,
            hazard,
            side=@base.Seller,
            upfront=trade.fairUpfront(),
          )
          assert_true(@valuation.Instrument::npv(buyer).abs() <= 1.0e-3)
          assert_true(@valuation.Instrument::npv(seller).abs() <= 1.0e-3)
          i += 1
        }
      }
    }
  })
}

///|
test "creditdefaultswap.cpp::testIsdaCalculatorReconcileSingleQuote" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2021, 7, 26)
    @observe.Settings::set(evaluation_date=Some(today))
    let discount = market_discount_curve(today, true)
    let maturity = @time.Date::new(2026, 6, 20)
    let hazard = solve_hazard(
      today, today, maturity, 0.006713, 1.0e6, 0.4, discount, true, 0.0,
    )
    let trade = conventional_trade(
      today, today, maturity, 0.01, 1.0e6, 0.4, discount, hazard,
    )
    let npv = @valuation.Instrument::npv(trade)
    let markit = -16070.7
    let calculated_upfront = trade.notional() * trade.fairUpfront()
    let expected_settlement_date = @time.Calendar::new(
      implementation=Some(@calendars.WeekendsOnly::new()),
    ).advance(today, 3, @time.Days)
    let settlement_date = trade.upfrontPayment().date()
    assert_eq(settlement_date, expected_settlement_date)
    let settlement_discount = @yield.YieldTermStructure::discount(
      discount,
      settlement_date,
      extrapolate=true,
    )
    let expected_upfront = markit / settlement_discount
    let derived_accrual = (npv - trade.defaultLegNPV() - trade.couponLegNPV()) *
      (1.0 / settlement_discount)
    assert_true((npv - markit).abs() <= markit.abs() * 1.0e-3 * 1.0e-2)
    assert_true(
      (calculated_upfront - expected_upfront).abs() <=
      expected_upfront.abs() * 1.0e-3 * 1.0e-2,
    )
    assert_true((derived_accrual - 1000.0).abs() <= 1000.0 * 1.0e-3 * 1.0e-2)
    assert_true(
      (trade.accrualRebate().unwrap().amount() - 1000.0).abs() <=
      1000.0 * 1.0e-3 * 1.0e-2,
    )
    assert_eq(trade.accrualRebate().unwrap().date(), settlement_date)
  })
}

///|
test "creditdefaultswap.cpp::testIsdaCalculatorReconcileSingleWithIssueDateInThePast" {
  @observe.with_saved_settings(fn() raise {
    let value_date = @time.Date::new(2021, 7, 26)
    let issue_date = @time.Date::new(2019, 7, 20)
    @observe.Settings::set(evaluation_date=Some(value_date))
    let discount = market_discount_curve(value_date, true)
    let maturity = @time.Date::new(2026, 6, 20)
    let hazard = solve_hazard(
      value_date, value_date, maturity, 0.006713, 1.0e6, 0.4, discount, true, 0.0,
    )
    let trade = conventional_trade(
      value_date, issue_date, maturity, 0.01, 1.0e6, 0.4, discount, hazard,
    )
    let npv = @valuation.Instrument::npv(trade)
    assert_true((npv + 17070.77).abs() <= 17070.77 * 1.0e-3 * 1.0e-2)
    assert_true(
      (npv - trade.defaultLegNPV() - trade.couponLegNPV()).abs() <= 1.0e-3,
    )
    assert_eq(trade.cashSettlementDays(), 3)
    assert_eq(trade.tradeDate(), issue_date)
    assert_eq(trade.protectionStartDate(), issue_date)
    assert_true(trade.accrualRebateNPV().abs() <= 1.0e-3)
  })
}

///|
test "creditdefaultswap.cpp::testDefaultConventions" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 3, 6)
    @observe.Settings::set(evaluation_date=Some(today))
    let cds = @builders.MakeCreditDefaultSwap::new(
      @time.Period::new(5, @time.Years),
      0.01,
    ).build()
    assert_eq(cds.runningSpread(), 0.01)
    assert_eq(cds.notional(), 1.0)
    assert_true(cds.upfront().is_some())
    assert_eq(cds.upfront().unwrap(), 0.0)
    assert_eq(cds.tradeDate(), today)
    assert_eq(cds.cashSettlementDays(), 3)
    assert_eq(cds.upfrontPayment().date(), today.add_days(5))
    assert_eq(cds.protectionStartDate(), today)
    assert_eq(
      cds.protectionEndDate(),
      @credit_inst.cdsMaturity(
        today,
        @time.Period::new(5, @time.Years),
        @time.CDS,
      ),
    )
    assert_eq(cds.coupons().length(), 21)
    assert_true(cds.settlesAccrual())
    assert_true(cds.paysAtDefaultTime())
    assert_true(cds.rebatesAccrual())
    let first = @core.CashFlow::as_coupon(cds.coupons()[0]).unwrap()
    let last = @core.CashFlow::as_coupon(
      cds.coupons()[cds.coupons().length() - 1],
    ).unwrap()
    assert_eq(
      @time.DayCounter::name(@core.Coupon::day_counter(first)),
      "Actual/360",
    )
    assert_eq(
      @time.DayCounter::name(@core.Coupon::day_counter(last)),
      "Actual/360 (inc)",
    )

    let term = @credit_inst.cdsMaturity(
      today,
      @time.Period::new(3, @time.Years),
      @time.CDS2015,
    )
    let cds2015 = @builders.MakeCreditDefaultSwap::new_with_term_date(
        term, 0.01,
      )
      .with_date_generation_rule(@time.CDS2015)
      .build()
    assert_eq(cds2015.protectionEndDate(), term)
    let schedule = @schedules.Schedule::new(
      today.add_days(-4),
      @credit_inst.cdsMaturity(
        today.add_days(-4),
        @time.Period::new(10, @time.Years),
        @time.CDS2015,
      ),
      @time.Period::new(3, @time.Months),
      @time.Calendar::new(implementation=Some(@calendars.WeekendsOnly::new())),
      @time.Following,
      @time.Unadjusted,
      @time.CDS2015,
      false,
    )
    let by_schedule = @builders.MakeCreditDefaultSwap::new_with_schedule(
      schedule, 0.01,
    ).build()
    assert_eq(by_schedule.protectionStartDate(), schedule.front())
    assert_eq(by_schedule.protectionEndDate(), schedule.back())

    let overridden = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_nominal(10000.0)
      .with_upfront_rate(0.02)
      .build()
    assert_eq(overridden.notional(), 10000.0)
    assert_eq(
      @core.Coupon::nominal(
        @core.CashFlow::as_coupon(overridden.coupons()[0]).unwrap(),
      ),
      10000.0,
    )
    assert_true(overridden.upfront().is_some())
    assert_eq(overridden.upfront().unwrap(), 0.02)
    assert_eq(overridden.upfrontPayment().amount(), 200.0)
    assert_eq(overridden.cashSettlementDays(), 3)
    let settled_two = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_cash_settlement_days(2U)
      .build()
    assert_eq(settled_two.cashSettlementDays(), 2)
    assert_eq(settled_two.upfrontPayment().date(), today.add_days(4))
    let explicit_upfront = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_cash_settlement_days(2U)
      .with_upfront_date(today.add_days(7))
      .build()
    assert_eq(explicit_upfront.cashSettlementDays(), 2)
    assert_eq(explicit_upfront.upfrontPayment().date(), today.add_days(7))
    let start = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_protection_start(today.add_days(2))
      .build()
    assert_eq(start.protectionStartDate(), today.add_days(2))
    let semi = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_coupon_tenor(@time.Period::new(6, @time.Months))
      .build()
    assert_eq(semi.coupons().length(), 11)
    let trade = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_trade_date(today.add_days(3))
      .build()
    assert_eq(trade.tradeDate(), today.add_days(3))
    assert_eq(trade.cashSettlementDays(), 3)
    assert_eq(trade.upfrontPayment().date(), today.add_days(6))
    assert_eq(trade.protectionStartDate(), today.add_days(3))
    assert_eq(
      @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .settle_accrual(value=false)
      .build()
      .settlesAccrual(),
      false,
    )
    assert_eq(
      @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .pay_at_default_time(value=false)
      .build()
      .paysAtDefaultTime(),
      false,
    )
    assert_eq(
      @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .rebate_accrual(value=false)
      .build()
      .rebatesAccrual(),
      false,
    )
    let custom_dc = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_day_counter(@daycounters.Actual365Fixed::new().to_day_counter())
      .build()
    assert_eq(
      @time.DayCounter::name(
        @core.Coupon::day_counter(
          @core.CashFlow::as_coupon(custom_dc.coupons()[0]).unwrap(),
        ),
      ),
      "Actual/365 (Fixed)",
    )
    assert_eq(
      @time.DayCounter::name(
        @core.Coupon::day_counter(
          @core.CashFlow::as_coupon(
            custom_dc.coupons()[custom_dc.coupons().length() - 1],
          ).unwrap(),
        ),
      ),
      "Actual/360 (inc)",
    )
    let custom_last = @builders.MakeCreditDefaultSwap::new(
        @time.Period::new(5, @time.Years),
        0.01,
      )
      .with_last_period_day_counter(
        @daycounters.Actual365Fixed::new().to_day_counter(),
      )
      .build()
    assert_eq(
      @time.DayCounter::name(
        @core.Coupon::day_counter(
          @core.CashFlow::as_coupon(custom_last.coupons()[0]).unwrap(),
        ),
      ),
      "Actual/360",
    )
    assert_eq(
      @time.DayCounter::name(
        @core.Coupon::day_counter(
          @core.CashFlow::as_coupon(
            custom_last.coupons()[custom_last.coupons().length() - 1],
          ).unwrap(),
        ),
      ),
      "Actual/365 (Fixed)",
    )
  })
}
