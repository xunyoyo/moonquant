// Ported from QuantLib v1.44 test-suite/mtmcrosscurrencybasisswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
fn mtm_today(
  year : Int32,
  month : Int32,
  day : Int32,
) -> @time.Date raise @base.QlError {
  let date = @time.Date::new(year, month, day)
  @observe.Settings::set(evaluation_date=Some(date))
  date
}

///|
fn mtm_target() -> @time.Calendar {
  @time.Calendar::new(implementation=Some(@calendars.TARGET::new()))
}

///|
fn mtm_joint_calendar() -> @time.Calendar {
  let us = @time.Calendar::new(
    implementation=Some(
      @calendars.UnitedStates::new(
        market=@calendars.UnitedStatesMarket::Settlement,
      ),
    ),
  )
  @time.Calendar::new(
    implementation=Some(
      @calendars.JointCalendar::from_two(
        mtm_target(),
        us,
        rule=@calendars.JoinHolidays,
      ),
    ),
  )
}

///|
fn mtm_months(count : Int32) -> @time.Period {
  @time.Period::new(count, @time.Months)
}

///|
fn mtm_years(count : Int32) -> @time.Period {
  @time.Period::new(count, @time.Years)
}

///|
fn mtm_flat(
  today : @time.Date,
  rate : Double,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    rate,
    @daycounters.Actual360::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  handle
}

///|
fn mtm_discount(
  curve : @observe.Handle[&@yield.YieldTermStructure],
  date : @time.Date,
) -> Double raise @base.QlError {
  @yield.YieldTermStructure::discount(curve.get(), date)
}

///|
fn mtm_usd_index(
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  @ibor.USDLibor::new(mtm_months(3), forwarding=curve).as_ibor_index()
}

///|
fn mtm_eur_index(
  curve : @observe.Handle[&@yield.YieldTermStructure],
) -> @indexes.IborIndex raise @base.QlError {
  @ibor.Euribor::new(mtm_months(3), forwarding=curve).as_ibor_index()
}

///|
fn mtm_schedule(
  start : @time.Date,
  end : @time.Date,
  convention : @time.BusinessDayConvention,
  rule : @time.DateGeneration,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.Schedule::new(
    start,
    end,
    mtm_months(3),
    mtm_target(),
    convention,
    convention,
    rule,
    false,
  )
}

///|
fn mtm_quote_handle(
  quote : @quotes.SimpleQuote,
) -> @observe.Handle[&@quotes.Quote] raise @base.QlError {
  let handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(quote))
  handle
}

///|
fn mtm_usd_eur_swap(
  schedule : @schedules.Schedule,
  usd : @indexes.IborIndex,
  eur : @indexes.IborIndex,
  usd_nominal : Double,
  spot : Double,
  eur_spread : Double,
  reset_usd~ : Bool = false,
) -> @fx.MtMCrossCurrencyBasisSwap raise @base.QlError {
  @fx.MtMCrossCurrencyBasisSwap::new(
    @fx.PayFxBaseCurrency,
    usd_nominal,
    @currencies.usd_currency(),
    schedule,
    usd,
    0.0,
    1.0,
    usd_nominal / spot,
    @currencies.eur_currency(),
    schedule,
    eur,
    eur_spread,
    1.0,
    reset_usd,
  )
}

///|
fn mtm_usd_engine(
  usd_curve : @observe.Handle[&@yield.YieldTermStructure],
  eur_curve : @observe.Handle[&@yield.YieldTermStructure],
  spot : @observe.Handle[&@quotes.Quote],
  npv_date~ : @time.Date = @base.null(),
  spot_fx_settle_date~ : @time.Date = @base.null(),
) -> @fx.DiscountingMtMCrossCurrencyBasisSwapEngine raise @base.QlError {
  @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
    @currencies.usd_currency(),
    usd_curve,
    @currencies.eur_currency(),
    eur_curve,
    spot,
    npv_date~,
    spot_fx_settle_date~,
  )
}

///|
fn mtm_first_coupon(
  swap : @fx.MtMCrossCurrencyBasisSwap,
) -> @fx.FxResetCoupon raise {
  for flow in swap.resettingLeg() {
    if @fx.as_fx_reset_coupon(flow) is Some(coupon) {
      return coupon
    }
  }
  fail("missing FX reset coupon")
}

///|
test "mtmcrosscurrencybasisswap.cpp::testFairFxQuoteSpreadRepricesToZero" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let usd = mtm_usd_index(usd_curve)
    let eur = mtm_eur_index(eur_curve)
    let start = mtm_target().advance(today, 2, @time.Days)
    let schedule = mtm_schedule(
      start,
      start.add_period(mtm_years(5)),
      @time.ModifiedFollowing,
      @time.Backward,
    )
    let spot = 1.10
    let engine = mtm_usd_engine(
      usd_curve,
      eur_curve,
      @quotes.make_quote_handle(spot),
    )
    let make_swap = fn(spread) raise @base.QlError {
      let swap = mtm_usd_eur_swap(schedule, usd, eur, 10000000.0, spot, spread)
      @fx.set_mtm_cross_currency_basis_swap_pricing_engine(swap, engine)
      swap
    }
    let swap = make_swap(0.0)
    assert_eq(swap.resettingLegIndex(), 1)
    let fair = swap.fairFxQuoteSpread()
    assert_false(@base.is_null(fair))
    assert_true(@valuation.Instrument::npv(make_swap(fair)).abs() <= 1.0e-2)
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testFxResetObservationDatesAndProjection" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2024, 7, 1)
    let eur_curve = mtm_flat(today, 0.01)
    let usd_curve = mtm_flat(today, 0.05)
    let eur_index = mtm_eur_index(eur_curve)
    let usd_index = mtm_usd_index(usd_curve)
    let start = @time.Date::new(2024, 7, 8)
    let schedule = mtm_schedule(
      start,
      start.add_period(mtm_months(6)),
      @time.Following,
      @time.Forward,
    )
    let fx_calendar = mtm_joint_calendar()
    let convention = @fx.FxResetConvention::new(
      fixing_days=2,
      fixing_calendar=fx_calendar,
    )
    let eur = @currencies.eur_currency()
    let usd = @currencies.usd_currency()
    let nominal = 10000000.0
    let spot = 1.10
    let spot_quote = @quotes.SimpleQuote::new(Some(spot))
    let spot_handle = mtm_quote_handle(spot_quote)
    let swap = @fx.MtMCrossCurrencyBasisSwap::new(
      @fx.PayFxBaseCurrency,
      nominal,
      eur,
      schedule,
      eur_index,
      0.0,
      1.0,
      nominal * spot,
      usd,
      schedule,
      usd_index,
      0.0,
      1.0,
      false,
      fx_reset_fixing_days=convention.fixingDays(),
      fx_reset_fixing_calendar=convention.fixingCalendar(),
    )
    assert_false(swap.fxResetFixingCalendar().empty())
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, spot_handle),
    )
    let automatic_npv = @valuation.Instrument::npv(swap)
    let mut first_exchange = None
    let mut first_coupon = None
    for flow in swap.resettingLeg() {
      if first_exchange is None {
        first_exchange = @fx.as_fx_reset_notional_exchange(flow)
      }
      if @fx.as_fx_reset_coupon(flow) is Some(coupon) {
        first_coupon = Some(coupon)
        break
      }
    }
    guard first_coupon is Some(coupon) else {
      fail("missing first FX reset coupon")
    }
    guard first_exchange is Some(exchange) else {
      fail("missing first FX reset exchange")
    }
    assert_eq(coupon.fxResetDate(), @time.Date::new(2024, 7, 3))
    assert_eq(coupon.fxResetValueDate(), start)
    let spot_settlement = convention.valueDate(today)
    assert_eq(spot_settlement, @time.Date::new(2024, 7, 3))
    assert_eq(convention.valueDate(coupon.fxResetDate()), start)
    assert_true(exchange.previousReset() is None)
    guard exchange.currentReset() is Some(reset) else {
      fail("missing current FX reset")
    }
    assert_eq(reset.fixingDate(), coupon.fxResetDate())
    assert_eq(reset.valueDate(), coupon.fxResetValueDate())
    assert_true(coupon.fxResetPricer() is None)
    assert_true(exchange.fxResetPricer() is None)
    let pricer = @fx.DiscountingFxResetPricer::new(
      eur,
      usd,
      eur_curve,
      usd_curve,
      spot_handle,
      true,
      spot_fx_settle_date=spot_settlement,
    )
    let reference_fx = spot *
      mtm_discount(usd_curve, spot_settlement) /
      mtm_discount(eur_curve, spot_settlement)
    let expected_forward = reference_fx *
      mtm_discount(eur_curve, start) /
      mtm_discount(usd_curve, start)
    let rates = swap.fxResetRates()
    let notionals = swap.fxResetNotionals()
    assert_eq(rates.length(), notionals.length())
    let mut reset_no = 0
    for flow in swap.resettingLeg() {
      if @fx.as_fx_reset_coupon(flow) is Some(reset_coupon) {
        assert_true(reset_no < rates.length())
        let expected = pricer.fxRate(reset_coupon.fxReset())
        @testkit.assert_close_percent(rates[reset_no], expected, 1.0e-10)
        @testkit.assert_close_percent(
          notionals[reset_no],
          nominal * expected,
          1.0e-10,
        )
        reset_no += 1
      }
    }
    assert_eq(reset_no, rates.length())
    @testkit.assert_close_percent(rates[0], expected_forward, 1.0e-10)
    spot_quote.set_value(1.20)
    let bumped_rates = swap.fxResetRates()
    let bumped_notionals = swap.fxResetNotionals()
    @testkit.assert_close_percent(
      bumped_rates[0],
      rates[0] * 1.20 / spot,
      1.0e-10,
    )
    @testkit.assert_close_percent(
      bumped_notionals[0],
      notionals[0] * 1.20 / spot,
      1.0e-10,
    )
    spot_quote.set_value(spot)
    @fx.setFxResetPricer(swap.resettingLeg(), Some(pricer))
    @testkit.assert_close_percent(
      coupon.nominal_checked(),
      nominal * expected_forward,
      1.0e-10,
    )
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(
        usd_curve,
        eur_curve,
        @quotes.make_quote_handle(spot),
        spot_fx_settle_date=spot_settlement,
      ),
    )
    assert_true(
      (@valuation.Instrument::npv(swap) - automatic_npv).abs() <=
      1.0e-10 * nominal,
    )
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(
        usd_curve,
        eur_curve,
        @quotes.make_quote_handle(reference_fx),
        spot_fx_settle_date=today,
      ),
    )
    assert_true(
      (@valuation.Instrument::npv(swap) - automatic_npv).abs() <=
      1.0e-10 * nominal,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testResetFixingStateUsesEvaluationDate" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2024, 7, 1)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    let spot_date = mtm_target().advance(today, 2, @time.Days)
    let eur_curve = mtm_flat(spot_date, 0.01)
    let usd_curve = mtm_flat(spot_date, 0.05)
    let eur = @currencies.eur_currency()
    let usd = @currencies.usd_currency()
    let pricer = @fx.DiscountingFxResetPricer::new(
      eur,
      usd,
      eur_curve,
      usd_curve,
      @quotes.make_quote_handle(1.10),
      true,
      spot_fx_settle_date=spot_date,
    )
    let reset = @fx.FxReset::new(today, spot_date)
    @testkit.assert_close_percent(pricer.fxRate(reset), 1.10, 1.0e-12)
    manager.add(
      @money.ExchangeRate::new(eur, usd, 1.25),
      start_date=today,
      end_date=today,
    )
    @testkit.assert_close_percent(pricer.fxRate(reset), 1.25, 1.0e-12)
    manager.clear()
    @observe.Settings::set(enforces_todays_historic_fixings=true)
    let result = Ok(pricer.fxRate(reset)) catch { error => Err(error) }
    assert_true(result is Err(_))
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testFxResetCouponUpdates" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2024, 7, 1)
    let curve = mtm_flat(today, 0.01)
    let index = mtm_eur_index(curve)
    let start = mtm_target().advance(today, 2, @time.Days)
    let schedule = mtm_schedule(
      start,
      start.add_period(mtm_months(3)),
      @time.Following,
      @time.Forward,
    )
    let leg = @coupons_swaps.IborLeg::new(schedule, index)
      .with_notional(1.0)
      .build()
    guard @coupons_swaps.as_floating_rate_coupon(leg[0]) is Some(underlying) else {
      fail("missing floating coupon")
    }
    let coupon = @fx.FxResetCoupon::new(
      underlying,
      1000000.0,
      @fx.FxReset::new(start, start),
    )
    let spot_quote = @quotes.SimpleQuote::new(Some(1.10))
    let pricer = @fx.DiscountingFxResetPricer::new(
      @currencies.usd_currency(),
      @currencies.eur_currency(),
      curve,
      curve,
      mtm_quote_handle(spot_quote),
      false,
    )
    coupon.setFxResetPricer(Some(pricer))
    @observe.LazyObjectBehavior::forward_first_notification_only(coupon)
    ignore(coupon.amount())
    let flag = @observe.Node::new()
    flag.register_with(@observe.Observable::node(coupon))
    let before_spot = flag.verify()
    spot_quote.set_value(1.11)
    assert_true(flag.verify() > before_spot)
    ignore(coupon.amount())
    let before_curve = flag.verify()
    curve.link_to(Some(mtm_flat(today, 0.02).get()))
    assert_true(flag.verify() > before_curve)
    ignore(coupon.rate())
    ignore(@core.Coupon::rate(underlying))
    assert_true(@observe.LazyObjectBehavior::is_calculated(coupon))
    assert_true(@observe.LazyObjectBehavior::is_calculated(underlying))
    coupon.deepUpdate()
    assert_false(@observe.LazyObjectBehavior::is_calculated(coupon))
    assert_false(@observe.LazyObjectBehavior::is_calculated(underlying))
  })
}

///|
fn mtm_add_fx(
  base : @currency.Currency,
  quote : @currency.Currency,
  rate : Double,
  date : @time.Date,
) -> Unit {
  @money.ExchangeRateManager::instance().add(
    @money.ExchangeRate::new(base, quote, rate),
    start_date=date,
    end_date=date,
  )
}

///|
fn mtm_seed_ibor(
  swap : @fx.MtMCrossCurrencyBasisSwap,
  today : @time.Date,
  base_fixing : Double,
  quote_fixing : Double,
  include_today : Bool,
) -> Unit raise {
  for leg_no in 0..<2 {
    for flow in @swapbase.Swap::leg(swap, leg_no) {
      let floating = match @fx.as_fx_reset_coupon(flow) {
        Some(reset_coupon) => Some(reset_coupon.underlying())
        None => @coupons_swaps.as_floating_rate_coupon(flow)
      }
      if floating is Some(coupon) {
        let date = @coupons_swaps.FloatingRateCoupon::fixingDate(coupon)
        if date < today || (include_today && date == today) {
          let fixing = if leg_no == 0 { base_fixing } else { quote_fixing }
          @curvebase.Index::add_fixing(
            @coupons_swaps.FloatingRateCoupon::index(coupon),
            date,
            fixing,
            force_overwrite=true,
          )
        }
      }
    }
  }
}

///|
test "mtmcrosscurrencybasisswap.cpp::testKnownFxResetBeforeAccrualStart" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2024, 7, 5)
    let eur_curve = mtm_flat(today, 0.01)
    let usd_curve = mtm_flat(today, 0.05)
    let eur_index = mtm_eur_index(eur_curve)
    let usd_index = mtm_usd_index(usd_curve)
    let eur = @currencies.eur_currency()
    let usd = @currencies.usd_currency()
    let start = @time.Date::new(2024, 7, 8)
    let schedule = mtm_schedule(
      start,
      start.add_period(mtm_months(6)),
      @time.Following,
      @time.Forward,
    )
    let fx_calendar = mtm_joint_calendar()
    let fx_date = @time.Date::new(2024, 7, 3)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    defer @curvebase.IndexManager::instance().clear_histories()
    mtm_add_fx(eur, usd, 1.25, fx_date)
    let eur_fixing_date = @indexes.InterestRateIndex::fixing_date(
      eur_index, start,
    )
    if eur_fixing_date < today {
      @curvebase.Index::add_fixing(eur_index, eur_fixing_date, 0.01)
    }
    let usd_fixing_date = @indexes.InterestRateIndex::fixing_date(
      usd_index, start,
    )
    if usd_fixing_date < today {
      @curvebase.Index::add_fixing(usd_index, usd_fixing_date, 0.05)
    }
    let nominal = 10000000.0
    let spot = @quotes.make_quote_handle(1.10)
    let swap = @fx.MtMCrossCurrencyBasisSwap::new(
      @fx.PayFxBaseCurrency,
      nominal,
      eur,
      schedule,
      eur_index,
      0.0,
      1.0,
      nominal * 1.10,
      usd,
      schedule,
      usd_index,
      0.0,
      1.0,
      false,
      fx_reset_fixing_days=2,
      fx_reset_fixing_calendar=fx_calendar,
    )
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, spot),
    )
    ignore(@valuation.Instrument::npv(swap))
    let coupon = mtm_first_coupon(swap)
    assert_eq(coupon.fxResetDate(), fx_date)
    assert_eq(coupon.fxResetValueDate(), start)
    let pricer = @fx.DiscountingFxResetPricer::new(
      eur, usd, eur_curve, usd_curve, spot, true,
    )
    @fx.setFxResetPricer(swap.resettingLeg(), Some(pricer))
    @testkit.assert_close_percent(
      coupon.nominal_checked(),
      nominal * 1.25,
      1.0e-10,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testResettableLegCashFlowsMatchLegResults" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let start = mtm_target().advance(today, 2, @time.Days)
    let schedule = mtm_schedule(
      start,
      start.add_period(mtm_years(5)),
      @time.ModifiedFollowing,
      @time.Backward,
    )
    let nominal = 10000000.0
    let spot = 1.10
    let spot_handle = @quotes.make_quote_handle(spot)
    let swap = mtm_usd_eur_swap(
      schedule,
      mtm_usd_index(usd_curve),
      mtm_eur_index(eur_curve),
      nominal,
      spot,
      10.0e-4,
    )
    assert_true(swap.fxResetFixingCalendar().empty())
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, spot_handle),
    )
    let leg_no = swap.resettingLegIndex()
    let leg_npv = swap.in_ccy_leg_npv(leg_no)
    let leg = @swapbase.Swap::leg(swap, leg_no)
    let pricer = @fx.DiscountingFxResetPricer::new(
      @currencies.usd_currency(),
      @currencies.eur_currency(),
      usd_curve,
      eur_curve,
      spot_handle,
      false,
    )
    @fx.setFxResetPricer(leg, Some(pricer))
    let mut npv = 0.0
    let mut coupons = 0
    let mut exchanges = 0
    for flow in leg {
      npv += @core.CashFlow::amount(flow) *
        mtm_discount(eur_curve, @observe.Event::date(flow))
      if @fx.as_fx_reset_coupon(flow) is Some(coupon) {
        coupons += 1
        let date = coupon.fxResetDate()
        let expected = nominal *
          (1.0 / spot) *
          mtm_discount(usd_curve, date) /
          mtm_discount(eur_curve, date)
        @testkit.assert_close_percent(
          coupon.nominal_checked(),
          expected,
          1.0e-8,
        )
      } else if @fx.as_fx_reset_notional_exchange(flow) is Some(_) {
        exchanges += 1
      } else {
        fail("unexpected cash-flow type on the resettable leg")
      }
    }
    assert_eq(exchanges, coupons + 1)
    assert_true((npv - leg_npv).abs() <= 1.0e-8 * nominal)
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testSameDayResetUsesSpot" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let schedule = mtm_schedule(
      today,
      today.add_period(mtm_months(3)),
      @time.ModifiedFollowing,
      @time.Forward,
    )
    let spot = 1.10
    let swap = mtm_usd_eur_swap(
      schedule,
      mtm_usd_index(usd_curve),
      mtm_eur_index(eur_curve),
      10000000.0,
      spot,
      0.0,
    )
    defer @curvebase.IndexManager::instance().clear_histories()
    mtm_seed_ibor(swap, today, 0.02, 0.01, false)
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, @quotes.make_quote_handle(spot)),
    )
    ignore(@valuation.Instrument::npv(swap))
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testFxSettlementAndNpvDateConsistency" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let usd_curve = mtm_flat(today, 0.03)
    let eur_curve = mtm_flat(today, 0.01)
    let usd = mtm_usd_index(usd_curve)
    let eur = mtm_eur_index(eur_curve)
    let calendar = mtm_target()
    let start = calendar.advance(today, 2, @time.Days)
    let schedule = mtm_schedule(
      start,
      start.add_period(mtm_years(2)),
      @time.ModifiedFollowing,
      @time.Forward,
    )
    let nominal = 10000000.0
    let spot = 1.10
    let make_swap = () => {
      mtm_usd_eur_swap(schedule, usd, eur, nominal, spot, 15.0e-4)
    }
    let reference = make_swap()
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      reference,
      mtm_usd_engine(usd_curve, eur_curve, @quotes.make_quote_handle(spot)),
    )
    let reference_npv = @valuation.Instrument::npv(reference)
    let settlement = calendar.advance_period(today, mtm_months(6))
    let settlement_fx = spot *
      mtm_discount(eur_curve, settlement) /
      mtm_discount(usd_curve, settlement)
    let settled = make_swap()
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      settled,
      mtm_usd_engine(
        usd_curve,
        eur_curve,
        @quotes.make_quote_handle(settlement_fx),
        spot_fx_settle_date=settlement,
      ),
    )
    let tolerance = 1.0e-10 * nominal
    assert_true(
      (@valuation.Instrument::npv(settled) - reference_npv).abs() <= tolerance,
    )
    let npv_date = calendar.advance_period(today, mtm_months(9))
    let forward = make_swap()
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      forward,
      mtm_usd_engine(
        usd_curve,
        eur_curve,
        @quotes.make_quote_handle(spot),
        npv_date~,
      ),
    )
    let discount = mtm_discount(usd_curve, npv_date)
    assert_true(
      (@valuation.Instrument::npv(forward) * discount - reference_npv).abs() <=
      tolerance,
    )
    @testkit.assert_close_percent(
      @swapbase.Swap::npv_date_discount(forward),
      discount,
      1.0e-10,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testSeasonedResetPeriodNeedsExchangeRate" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let schedule = mtm_schedule(
      @time.Date::new(2018, 8, 11),
      @time.Date::new(2019, 2, 11),
      @time.ModifiedFollowing,
      @time.Forward,
    )
    let spot = 1.10
    let swap = mtm_usd_eur_swap(
      schedule,
      mtm_usd_index(usd_curve),
      mtm_eur_index(eur_curve),
      10000000.0,
      spot,
      0.0,
      reset_usd=true,
    )
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, @quotes.make_quote_handle(spot)),
    )
    let result = Ok(@valuation.Instrument::npv(swap)) catch {
      error => Err(error)
    }
    assert_true(result is Err(@base.QlError::_))
  })
}

///|
fn mtm_seasoned_schedule(
  today : @time.Date,
) -> @schedules.Schedule raise @base.QlError {
  let start = mtm_target().advance_period(today, mtm_months(-1))
  mtm_schedule(
    start,
    start.add_period(mtm_months(3)),
    @time.ModifiedFollowing,
    @time.Forward,
  )
}

///|
fn mtm_seasoned_reset_dates(
  swap : @fx.MtMCrossCurrencyBasisSwap,
  today : @time.Date,
) -> Array[@time.Date] {
  let dates = []
  for flow in swap.resettingLeg() {
    if @core.CashFlow::as_coupon(flow) is Some(coupon) {
      let date = @core.Coupon::accrual_start_date(coupon)
      if date <= today {
        dates.push(date)
      }
    }
  }
  dates
}

///|
test "mtmcrosscurrencybasisswap.cpp::testSeasonedTriangulatedResetMatchesConstantNotional" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    defer @curvebase.IndexManager::instance().clear_histories()
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let usd_index = mtm_usd_index(usd_curve)
    let eur_index = mtm_eur_index(eur_curve)
    let schedule = mtm_seasoned_schedule(today)
    let usd = @currencies.usd_currency()
    let eur = @currencies.eur_currency()
    let gbp = @currencies.gbp_currency()
    let nominal = 10000000.0
    let fx = 1.10
    let basis = 25.0 * 1.0e-4
    let realized_fx = 0.92
    let swap = mtm_usd_eur_swap(
      schedule, usd_index, eur_index, nominal, fx, basis,
    )
    mtm_seed_ibor(swap, today, 0.021, 0.012, true)
    for reset in mtm_seasoned_reset_dates(swap, today) {
      let usd_gbp = 0.80
      mtm_add_fx(usd, gbp, usd_gbp, reset)
      mtm_add_fx(gbp, eur, realized_fx / usd_gbp, reset)
    }
    let spot = @quotes.make_quote_handle(fx)
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, spot),
    )
    let reference = @swaps.ConstNotionalCrossCurrencyBasisSwap::new(
      nominal,
      usd,
      schedule,
      usd_index,
      0.0,
      1.0,
      nominal * realized_fx,
      eur,
      schedule,
      eur_index,
      basis,
      1.0,
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(
      reference,
      @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
        usd, usd_curve, eur, eur_curve, spot,
      ),
    )
    assert_true(
      (@valuation.Instrument::npv(swap) - @valuation.Instrument::npv(reference)).abs() <=
      1.0e-6 * nominal,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testSeasonedEurUsdMarketExchangeRate" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    defer @curvebase.IndexManager::instance().clear_histories()
    let eur_curve = mtm_flat(today, 0.01)
    let usd_curve = mtm_flat(today, 0.02)
    let eur_index = mtm_eur_index(eur_curve)
    let usd_index = mtm_usd_index(usd_curve)
    let schedule = mtm_seasoned_schedule(today)
    let eur = @currencies.eur_currency()
    let usd = @currencies.usd_currency()
    let eur_nominal = 10000000.0
    let basis = 20.0 * 1.0e-4
    let fx = 1.10
    let usd_nominal = eur_nominal * fx
    let swap = @fx.MtMCrossCurrencyBasisSwap::new(
      @fx.PayFxBaseCurrency,
      eur_nominal,
      eur,
      schedule,
      eur_index,
      basis,
      1.0,
      usd_nominal,
      usd,
      schedule,
      usd_index,
      0.0,
      1.0,
      false,
    )
    mtm_seed_ibor(swap, today, 0.011, 0.021, true)
    for reset in mtm_seasoned_reset_dates(swap, today) {
      mtm_add_fx(eur, usd, fx, reset)
    }
    let spot = @quotes.make_quote_handle(fx)
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, spot),
    )
    let reference = @swaps.ConstNotionalCrossCurrencyBasisSwap::new(
      eur_nominal, eur, schedule, eur_index, basis, 1.0, usd_nominal, usd, schedule,
      usd_index, 0.0, 1.0,
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(
      reference,
      @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
        usd, usd_curve, eur, eur_curve, spot,
      ),
    )
    assert_true(
      (@valuation.Instrument::npv(swap) - @valuation.Instrument::npv(reference)).abs() <=
      1.0e-6 * usd_nominal,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testSeasonedUsdJpyMarketExchangeRate" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    defer @curvebase.IndexManager::instance().clear_histories()
    let usd_curve = mtm_flat(today, 0.02)
    let jpy_curve = mtm_flat(today, 0.001)
    let usd_index = mtm_usd_index(usd_curve)
    let jpy_index = @ibor.JPYLibor::new(mtm_months(3), forwarding=jpy_curve).as_ibor_index()
    let schedule = mtm_seasoned_schedule(today)
    let usd = @currencies.usd_currency()
    let jpy = @currencies.jpy_currency()
    let jpy_nominal = 1500000000.0
    let basis = 15.0 * 1.0e-4
    let fx = 150.0
    let usd_nominal = jpy_nominal / fx
    let swap = @fx.MtMCrossCurrencyBasisSwap::new(
      @fx.PayFxBaseCurrency,
      usd_nominal,
      usd,
      schedule,
      usd_index,
      0.0,
      1.0,
      jpy_nominal,
      jpy,
      schedule,
      jpy_index,
      basis,
      1.0,
      true,
    )
    mtm_seed_ibor(swap, today, 0.021, 0.0005, true)
    for reset in mtm_seasoned_reset_dates(swap, today) {
      mtm_add_fx(usd, jpy, fx, reset)
    }
    let spot = @quotes.make_quote_handle(fx)
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
        jpy, jpy_curve, usd, usd_curve, spot,
      ),
    )
    let reference = @swaps.ConstNotionalCrossCurrencyBasisSwap::new(
      usd_nominal, usd, schedule, usd_index, 0.0, 1.0, jpy_nominal, jpy, schedule,
      jpy_index, basis, 1.0,
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(
      reference,
      @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
        jpy, jpy_curve, usd, usd_curve, spot,
      ),
    )
    assert_true(
      (@valuation.Instrument::npv(swap) - @valuation.Instrument::npv(reference)).abs() <=
      1.0e-6 * jpy_nominal,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testSeasonedOvernightLegsMatchConstantNotional" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let manager = @money.ExchangeRateManager::instance()
    manager.clear()
    defer manager.clear()
    defer @curvebase.IndexManager::instance().clear_histories()
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let usd_index = @ibor.Sofr::new(forwarding=usd_curve)
      .as_overnight_index()
      .as_ibor_index()
    let eur_index = @ibor.Estr::new(forwarding=eur_curve)
      .as_overnight_index()
      .as_ibor_index()
    let schedule = mtm_seasoned_schedule(today)
    let start = mtm_target().advance_period(today, mtm_months(-1))
    let usd = @currencies.usd_currency()
    let eur = @currencies.eur_currency()
    let nominal = 10000000.0
    let fx = 1.10
    let basis = 25.0 * 1.0e-4
    let realized_fx = 0.92
    for pair in [(usd_index, 0.021), (eur_index, 0.012)] {
      let (index, fixing) = pair
      let calendar = @indexes.InterestRateIndex::fixing_calendar(index)
      for date = start; date < today; date = date.add_days(1) {
        if calendar.is_business_day(date) {
          @curvebase.Index::add_fixing(
            index,
            date,
            fixing,
            force_overwrite=true,
          )
        }
      }
    }
    mtm_add_fx(usd, eur, realized_fx, start)
    let spot = @quotes.make_quote_handle(fx)
    let swap = mtm_usd_eur_swap(
      schedule, usd_index, eur_index, nominal, fx, basis,
    )
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, spot),
    )
    let reference = @swaps.ConstNotionalCrossCurrencyBasisSwap::new(
      nominal,
      usd,
      schedule,
      usd_index,
      0.0,
      1.0,
      nominal * realized_fx,
      eur,
      schedule,
      eur_index,
      basis,
      1.0,
    )
    @swaps.set_const_notional_cross_currency_swap_pricing_engine(
      reference,
      @swap_lattice_ccy.DiscountingConstNotionalCrossCurrencySwapEngine::new(
        usd, usd_curve, eur, eur_curve, spot,
      ),
    )
    assert_true(
      (@valuation.Instrument::npv(swap) - @valuation.Instrument::npv(reference)).abs() <=
      1.0e-6 * nominal,
    )
    let mtm_coupon = mtm_first_coupon(swap)
    let mut reference_coupon = None
    for flow in @swapbase.Swap::leg(reference, 1) {
      if @core.CashFlow::as_coupon(flow) is Some(coupon) {
        reference_coupon = Some(coupon)
      }
    }
    guard reference_coupon is Some(coupon) else {
      fail("missing reference overnight coupon")
    }
    let pricer = @fx.DiscountingFxResetPricer::new(
      usd, eur, usd_curve, eur_curve, spot, false,
    )
    @fx.setFxResetPricer(swap.resettingLeg(), Some(pricer))
    @testkit.assert_close_percent(
      mtm_coupon.nominal_checked(),
      @core.Coupon::nominal(coupon),
      1.0e-8,
    )
    @testkit.assert_close_percent(
      mtm_coupon.accruedAmount(today),
      @core.Coupon::accrued_amount(coupon, today),
      1.0e-8,
    )
    @testkit.assert_close_percent(
      mtm_coupon.amount(),
      @core.CashFlow::amount(coupon),
      1.0e-8,
    )
  })
}

///|
test "mtmcrosscurrencybasisswap.cpp::testResetExchangePaymentDates" {
  @testkit.with_saved_settings(() => {
    let today = mtm_today(2018, 9, 11)
    let usd_curve = mtm_flat(today, 0.02)
    let eur_curve = mtm_flat(today, 0.01)
    let start = @time.Date::new(2018, 9, 15)
    let end = start.add_period(mtm_years(1))
    let schedule = mtm_schedule(start, end, @time.Unadjusted, @time.Forward)
    let nominal = 10000000.0
    let fx = 1.10
    let swap = @fx.MtMCrossCurrencyBasisSwap::new(
      @fx.PayFxBaseCurrency,
      nominal,
      @currencies.usd_currency(),
      schedule,
      mtm_usd_index(usd_curve),
      0.0,
      1.0,
      nominal / fx,
      @currencies.eur_currency(),
      schedule,
      mtm_eur_index(eur_curve),
      0.0,
      1.0,
      false,
      fx_reset_fixing_days=0,
      fx_reset_fixing_calendar=@time.Calendar::new(),
      fx_base_payment_lag=2,
      fx_quote_payment_lag=2,
      fx_base_payment_convention=@time.Preceding,
      fx_quote_payment_convention=@time.Preceding,
    )
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(
      swap,
      mtm_usd_engine(usd_curve, eur_curve, @quotes.make_quote_handle(fx)),
    )
    ignore(@valuation.Instrument::npv(swap))
    let exchanges = []
    let coupons = []
    for flow in @swapbase.Swap::leg(swap, swap.resettingLegIndex()) {
      if @fx.as_fx_reset_notional_exchange(flow) is Some(exchange) {
        exchanges.push(exchange)
      } else if @core.CashFlow::as_coupon(flow) is Some(coupon) {
        coupons.push(coupon)
      }
    }
    assert_eq(exchanges.length(), coupons.length() + 1)
    let first_date = @observe.Event::date(exchanges[0])
    let last_date = @observe.Event::date(exchanges[exchanges.length() - 1])
    assert_eq(
      first_date,
      mtm_target().adjust(start, convention=@time.Preceding),
    )
    assert_eq(last_date, mtm_target().adjust(end, convention=@time.Preceding))
    for i in 1..<(exchanges.length() - 1) {
      guard exchanges[i].currentReset() is Some(reset) else {
        fail("missing interim FX reset")
      }
      assert_eq(@observe.Event::date(exchanges[i]), reset.valueDate())
    }
    let constant_exchanges = []
    for flow in @swapbase.Swap::leg(swap, swap.constantLegIndex()) {
      if @core.as_simple_cash_flow(flow) is Some(exchange) {
        constant_exchanges.push(exchange)
      }
    }
    assert_eq(constant_exchanges.length(), 2)
    assert_eq(@observe.Event::date(constant_exchanges[0]), first_date)
    assert_eq(@observe.Event::date(constant_exchanges[1]), last_date)
    assert_true(
      @observe.Event::date(coupons[coupons.length() - 1]) != last_date,
    )
  })
}
