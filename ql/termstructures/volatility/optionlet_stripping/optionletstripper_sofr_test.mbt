// Ported from QuantLib v1.44 test-suite/optionletstripper.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Ferdinando Ametrano
// Copyright (C) 2007, 2008 Laurent Hoffmann
// Copyright (C) 2015, 2016 Michael von den Driesch
// Copyright (C) 2026 Kyrylo Protsenko

///|
fn stripping_sofr_market(
  flat : Bool,
  zero_vol~ : Bool = false,
) -> StrippingMarket raise @base.QlError {
  let today = @time.Date::new(2025, 4, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.UnitedStates::new(market=FederalReserve)),
  )
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let dates = [
    @time.Date::new(2025, 4, 15),
    @time.Date::new(2025, 4, 16),
    @time.Date::new(2025, 4, 28),
    @time.Date::new(2025, 5, 21),
    @time.Date::new(2025, 7, 21),
    @time.Date::new(2025, 10, 21),
    @time.Date::new(2026, 4, 21),
    @time.Date::new(2027, 4, 21),
    @time.Date::new(2028, 4, 19),
    @time.Date::new(2030, 4, 22),
    @time.Date::new(2032, 4, 21),
    @time.Date::new(2035, 4, 19),
    @time.Date::new(2037, 4, 21),
    @time.Date::new(2040, 4, 19),
    @time.Date::new(2045, 4, 19),
    @time.Date::new(2050, 4, 20),
    @time.Date::new(2055, 4, 21),
  ]
  let rates : Array[Double] = [
    3.039872, 3.082092, 3.67902, 3.791077, 4.147655, 4.498917, 4.688082, 4.486636,
    4.228873, 3.949601, 3.814579, 3.731412, 3.718794, 3.704788, 3.599069, 3.401666,
    3.221372,
  ]
  let forwarding = stripping_zero_curve(
    dates,
    rates.map(rate => rate / 100.0),
    @daycounters.Actual365Fixed::new().to_day_counter(),
    calendar,
  )
  let tenors = Array::makei(10, i => stripping_years(i + 1))
  let strikes = [0.03, 0.035, 0.04]
  let skew_bps = [4.0, 2.0, 0.0]
  let vols = @linear_algebra.Matrix::new(tenors.length(), strikes.length())
  for i in 0..<tenors.length() {
    for j in 0..<strikes.length() {
      vols[(i, j)] = if zero_vol {
        0.0
      } else if flat {
        30.0 / 10000.0
      } else {
        (25.0 + 1.5 * (i + 1).to_double() + skew_bps[j]) / 10000.0
      }
    }
  }
  let surface = stripping_surface(
    2,
    calendar,
    @time.ModifiedFollowing,
    tenors,
    strikes,
    vols,
    day_counter,
  )
  {
    today,
    calendar,
    day_counter,
    tenors,
    strikes,
    vols,
    surface,
    forwarding,
    discount: forwarding,
  }
}

///|
fn with_stripping_sofr(
  market : StrippingMarket,
  use_index : (@indexes.OvernightIndex) -> Unit raise,
) -> Unit raise {
  let index = @ibor.Sofr::new(forwarding=market.forwarding).as_overnight_index()
  let name = @curvebase.Index::name(index)
  let manager = @curvebase.IndexManager::instance()
  let saved = if manager.has_history(name) {
    Some(@curvebase.Index::time_series(index))
  } else {
    None
  }
  defer (match saved {
    Some(history) => manager.set_history(name, history)
    None => @curvebase.Index::clear_fixings(index)
  })
  @curvebase.Index::add_fixing(
    index,
    market.today,
    3.04 / 100.0,
    force_overwrite=true,
  )
  use_index(index) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
fn stripping_sofr_first(
  market : StrippingMarket,
  index : @indexes.OvernightIndex,
  payment_lag : UInt32,
  dont_throw~ : Bool = false,
) -> @optionlet_stripping.OptionletStripper1 raise @base.QlError {
  @optionlet_stripping.OptionletStripper1::new(
    market.surface,
    index.as_ibor_index(),
    accuracy=1.0e-6,
    max_iterations=100U,
    discount=market.forwarding,
    volatility_type=@volatility.Normal,
    displacement=0.0,
    dont_throw~,
    optionlet_frequency=stripping_months(3),
    payment_lag~,
  )
}

///|
fn stripping_sofr_leg(
  market : StrippingMarket,
  index : @indexes.OvernightIndex,
  tenor : @time.Period,
  payment_lag : Int32,
  explicit_payment_calendar~ : Bool,
) -> @cashflows.Leg raise {
  let start_date = @time.Date::new(2025, 4, 17)
  let convention = @time.ModifiedFollowing
  let end_date = market.calendar.advance_period(start_date, tenor, convention~)
  let schedule = @schedules.Schedule::new(
    start_date,
    end_date,
    stripping_months(3),
    market.calendar,
    convention,
    convention,
    @time.Forward,
    false,
  )
  let leg = @coupons.OvernightLeg::new(schedule, index)
    .withNotional(1.0)
    .withPaymentAdjustment(convention)
    .withPaymentLag(payment_lag)
    .withCouponPricer(@coupons.CompoundingOvernightIndexedCouponPricer::new())
  if explicit_payment_calendar {
    ignore(leg.withPaymentCalendar(market.calendar))
  }
  leg.build()
}

///|
fn check_sofr_stripping_prices(flat : Bool, payment_lag : UInt32) -> Unit raise {
  let market = stripping_sofr_market(flat)
  with_stripping_sofr(market, index => {
    let first = stripping_sofr_first(market, index, payment_lag)
    let engine = @capfloor_engine.BachelierCapFloorEngine::new(
      market.forwarding,
      stripping_adapter(first, extrapolate=false),
    )
    let reference_date = @curvebase.TermStructure::reference_date(
      market.surface,
    )
    for i in 0..<market.tenors.length() {
      let leg = stripping_sofr_leg(
        market,
        index,
        market.tenors[i],
        payment_lag.reinterpret_as_int(),
        explicit_payment_calendar=false,
      )
      for j in 0..<market.strikes.length() {
        let strike = market.strikes[j]
        let stripped = @capfloor_engine.Cap::new(leg, [strike])
        stripped.set_pricing_engine(engine)
        let actual = @valuation.Instrument::npv(stripped)
        let vol = @optionlet.ConstantOptionletVolatility::with_reference_date_quote(
          reference_date,
          market.calendar,
          @time.ModifiedFollowing,
          @quotes.make_quote_handle(market.vols[(i, j)]),
          market.day_counter,
          volatility_type=@volatility.Normal,
        )
        let handle : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(value => {
            @observe.Observable::node(value)
          },
        )
        handle.link_to(Some(vol))
        let quoted_engine = @capfloor_engine.BachelierCapFloorEngine::new(
          market.forwarding,
          handle,
        )
        let cap = @capfloor_engine.Cap::new(leg, [strike])
        cap.set_pricing_engine(quoted_engine)
        @testkit.assert_golden(
          actual,
          @valuation.Instrument::npv(cap),
          atol=STRIPPING_TOLERANCE,
          rtol=0.0,
        )
      }
    }
  })
}

///|
fn check_sofr_stripping_atm_prices(
  flat : Bool,
  payment_lag : UInt32,
) -> Unit raise {
  let market = stripping_sofr_market(flat)
  with_stripping_sofr(market, index => {
    let atm_vols = Array::makei(market.tenors.length(), i => {
      if flat {
        market.vols[(i, 1)]
      } else {
        market.vols[(i, 1)] + 0.0001
      }
    })
    let curve = stripping_atm_curve(
      2,
      market.calendar,
      @time.ModifiedFollowing,
      market.tenors,
      atm_vols,
      market.day_counter,
    )
    let first = stripping_sofr_first(market, index, payment_lag)
    let second = @optionlet_stripping.OptionletStripper2::new(first, curve)
    let engine = @capfloor_engine.BachelierCapFloorEngine::new(
      market.forwarding,
      stripping_adapter(second),
    )
    let strikes = second.atmCapFloorStrikes()
    let prices = second.atmCapFloorPrices()
    if flat {
      let first_uncovered_smile = @optionlet_stripping.StrippedOptionletBase::checked_optionlet_strikes(
        second, 4,
      )
      assert_false(
        first_uncovered_smile
        .iter()
        .any(strike => (strike - strikes[0]).abs() < 1.0e-12),
      )
    }
    for i in 0..<market.tenors.length() {
      let leg = stripping_sofr_leg(
        market,
        index,
        market.tenors[i],
        payment_lag.reinterpret_as_int(),
        explicit_payment_calendar=true,
      )
      let cap = @capfloor_engine.CapFloor::with_strikes(Cap, leg, [strikes[i]])
      @testkit.assert_golden(
        stripping_price(cap, engine),
        prices[i],
        atol=1.0e-6,
        rtol=0.0,
      )
    }
  })
}

///|
test "optionletstripper.cpp::testFlatTermVolatilityStripping1SofrPaymentLag" {
  @testkit.with_saved_settings(() => check_sofr_stripping_prices(true, 2U))
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping1SofrPaymentLag" {
  @testkit.with_saved_settings(() => check_sofr_stripping_prices(false, 2U))
}

///|
test "optionletstripper.cpp::testFlatTermVolatilityStripping2SofrPaymentLag" {
  @testkit.with_saved_settings(() => check_sofr_stripping_atm_prices(true, 2U))
}

///|
test "optionletstripper.cpp::testTermVolatilityStripping2SofrPaymentLag" {
  @testkit.with_saved_settings(() => check_sofr_stripping_atm_prices(false, 2U))
}

///|
test "optionletstripper.cpp::testOptionletStripper2AdjustsZeroBaseVolatility" {
  @testkit.with_saved_settings(() => {
    let market = stripping_sofr_market(true, zero_vol=true)
    with_stripping_sofr(market, index => {
      let first = stripping_sofr_first(market, index, 2U, dont_throw=true)
      let curve = stripping_atm_curve(
        2,
        market.calendar,
        @time.ModifiedFollowing,
        market.tenors,
        Array::make(market.tenors.length(), 0.05),
        market.day_counter,
      )
      let second = @optionlet_stripping.OptionletStripper2::new(first, curve)
      for spread in second.spreadsVol() {
        assert_true(spread > 0.0)
      }
    })
  })
}
