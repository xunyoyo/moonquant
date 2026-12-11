// Ported from QuantLib v1.44 test-suite/assetswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chiara Fornarola

///|
struct AssetSwapFixture {
  today : @time.Date
  calendar : @time.Calendar
  curve : @observe.Handle[&@yield.YieldTermStructure]
  ibor_index : @indexes.IborIndex
  swap_index : @coupons_swaps.SwapIndexBase
  ibor_pricer : @coupons_swaps.BlackIborCouponPricer
  cms_pricer : @cms_pricers.AnalyticHaganPricer
  bond_engine : @bonds.DiscountingBondEngine
  swap_engine : @swapbase.DiscountingSwapEngine
}

///|
fn AssetSwapFixture::new() -> Self raise {
  let today = @time.Date::new(2007, 4, 24)
  @observe.Settings::set(
    evaluation_date=Some(today),
    include_reference_date_events=false,
    include_todays_cash_flows=None,
    enforces_todays_historic_fixings=false,
  )
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, day_counter)))
  let ibor_index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
  let swap_index = @coupons_swaps.SwapIndexBase::new(
    "EuriborSwapIsdaFixA",
    @time.Period::new(10, @time.Years),
    2,
    @indexes.InterestRateIndex::currency(ibor_index),
    calendar,
    @time.Period::new(1, @time.Years),
    @time.Unadjusted,
    @indexes.InterestRateIndex::day_counter(ibor_index),
    ibor_index,
  )
  let volatility : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_reference_date(
    today,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @time.Following,
    0.2,
    day_counter,
  )
  let volatility_handle : @observe.Handle[
    &@swaption.SwaptionVolatilityStructure,
  ] = @observe.Handle::new(value => @observe.Observable::node(value))
  volatility_handle.link_to(Some(volatility))
  let mean_reversion : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(value => {
    @observe.Observable::node(value)
  })
  mean_reversion.link_to(Some(@quotes.SimpleQuote::new(Some(0.01))))
  {
    today,
    calendar,
    curve,
    ibor_index,
    swap_index,
    ibor_pricer: @coupons_swaps.BlackIborCouponPricer::new(),
    cms_pricer: @cms_pricers.AnalyticHaganPricer::new(
      volatility_handle,
      @cms_pricers.Standard,
      mean_reversion,
    ),
    bond_engine: @bonds.DiscountingBondEngine::new(discount_curve=curve),
    swap_engine: @swapbase.DiscountingSwapEngine::new(discount_curve=curve),
  }
}

///|
fn AssetSwapFixture::schedule(
  self : Self,
  start : @time.Date,
  maturity : @time.Date,
  tenor : @time.Period,
  convention : @time.BusinessDayConvention,
) -> @schedules.Schedule raise {
  @schedules.Schedule::new(
    start,
    maturity,
    tenor,
    self.calendar,
    convention,
    convention,
    @time.Backward,
    false,
  )
}

///|
fn AssetSwapFixture::generic_bond(
  self : Self,
  start : @time.Date,
  maturity : @time.Date,
  flows : @core.Leg,
  payment_convention : @time.BusinessDayConvention,
) -> &@bonds.Bond raise {
  let redemption_date = self.calendar.adjust(
    maturity,
    convention=payment_convention,
  )
  flows.push(@core.SimpleCashFlow::new(100.0, redemption_date))
  @bonds.BondBase::with_cashflows(
    3,
    self.calendar,
    100.0,
    maturity,
    issue_date=start,
    cashflows=flows,
  )
}

///|
fn AssetSwapFixture::fixed_bond(
  self : Self,
  start : @time.Date,
  maturity : @time.Date,
  rate : Double,
  day_counter : @time.DayCounter,
  generic : Bool,
) -> &@bonds.Bond raise {
  let schedule = self.schedule(
    start,
    maturity,
    @time.Period::new(1, @time.Years),
    @time.Unadjusted,
  )
  if generic {
    let flows = @core.FixedRateLeg::new(schedule)
      .with_notional(100.0)
      .with_coupon_rate(rate, day_counter)
      .build()
    self.generic_bond(start, maturity, flows, @time.Following)
  } else {
    @bonds.FixedRateBond::new(
      3,
      100.0,
      schedule,
      [rate],
      day_counter,
      issue_date=start,
    )
  }
}

///|
fn AssetSwapFixture::floating_bond(
  self : Self,
  start : @time.Date,
  maturity : @time.Date,
  spread : Double,
  schedule_convention : @time.BusinessDayConvention,
  payment_convention : @time.BusinessDayConvention,
  generic : Bool,
) -> &@bonds.Bond raise {
  let schedule = self.schedule(
    start,
    maturity,
    @time.Period::new(6, @time.Months),
    schedule_convention,
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let bond : &@bonds.Bond = if generic {
    let flows = @coupons_swaps.IborLeg::new(schedule, self.ibor_index)
      .with_notional(100.0)
      .with_payment_day_counter(day_counter)
      .with_payment_adjustment(payment_convention)
      .with_fixing_days(2)
      .with_spread(spread)
      .build()
    self.generic_bond(start, maturity, flows, payment_convention)
  } else {
    @bonds.FloatingRateBond::new(
      3,
      100.0,
      schedule,
      self.ibor_index,
      day_counter,
      payment_convention~,
      fixing_days=2,
      gearings=[1.0],
      spreads=[spread],
      issue_date=start,
    )
  }
  @coupons_swaps.setCouponPricer(bond.cashflows(), self.ibor_pricer)
  bond
}

///|
fn AssetSwapFixture::cms_bond(
  self : Self,
  start : @time.Date,
  maturity : @time.Date,
  gearing : Double,
  caps : Array[Double],
  floors : Array[Double],
  generic : Bool,
) -> &@bonds.Bond raise {
  let schedule = self.schedule(
    start,
    maturity,
    @time.Period::new(1, @time.Years),
    @time.Unadjusted,
  )
  let day_counter = @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter()
  let bond : &@bonds.Bond = if generic {
    let flows = @coupons_swaps.CmsLeg::new(schedule, self.swap_index)
      .with_notional(100.0)
      .with_payment_day_counter(day_counter)
      .with_fixing_days([2])
      .with_gearings([gearing])
      .with_caps(caps)
      .with_floors(floors)
      .build()
    self.generic_bond(start, maturity, flows, @time.Following)
  } else {
    @bonds.CmsRateBond::new(
      3,
      100.0,
      schedule,
      self.swap_index,
      day_counter,
      fixing_days=2,
      gearings=[gearing],
      spreads=[0.0],
      caps~,
      floors~,
      issue_date=start,
    )
  }
  @coupons_swaps.setCouponPricer(bond.cashflows(), self.cms_pricer)
  bond
}

///|
fn AssetSwapFixture::zero_coupon_bond(
  self : Self,
  start : @time.Date,
  maturity : @time.Date,
  generic : Bool,
) -> &@bonds.Bond raise {
  if generic {
    self.generic_bond(start, maturity, [], @time.Following)
  } else {
    @bonds.ZeroCouponBond::new(
      3,
      self.calendar,
      100.0,
      maturity,
      issue_date=start,
    )
  }
}

///|
fn AssetSwapFixture::first_fixed_bond(
  self : Self,
  generic : Bool,
) -> &@bonds.Bond raise {
  self.fixed_bond(
    @time.Date::new(2005, 1, 4),
    @time.Date::new(2037, 1, 4),
    0.04,
    @daycounters.ActualActual::new(@daycounters.ISDA).to_day_counter(),
    generic,
  )
}

///|
fn AssetSwapFixture::bond_cases(
  self : Self,
  generic : Bool,
) -> Array[&@bonds.Bond] raise {
  let bonds = [
    self.first_fixed_bond(generic),
    self.fixed_bond(
      @time.Date::new(2005, 2, 5),
      @time.Date::new(2019, 2, 5),
      0.05,
      @daycounters.Thirty360::new(@daycounters.BondBasis).to_day_counter(),
      generic,
    ),
    self.floating_bond(
      @time.Date::new(2003, 9, 29),
      @time.Date::new(2013, 9, 29),
      0.0056,
      @time.Unadjusted,
      @time.Following,
      generic,
    ),
    self.floating_bond(
      @time.Date::new(2004, 9, 24),
      @time.Date::new(2018, 9, 24),
      0.0025,
      @time.ModifiedFollowing,
      @time.ModifiedFollowing,
      generic,
    ),
    self.cms_bond(
      @time.Date::new(2005, 8, 22),
      @time.Date::new(2020, 8, 22),
      1.0,
      [0.055],
      [0.025],
      generic,
    ),
    self.cms_bond(
      @time.Date::new(2005, 5, 6),
      @time.Date::new(2015, 5, 6),
      0.84,
      [],
      [],
      generic,
    ),
    self.zero_coupon_bond(
      @time.Date::new(1985, 12, 19),
      @time.Date::new(2015, 12, 20),
      generic,
    ),
    self.zero_coupon_bond(
      @time.Date::new(1998, 2, 17),
      @time.Date::new(2028, 2, 17),
      generic,
    ),
  ]
  for bond in bonds {
    @bonds.set_bond_pricing_engine(bond, self.bond_engine)
  }
  bonds
}

///|
fn with_asset_swap_bond_cases(
  run : (AssetSwapFixture) -> Unit raise,
) -> Unit raise {
  @observe.with_saved_settings(() => {
    let fixture = AssetSwapFixture::new()
    let manager = @curvebase.IndexManager::instance()
    let ibor_name = @curvebase.Index::name(fixture.ibor_index)
    let swap_name = @curvebase.Index::name(fixture.swap_index)
    let has_ibor_history = manager.has_history(ibor_name)
    let has_swap_history = manager.has_history(swap_name)
    let ibor_history = @curvebase.Index::time_series(fixture.ibor_index)
    let swap_history = @curvebase.Index::time_series(fixture.swap_index)
    defer (if has_ibor_history {
      manager.set_history(ibor_name, ibor_history)
    } else {
      @curvebase.Index::clear_fixings(fixture.ibor_index)
    })
    defer (if has_swap_history {
      manager.set_history(swap_name, swap_history)
    } else {
      @curvebase.Index::clear_fixings(fixture.swap_index)
    })
    @curvebase.Index::add_fixing(
      fixture.ibor_index,
      @time.Date::new(2007, 3, 27),
      0.0402,
      force_overwrite=true,
    )
    @curvebase.Index::add_fixing(
      fixture.ibor_index,
      @time.Date::new(2007, 3, 22),
      0.04013,
      force_overwrite=true,
    )
    @curvebase.Index::add_fixing(
      fixture.swap_index,
      @time.Date::new(2006, 8, 18),
      0.04158,
      force_overwrite=true,
    )
    @curvebase.Index::add_fixing(
      fixture.swap_index,
      @time.Date::new(2006, 5, 4),
      0.04217,
      force_overwrite=true,
    )
    run(fixture)
  })
}

///|
fn AssetSwapFixture::asset_swap(
  self : Self,
  bond : &@bonds.Bond,
  price : Double,
  spread : Double,
  par_swap~ : Bool = true,
) -> AssetSwap raise {
  let swap = AssetSwap::new(
    true,
    bond,
    price,
    self.ibor_index,
    spread,
    floating_day_count=@indexes.InterestRateIndex::day_counter(self.ibor_index),
    par_swap~,
  )
  @swapbase.set_swap_pricing_engine(swap, self.swap_engine)
  swap
}

///|
fn assert_asset_swap_repricing(
  make_swap : (Double, Double, &@swapbase.SwapEngine) -> AssetSwap raise @base.QlError,
  engine : &@swapbase.SwapEngine,
  fair_price : Double,
  fair_spread : Double,
) -> Unit raise {
  let price_swap = make_swap(fair_price, 0.0, engine)
  @testkit.assert_golden(
    @valuation.Instrument::npv(price_swap),
    0.0,
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(
    price_swap.fair_clean_price(),
    fair_price,
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(price_swap.fair_spread(), 0.0, atol=1.0e-13, rtol=0.0)
  let spread_swap = make_swap(95.0, fair_spread, engine)
  @testkit.assert_golden(
    @valuation.Instrument::npv(spread_swap),
    0.0,
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(
    spread_swap.fair_clean_price(),
    95.0,
    atol=1.0e-13,
    rtol=0.0,
  )
  @testkit.assert_golden(
    spread_swap.fair_spread(),
    fair_spread,
    atol=1.0e-13,
    rtol=0.0,
  )
}

///|
test "assetswap argument setup reports fixed coupon cast failure" {
  @observe.with_saved_settings(() => {
    let evaluation_date = @time.Date::new(2024, 1, 2)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let index = @indexes.IborIndex::new(
      "AssetSwap cast test",
      @time.Period::new(6, @time.Months),
      0,
      Default::default(),
      calendar,
      @time.Following,
      false,
      day_counter,
    )
    let bond : &@bonds.Bond = @bonds.ZeroCouponBond::new(
      0,
      calendar,
      100.0,
      @time.Date::new(2026, 1, 2),
      issue_date=evaluation_date,
    )
    let swap = AssetSwap::new(true, bond, 95.0, index, 0.0)
    let ordinary_arguments = @swapbase.SwapArguments::new()
    @swapbase.Swap::setup_arguments(swap, ordinary_arguments)
    assert_eq(ordinary_arguments.legs[0].length(), 1)
    assert_eq(ordinary_arguments.payer, [-1.0, 1.0])
    let result = Ok(swap.setup_asset_swap_arguments(AssetSwapArguments::new())) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.Failure(message)) &&
      message == "AssetSwap leg 0 cash flow 0 is not a FixedRateCoupon",
    )
  })
}

///|
test "assetswap.cpp::testConsistency" {
  @observe.with_saved_settings(() => {
    let fixture = AssetSwapFixture::new()
    let bond = fixture.first_fixed_bond(false)
    let settlement_date = bond.settlement_date()
    let today_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=fixture.curve,
      include_settlement_date_flows=true,
      settlement_date~,
      npv_date=fixture.today,
    )
    let settlement_engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=fixture.curve,
      include_settlement_date_flows=true,
      settlement_date~,
      npv_date=settlement_date,
    )
    let estr = @ibor.Estr::new(forwarding=fixture.curve)
    let overnight = estr.as_overnight_index().as_ibor_index()
    let overnight_calendar = @indexes.InterestRateIndex::fixing_calendar(
      overnight,
    )
    let overnight_convention = estr.business_day_convention()
    let overnight_schedule = @schedules.Schedule::new(
      settlement_date,
      bond.maturity_date(),
      @time.Period::new(6, @time.Months),
      overnight_calendar,
      overnight_convention,
      overnight_convention,
      @time.Backward,
      false,
    )
    for par_swap in [true, false] {
      let make_ibor_swap = (price, spread, engine) => {
        let swap = AssetSwap::new(
          true,
          bond,
          price,
          fixture.ibor_index,
          spread,
          floating_day_count=@indexes.InterestRateIndex::day_counter(
            fixture.ibor_index,
          ),
          par_swap~,
        )
        @swapbase.set_swap_pricing_engine(swap, engine)
        swap
      }
      let ibor_swap = make_ibor_swap(95.0, 0.0, today_engine)
      let fair_price = ibor_swap.fair_clean_price()
      let fair_spread = ibor_swap.fair_spread()
      assert_asset_swap_repricing(
        make_ibor_swap, today_engine, fair_price, fair_spread,
      )
      @swapbase.set_swap_pricing_engine(ibor_swap, settlement_engine)
      @testkit.assert_golden(
        ibor_swap.fair_clean_price(),
        fair_price,
        atol=1.0e-13,
        rtol=0.0,
      )
      @testkit.assert_golden(
        ibor_swap.fair_spread(),
        fair_spread,
        atol=1.0e-13,
        rtol=0.0,
      )
      assert_asset_swap_repricing(
        make_ibor_swap, settlement_engine, fair_price, fair_spread,
      )

      let make_overnight_swap = (price, spread, engine) => {
        let swap = AssetSwap::new(
          true,
          bond,
          price,
          overnight,
          spread,
          float_schedule=overnight_schedule,
          floating_day_count=@indexes.InterestRateIndex::day_counter(overnight),
          par_swap~,
        )
        @swapbase.set_swap_pricing_engine(swap, engine)
        swap
      }
      let overnight_swap = make_overnight_swap(95.0, 0.0, today_engine)
      assert_asset_swap_repricing(
        make_overnight_swap,
        today_engine,
        overnight_swap.fair_clean_price(),
        overnight_swap.fair_spread(),
      )
    }
  })
}

///|
fn assert_implied_bond_value(generic : Bool) -> Unit raise {
  with_asset_swap_bond_cases(fixture => {
    let tolerance = if @coupons_swaps.usingAtParCoupons() {
      1.0e-13
    } else {
      1.0e-2
    }
    let bonds = fixture.bond_cases(generic)
    let prices : Array[(Double, Double)] = []
    for i, bond in bonds {
      if i == 3 {
        @testkit.assert_golden(
          @bonds.Bond::next_coupon_rate(bond),
          0.04013 + 0.0025,
          atol=1.0e-13,
          rtol=0.0,
        )
      }
      let clean_price = bond.clean_price()
      let fair_price = fixture
        .asset_swap(bond, clean_price, 0.0)
        .fair_clean_price()
      prices.push((fair_price, clean_price))
      // The last two assertions in testImpliedValue reuse the CMS differences.
      let (actual, expected) = if !generic && i >= 6 {
        prices[i - 2]
      } else {
        (fair_price, clean_price)
      }
      @testkit.assert_golden(actual, expected, atol=tolerance, rtol=0.0)
    }
  })
}

///|
test "assetswap.cpp::testGenericBondImplied" {
  assert_implied_bond_value(true)
}

///|
test "assetswap.cpp::testImpliedValue" {
  assert_implied_bond_value(false)
}

///|
fn assert_market_asw_spreads(generic : Bool) -> Unit raise {
  with_asset_swap_bond_cases(fixture => {
    let tolerance = if @coupons_swaps.usingAtParCoupons() {
      1.0e-13
    } else {
      1.0e-4
    }
    let market_prices = [
      89.22, 99.98, 101.64, 101.248, 88.45, 94.08, 70.436, 35.160,
    ]
    for i, bond in fixture.bond_cases(generic) {
      let clean_price = market_prices[i]
      let full_price = clean_price + @bonds.Bond::accrued_amount(bond)
      let par = fixture.asset_swap(bond, clean_price, 0.0)
      let market = fixture.asset_swap(bond, clean_price, 0.0, par_swap=false)
      @testkit.assert_golden(
        market.fair_spread(),
        100.0 * par.fair_spread() / full_price,
        atol=tolerance,
        rtol=0.0,
      )
    }
  })
}

///|
test "assetswap.cpp::testMASWWithGenericBond" {
  assert_market_asw_spreads(true)
}

///|
test "assetswap.cpp::testMarketASWSpread" {
  assert_market_asw_spreads(false)
}

///|
test "assetswap.cpp::testSpecializedBondVsGenericBond" {
  with_asset_swap_bond_cases(fixture => {
    let specialized_bonds = fixture.bond_cases(false)
    let generic_bonds = fixture.bond_cases(true)
    for i, generic in generic_bonds {
      let specialized = specialized_bonds[i]
      let generic_clean_price = generic.clean_price()
      let specialized_clean_price = specialized.clean_price()
      @testkit.assert_golden(
        generic_clean_price,
        specialized_clean_price,
        atol=1.0e-13,
        rtol=0.0,
      )
      @testkit.assert_golden(
        generic_clean_price + @bonds.Bond::accrued_amount(generic),
        specialized_clean_price + @bonds.Bond::accrued_amount(specialized),
        atol=1.0e-13,
        rtol=0.0,
      )
    }
  })
}

///|
test "assetswap.cpp::testSpecializedBondVsGenericBondUsingAsw" {
  with_asset_swap_bond_cases(fixture => {
    let specialized_bonds = fixture.bond_cases(false)
    let generic_bonds = fixture.bond_cases(true)
    let market_prices = [
      91.832, 102.178, 101.33, 101.26, 87.02, 94.35, 72.277, 72.277,
    ]
    for i, generic in generic_bonds {
      let specialized = specialized_bonds[i]
      let generic_theoretical = fixture.asset_swap(
        generic,
        generic.clean_price(),
        0.003,
      )
      let specialized_theoretical = fixture.asset_swap(
        specialized,
        specialized.clean_price(),
        0.003,
      )
      @testkit.assert_golden(
        generic_theoretical.fair_clean_price(),
        specialized_theoretical.fair_clean_price(),
        atol=1.0e-13,
        rtol=0.0,
      )
      let generic_market = fixture.asset_swap(generic, market_prices[i], 0.0)
      let specialized_market = fixture.asset_swap(
        specialized,
        market_prices[i],
        0.0,
      )
      @testkit.assert_golden(
        generic_market.fair_spread(),
        specialized_market.fair_spread(),
        atol=1.0e-13,
        rtol=0.0,
      )
    }
  })
}

///|
fn assert_zero_zspread_prices(generic : Bool) -> Unit raise {
  with_asset_swap_bond_cases(fixture => {
    let curve = fixture.curve.get()
    let bonds = fixture.bond_cases(generic)
    let frequencies : Array[@time.Frequency] = [
      Annual,
      Annual,
      Semiannual,
      Semiannual,
      Annual,
      Annual,
      Annual,
      Annual,
    ]
    for i, bond in bonds {
      // Both original tests use the first fixed bond's settlement for floaters.
      let settlement_date = if i == 2 || i == 3 {
        bonds[0].settlement_date()
      } else {
        bond.settlement_date()
      }
      let implied_value = bond.clean_price()
      let clean_price = @bonds.BondFunctions::cleanPrice_z_spread(
        bond,
        curve,
        0.0,
        @curvebase.Continuous,
        frequencies[i],
        settlement_date~,
      )
      @testkit.assert_golden(implied_value, clean_price, atol=1.0e-13, rtol=0.0)
    }
  })
}

///|
test "assetswap.cpp::testZSpread" {
  assert_zero_zspread_prices(false)
}

///|
test "assetswap.cpp::testZSpreadWithGenericBond" {
  assert_zero_zspread_prices(true)
}
