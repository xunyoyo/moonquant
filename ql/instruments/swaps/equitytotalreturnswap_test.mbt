// Ported from QuantLib v1.44 test-suite/equitytotalreturnswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Marcin Rybacki

///|
struct EquitySwapMarket {
  calendar : @time.Calendar
  day_counter : @time.DayCounter
  equity : @indexes.EquityIndex
  libor : @indexes.IborIndex
  sofr : @indexes.OvernightIndex
  interest : &@yield.YieldTermStructure
  engine : @swap.DiscountingSwapEngine
}

///|
fn with_equity_swap_market(
  run : (EquitySwapMarket) -> Unit raise,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(
        @calendars.UnitedStates::new(
          market=@calendars.UnitedStatesMarket::GovernmentBond,
        ),
      ),
    )
    let today = calendar.adjust(@time.Date::new(2023, 1, 27))
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let interest : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.0375, day_counter,
    )
    let dividend : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.005, day_counter,
    )
    let interest_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    interest_handle.link_to(Some(interest))
    let dividend_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    dividend_handle.link_to(Some(dividend))
    let equity = @indexes.EquityIndex::new(
      "eqIndex",
      calendar,
      @currencies.usd_currency(),
      interest=interest_handle,
      dividend=dividend_handle,
      spot=@quotes.make_quote_handle(8700.0),
    )
    let libor = @ibor.USDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=interest_handle,
    ).as_ibor_index()
    let sofr = @ibor.Sofr::new(forwarding=interest_handle).as_overnight_index()
    let indexes : Array[&@curvebase.Index] = [equity, libor, sofr]
    let manager = @curvebase.IndexManager::instance()
    let histories = indexes.map(index => {
      manager.get_history(@curvebase.Index::name(index))
    })
    defer (for i, index in indexes {
      manager.set_history(@curvebase.Index::name(index), histories[i])
    })
    for index in indexes {
      @curvebase.Index::clear_fixings(index)
    }
    @curvebase.Index::add_fixing(equity, @time.Date::new(2023, 1, 5), 9010.0)
    @curvebase.Index::add_fixing(equity, today, 8690.0)
    @curvebase.Index::add_fixing(libor, @time.Date::new(2023, 1, 3), 0.035)
    let sofr_fixings = [
      (3, 0.03),
      (4, 0.031),
      (5, 0.031),
      (6, 0.031),
      (9, 0.032),
      (10, 0.033),
      (11, 0.033),
      (12, 0.033),
      (13, 0.033),
      (17, 0.033),
      (18, 0.034),
      (19, 0.034),
      (20, 0.034),
      (23, 0.034),
      (24, 0.034),
      (25, 0.034),
      (26, 0.034),
    ]
    for fixing in sofr_fixings {
      let (day, rate) = fixing
      @curvebase.Index::add_fixing(sofr, @time.Date::new(2023, 1, day), rate)
    }
    let engine = @swap.DiscountingSwapEngine::new(
      discount_curve=interest_handle,
    )
    run({ calendar, day_counter, equity, libor, sofr, interest, engine, })
  })
}

///|
fn equity_swap_schedule(
  calendar : @time.Calendar,
  start : @time.Date,
  end : @time.Date,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(end)
  .with_tenor(@time.Period::new(3, @time.Months))
  .with_calendar(calendar)
  .with_convention(@time.Following)
  .backwards()
  .build()
}

///|
fn make_equity_swap(
  market : EquitySwapMarket,
  type_ : @swap.SwapType,
  schedule : @schedules.Schedule,
  overnight : Bool,
  margin : Double,
  gearing~ : Double = 1.0,
  payment_delay~ : Int32 = 0,
  nominal~ : Double = 1.0e7,
) -> @swaps.EquityTotalReturnSwap raise @base.QlError {
  let payment_calendar = schedule.calendar()
  let swap = if overnight {
    @swaps.EquityTotalReturnSwap::with_overnight_index(
      type_,
      nominal,
      schedule,
      market.equity,
      market.sofr,
      market.day_counter,
      margin,
      gearing~,
      payment_calendar~,
      payment_convention=@time.Following,
      payment_delay~,
    )
  } else {
    @swaps.EquityTotalReturnSwap::new(
      type_,
      nominal,
      schedule,
      market.equity,
      market.libor,
      market.day_counter,
      margin,
      gearing~,
      payment_calendar~,
      payment_convention=@time.Following,
      payment_delay~,
    )
  }
  @swap.set_swap_pricing_engine(swap, market.engine)
  swap
}

///|
fn equity_swap_test_cases(
  calendar : @time.Calendar,
) -> Array[(@swap.SwapType, @schedules.Schedule, Bool, Double, Double, Int32)] raise @base.QlError {
  let regular = equity_swap_schedule(
    calendar,
    @time.Date::new(2023, 1, 5),
    @time.Date::new(2023, 4, 5),
  )
  let delayed = equity_swap_schedule(
    calendar,
    @time.Date::new(2023, 1, 31),
    @time.Date::new(2023, 4, 30),
  )
  [
    (@swap.Receiver, regular, false, 0.0, 1.0, 0),
    (@swap.Payer, regular, false, 0.01, 1.0, 0),
    (@swap.Payer, regular, false, 0.0, 0.0, 0),
    (@swap.Receiver, delayed, false, -0.005, 1.0, 2),
    (@swap.Receiver, regular, true, 0.0, 1.0, 0),
    (@swap.Payer, regular, true, 0.01, 1.0, 0),
    (@swap.Receiver, delayed, true, -0.005, 1.0, 2),
  ]
}

///|
test "equitytotalreturnswap.cpp::testFairMargin" {
  with_equity_swap_market(market => {
    for row in equity_swap_test_cases(market.calendar) {
      let (type_, schedule, overnight, margin, gearing, payment_delay) = row
      let swap = make_equity_swap(
        market,
        type_,
        schedule,
        overnight,
        margin,
        gearing~,
        payment_delay~,
      )
      let par_swap = make_equity_swap(
        market,
        type_,
        schedule,
        overnight,
        swap.fairMargin(),
        gearing~,
        payment_delay~,
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(par_swap),
        0.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "equitytotalreturnswap.cpp::testErrorWhenNegativeNominal" {
  with_equity_swap_market(market => {
    let schedule = equity_swap_schedule(
      market.calendar,
      @time.Date::new(2023, 1, 5),
      @time.Date::new(2023, 4, 5),
    )
    let result = Ok(
      make_equity_swap(
        market,
        @swap.Receiver,
        schedule,
        false,
        0.0,
        nominal=-1.0e7,
      ),
    ) catch {
      error => Err(error)
    }
    assert_true(
      result is Err(@base.QlError::Requirement("Nominal cannot be negative")),
    )
  })
}

///|
test "equitytotalreturnswap.cpp::testErrorWhenNoPaymentCalendar" {
  with_equity_swap_market(market => {
    let schedule = @schedules.Schedule::new(
      @time.Date::new(2023, 1, 5),
      @time.Date::new(2023, 4, 5),
      @time.Period::new(3, @time.Months),
      @time.Calendar::new(),
      @time.Unadjusted,
      @time.Unadjusted,
      @time.Backward,
      false,
    )
    let result = Ok(
      make_equity_swap(market, @swap.Receiver, schedule, false, 0.0),
    ) catch {
      error => Err(error)
    }
    assert_true(
      result
      is Err(@base.QlError::Requirement("Calendar in schedule cannot be empty")),
    )
  })
}

///|
test "equitytotalreturnswap.cpp::testEquityLegNPV" {
  with_equity_swap_market(market => {
    let start = @time.Date::new(2023, 1, 5)
    let end = @time.Date::new(2023, 4, 5)
    let schedule = equity_swap_schedule(market.calendar, start, end)
    let swap = make_equity_swap(market, @swap.Receiver, schedule, false, 0.0)
    let equity = swap.equityIndex()
    let discount = @yield.YieldTermStructure::discount(market.interest, end)
    let expected = (equity.fixing(end) / equity.fixing(start) - 1.0) *
      swap.nominal() *
      discount
    @testkit.assert_golden(swap.equityLegNPV(), expected, atol=1.0e-8, rtol=0.0)
  })
}

///|
fn replicate_equity_swap_leg(
  leg : @core.Leg,
  curve : &@yield.YieldTermStructure,
) -> Double raise @base.QlError {
  let mut npv = 0.0
  for cashflow in leg {
    npv += @core.CashFlow::amount(cashflow) *
      @yield.YieldTermStructure::discount(curve, @observe.Event::date(cashflow))
  }
  npv
}

///|
test "equitytotalreturnswap.cpp::testTRSNPV" {
  with_equity_swap_market(market => {
    for row in equity_swap_test_cases(market.calendar) {
      let (type_, schedule, overnight, margin, gearing, payment_delay) = row
      let swap = make_equity_swap(
        market,
        type_,
        schedule,
        overnight,
        margin,
        gearing~,
        payment_delay~,
      )
      let npv = @valuation.Instrument::npv(swap)
      let sign = if type_ == @swap.Receiver { 1.0 } else { -1.0 }
      let equity_npv = swap.equityLegNPV()
      let interest_npv = swap.interestRateLegNPV()
      @testkit.assert_golden(
        equity_npv,
        sign * replicate_equity_swap_leg(swap.equityLeg(), market.interest),
        atol=1.0e-2,
        rtol=0.0,
      )
      @testkit.assert_golden(
        interest_npv,
        -sign *
        replicate_equity_swap_leg(swap.interestRateLeg(), market.interest),
        atol=1.0e-2,
        rtol=0.0,
      )
      @testkit.assert_golden(
        npv,
        equity_npv + interest_npv,
        atol=1.0e-2,
        rtol=0.0,
      )
    }
  })
}
