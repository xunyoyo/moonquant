// Ported from QuantLib v1.44 test-suite/equitycashflow.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Marcin Rybacki

///|
priv struct EquityCashFlowTestVars {
  today : @time.Date
  day_counter : @time.DayCounter
  notional : Double
  index : @indexes.EquityIndex
  local_interest : @observe.Handle[&@yield.YieldTermStructure]
  dividend : @observe.Handle[&@yield.YieldTermStructure]
  quanto_interest : @observe.Handle[&@yield.YieldTermStructure]
  equity_vol : @observe.Handle[&@equityfx.BlackVolTermStructure]
  fx_vol : @observe.Handle[&@equityfx.BlackVolTermStructure]
  spot : @observe.Handle[&@quotes.Quote]
  correlation : @observe.Handle[&@quotes.Quote]
}

///|
fn test_yield_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
fn test_vol_handle() -> @observe.Handle[&@equityfx.BlackVolTermStructure] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
fn test_quote_handle() -> @observe.Handle[&@quotes.Quote] {
  @observe.Handle::new(quote => @observe.Observable::node(quote))
}

///|
fn with_equity_cash_flow_vars(
  run : (EquityCashFlowTestVars) -> Unit raise,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let local_interest = test_yield_handle()
    let dividend = test_yield_handle()
    let quanto_interest = test_yield_handle()
    let equity_vol = test_vol_handle()
    let fx_vol = test_vol_handle()
    let spot = test_quote_handle()
    let correlation = test_quote_handle()
    let index = @indexes.EquityIndex::new(
      "eqIndex",
      calendar,
      @currencies.eur_currency(),
      interest=local_interest,
      dividend~,
      spot~,
    )
    let manager = @curvebase.IndexManager::instance()
    let old_history = manager.get_history(index.name())
    defer manager.set_history(index.name(), old_history)
    @curvebase.Index::clear_fixings(index)
    let jan5 = @time.Date::from_month(2023, @time.January, 5)
    let today = calendar.adjust(@time.Date::from_month(2023, @time.January, 27))
    @curvebase.Index::add_fixing(index, jan5, 9010.0)
    @curvebase.Index::add_fixing(index, today, 8690.0)
    @observe.Settings::set(evaluation_date=Some(today))
    let null_calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    local_interest.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, null_calendar, 0.0375, day_counter,
        ),
      ),
    )
    dividend.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, null_calendar, 0.005, day_counter,
        ),
      ),
    )
    quanto_interest.link_to(
      Some(
        @yield.FlatForward::with_settlement_days_rate(
          0, null_calendar, 0.001, day_counter,
        ),
      ),
    )
    equity_vol.link_to(
      Some(
        @equityfx.BlackConstantVol::new(today, null_calendar, 0.4, day_counter),
      ),
    )
    fx_vol.link_to(
      Some(
        @equityfx.BlackConstantVol::new(today, null_calendar, 0.2, day_counter),
      ),
    )
    spot.link_to(Some(@quotes.SimpleQuote::new(Some(8700.0))))
    correlation.link_to(Some(@quotes.SimpleQuote::new(Some(0.4))))
    run({
      today,
      day_counter,
      notional: 1.0e7,
      index,
      local_interest,
      dividend,
      quanto_interest,
      equity_vol,
      fx_vol,
      spot,
      correlation,
    })
  })
}

///|
fn make_equity_cash_flow(
  vars : EquityCashFlowTestVars,
  start : @time.Date,
  end : @time.Date,
  use_pricer~ : Bool = true,
) -> EquityCashFlow raise @base.QlError {
  let cash_flow = EquityCashFlow::new(
    vars.notional,
    vars.index,
    start,
    end,
    end,
  )
  if use_pricer {
    let pricer = EquityQuantoCashFlowPricer::new(
      vars.quanto_interest,
      vars.equity_vol,
      vars.fx_vol,
      vars.correlation,
    )
    cash_flow.setPricer(Some(pricer))
  }
  cash_flow
}

///|
fn default_equity_cash_flow(
  vars : EquityCashFlowTestVars,
  use_pricer~ : Bool = true,
) -> EquityCashFlow raise @base.QlError {
  make_equity_cash_flow(
    vars,
    @time.Date::from_month(2023, @time.January, 5),
    @time.Date::from_month(2023, @time.April, 5),
    use_pricer~,
  )
}

///|
fn assert_equity_cash_flow_error(
  cash_flow : EquityCashFlow,
  message : String,
) -> Unit raise {
  let result = Ok(@base.ql_wrap(() => cash_flow.amount())) catch {
    error => Err(error)
  }
  match result {
    Err(@base.QlError::Requirement(actual_message)) =>
      assert_eq(actual_message, message)
    _ => assert_true(false)
  }
}

///|
fn check_quanto_correction(
  include_dividend : Bool,
  bump_data~ : Bool = false,
) -> Unit raise {
  with_equity_cash_flow_vars(vars => {
    let index = if include_dividend {
      vars.index
    } else {
      vars.index.clone(vars.local_interest, test_yield_handle(), vars.spot)
    }
    let cash_flow = EquityCashFlow::new(
      vars.notional,
      index,
      @time.Date::from_month(2023, @time.January, 5),
      @time.Date::from_month(2023, @time.April, 5),
      @time.Date::from_month(2023, @time.April, 5),
    )
    let pricer = EquityQuantoCashFlowPricer::new(
      vars.quanto_interest,
      vars.equity_vol,
      vars.fx_vol,
      vars.correlation,
    )
    cash_flow.setPricer(Some(pricer))
    if bump_data {
      let null_calendar = @time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      )
      vars.local_interest.link_to(
        Some(
          @yield.FlatForward::with_settlement_days_rate(
            0,
            null_calendar,
            0.04,
            vars.day_counter,
          ),
        ),
      )
      vars.dividend.link_to(
        Some(
          @yield.FlatForward::with_settlement_days_rate(
            0,
            null_calendar,
            0.01,
            vars.day_counter,
          ),
        ),
      )
      vars.quanto_interest.link_to(
        Some(
          @yield.FlatForward::with_settlement_days_rate(
            0,
            null_calendar,
            0.03,
            vars.day_counter,
          ),
        ),
      )
      vars.equity_vol.link_to(
        Some(
          @equityfx.BlackConstantVol::new(
            vars.today,
            null_calendar,
            0.45,
            vars.day_counter,
          ),
        ),
      )
      vars.fx_vol.link_to(
        Some(
          @equityfx.BlackConstantVol::new(
            vars.today,
            null_calendar,
            0.25,
            vars.day_counter,
          ),
        ),
      )
      vars.spot.link_to(Some(@quotes.SimpleQuote::new(Some(8710.0))))
    }
    let strike = vars.index.fixing(cash_flow.fixing_date())
    let index_start = vars.index.fixing(cash_flow.base_date())
    let time = @curvebase.TermStructure::time_from_reference(
      vars.local_interest.get(),
      cash_flow.fixing_date(),
    )
    let rf = @yield.YieldTermStructure::zero_rate(
      vars.local_interest.get(),
      time,
      @curvebase.Continuous,
    ).rate()
    let q = if include_dividend {
      @yield.YieldTermStructure::zero_rate(
        vars.dividend.get(),
        time,
        @curvebase.Continuous,
      ).rate()
    } else {
      0.0
    }
    let eq_vol = @equityfx.BlackVolTermStructure::black_vol(
      vars.equity_vol.get(),
      cash_flow.fixing_date(),
      strike,
    )
    let fx_vol = @equityfx.BlackVolTermStructure::black_vol(
      vars.fx_vol.get(),
      cash_flow.fixing_date(),
      1.0,
    )
    let rho = vars.correlation.get().value()
    let spot = @quotes.Quote::value(vars.spot.get())
    let quanto_forward = spot *
      @math.exp((rf - q - rho * eq_vol * fx_vol) * time)
    let expected_amount = (quanto_forward / index_start - 1.0) * vars.notional
    @testkit.assert_golden(
      cash_flow.amount(),
      expected_amount,
      atol=1.0e-6,
      rtol=0.0,
    )
  })
}

///|
test "equitycashflow.cpp::testSimpleEquityCashFlow" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars, use_pricer=false)
    let index_start = vars.index.fixing(cash_flow.base_date())
    let index_end = vars.index.fixing(cash_flow.fixing_date())
    let expected = (index_end / index_start - 1.0) * vars.notional
    @testkit.assert_golden(cash_flow.amount(), expected, atol=1.0e-6, rtol=0.0)
  })
}

///|
test "equitycashflow.setCouponPricerClearsPricer" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    let leg : Array[&@core.CashFlow] = [cash_flow]
    setCouponPricer(leg, None)
    assert_true(cash_flow.pricer() is None)
    let index_start = vars.index.fixing(cash_flow.base_date())
    let index_end = vars.index.fixing(cash_flow.fixing_date())
    let expected = (index_end / index_start - 1.0) * vars.notional
    @testkit.assert_golden(cash_flow.amount(), expected, atol=1.0e-6, rtol=0.0)
  })
}

///|
test "equitycashflow.indexedVisitorPreservesPricedAmount" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    let visited_amount : Ref[Double?] = Ref(None)
    let visitor = @observe.Visitor::new(fn(
      indexed_cash_flow : &IndexedCashFlowView,
    ) raise {
      visited_amount.val = Some(@core.CashFlow::amount(indexed_cash_flow))
    })
    cash_flow.accept_indexed_cash_flow(visitor)
    @testkit.assert_golden(
      visited_amount.val.unwrap(),
      cash_flow.amount(),
      atol=1.0e-6,
      rtol=0.0,
    )
  })
}

///|
test "equitycashflow.pricerBaseSupportsIndependentStateUpdates" {
  with_equity_cash_flow_vars(vars => {
    let base = EquityCashFlowPricerBase::new()
    let base_date = @time.Date::from_month(2023, @time.February, 6)
    let fixing_date = @time.Date::from_month(2023, @time.March, 6)
    base.set_index(Some(vars.index))
    base.set_base_date(base_date)
    base.set_fixing_date(fixing_date)
    base.set_growth_only_payoff(true)
    assert_eq(base.index.unwrap().name(), vars.index.name())
    assert_eq(base.base_date, base_date)
    assert_eq(base.fixing_date, fixing_date)
    assert_true(base.growth_only_payoff)
  })
}

///|
test "equitycashflow.cpp::testQuantoCorrection" {
  check_quanto_correction(true)
  check_quanto_correction(false)
  check_quanto_correction(false, bump_data=true)
}

///|
test "equitycashflow.cpp::testErrorWhenBaseDateAfterFixingDate" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = make_equity_cash_flow(
      vars,
      @time.Date::from_month(2023, @time.April, 5),
      @time.Date::from_month(2023, @time.January, 5),
    )
    assert_equity_cash_flow_error(
      cash_flow, "Fixing date cannot fall before base date.",
    )
  })
}

///|
test "equitycashflow.cpp::testErrorWhenQuantoCurveHandleIsEmpty" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    vars.quanto_interest.link_to(None)
    assert_equity_cash_flow_error(
      cash_flow, "Quanto currency term structure handle cannot be empty.",
    )
  })
}

///|
test "equitycashflow.cpp::testErrorWhenEquityVolHandleIsEmpty" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    vars.equity_vol.link_to(None)
    assert_equity_cash_flow_error(
      cash_flow, "Equity volatility term structure handle cannot be empty.",
    )
  })
}

///|
test "equitycashflow.cpp::testErrorWhenFXVolHandleIsEmpty" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    vars.fx_vol.link_to(None)
    assert_equity_cash_flow_error(
      cash_flow, "FX volatility term structure handle cannot be empty.",
    )
  })
}

///|
test "equitycashflow.cpp::testErrorWhenCorrelationHandleIsEmpty" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    vars.correlation.link_to(None)
    assert_equity_cash_flow_error(
      cash_flow, "Correlation handle cannot be empty.",
    )
  })
}

///|
test "equitycashflow.cpp::testErrorWhenInconsistentMarketDataReferenceDate" {
  with_equity_cash_flow_vars(vars => {
    let cash_flow = default_equity_cash_flow(vars)
    vars.quanto_interest.link_to(
      Some(
        @yield.FlatForward::with_rate(
          @time.Date::from_month(2023, @time.January, 26),
          0.02,
          vars.day_counter,
        ),
      ),
    )
    assert_equity_cash_flow_error(
      cash_flow, "Quanto currency term structure, equity and FX volatility need to have the same reference date.",
    )
  })
}
