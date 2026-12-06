// Ported from QuantLib v1.44 test-suite/equityindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Marcin Rybacki

///|
priv struct EquityIndexFixture {
  today : @time.Date
  calendar : @time.Calendar
  index : @indexes.EquityIndex
  interest : @observe.Handle[&@yield.YieldTermStructure]
  dividend : @observe.Handle[&@yield.YieldTermStructure]
  spot : &@quotes.Quote
  spot_handle : @observe.Handle[&@quotes.Quote]
}

///|
fn test_equity_curve_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
fn test_equity_quote_handle() -> @observe.Handle[&@quotes.Quote] {
  @observe.Handle::new(quote => @observe.Observable::node(quote))
}

///|
fn with_equity_index_fixture(
  run : (EquityIndexFixture) -> Unit raise,
  add_todays_fixing~ : Bool = true,
) -> Unit raise {
  @testkit.with_saved_settings(() => {
    let calendar_impl : &@time.CalendarImpl = @calendars.TARGET::new()
    let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let interest = test_equity_curve_handle()
    let dividend = test_equity_curve_handle()
    let spot_handle = test_equity_quote_handle()
    let index = @indexes.EquityIndex::new(
      "eqIndex",
      calendar,
      @currencies.eur_currency(),
      interest~,
      dividend~,
      spot=spot_handle,
    )
    let manager = @curvebase.IndexManager::instance()
    let history = manager.get_history(index.name())
    defer manager.set_history(index.name(), history)
    @curvebase.Index::clear_fixings(index)
    let today = calendar.adjust(@time.Date::from_month(2023, @time.January, 27))
    if add_todays_fixing {
      @curvebase.Index::add_fixing(index, today, 8690.0)
    }
    @observe.Settings::set(evaluation_date=Some(today))
    let interest_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.03,
      day_counter,
    )
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.01,
      day_counter,
    )
    interest.link_to(Some(interest_curve))
    dividend.link_to(Some(dividend_curve))
    let spot : &@quotes.Quote = @quotes.SimpleQuote::new(Some(8700.0))
    spot_handle.link_to(Some(spot))
    run({ today, calendar, index, interest, dividend, spot, spot_handle, })
  })
}

///|
fn equity_forecast_date() -> @time.Date raise @base.QlError {
  @time.Date::from_month(2030, @time.May, 20)
}

///|
test "equityindex.cpp::testTodaysFixing" {
  with_equity_index_fixture(vars => {
    @testkit.assert_golden(
      vars.index.fixing(vars.today),
      8690.0,
      atol=1.0e-8,
      rtol=0.0,
    )
    @testkit.assert_golden(
      vars.index.fixing(vars.today, forecast_todays_fixing=true),
      8700.0,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "equityindex.cpp::testTodaysFixingWithSpotAsProxy" {
  with_equity_index_fixture(
    vars => {
      @testkit.assert_golden(
        vars.index.fixing(vars.today),
        8700.0,
        atol=1.0e-8,
        rtol=0.0,
      )
    },
    add_todays_fixing=false,
  )
}

///|
test "equityindex.cpp::testFixingForecast" {
  with_equity_index_fixture(vars => {
    let date = equity_forecast_date()
    let actual = vars.index.fixing(date)
    let expected = @quotes.Quote::value(vars.spot_handle.get()) *
      @yield.YieldTermStructure::discount(vars.dividend.get(), date) /
      @yield.YieldTermStructure::discount(vars.interest.get(), date)
    @testkit.assert_golden(actual, expected, atol=1.0e-8, rtol=0.0)
  })
}

///|
test "equityindex.cpp::testFixingForecastWithoutDividend" {
  with_equity_index_fixture(vars => {
    let date = equity_forecast_date()
    let ex_div = vars.index.clone(
      vars.interest,
      test_equity_curve_handle(),
      vars.spot_handle,
    )
    let actual = ex_div.fixing(date)
    let expected = @quotes.Quote::value(vars.spot_handle.get()) /
      @yield.YieldTermStructure::discount(vars.interest.get(), date)
    @testkit.assert_golden(actual, expected, atol=1.0e-8, rtol=0.0)
  })
}

///|
test "equityindex.cpp::testFixingForecastWithoutSpot" {
  with_equity_index_fixture(vars => {
    let date = equity_forecast_date()
    let ex_spot = vars.index.clone(
      vars.interest,
      vars.dividend,
      test_equity_quote_handle(),
    )
    let actual = ex_spot.fixing(date)
    let expected = @curvebase.Index::past_fixing(ex_spot, vars.today) *
      @yield.YieldTermStructure::discount(vars.dividend.get(), date) /
      @yield.YieldTermStructure::discount(vars.interest.get(), date)
    @testkit.assert_golden(actual, expected, atol=1.0e-8, rtol=0.0)
  })
}

///|
test "equityindex.cpp::testFixingForecastWithoutSpotAndHistoricalFixing" {
  with_equity_index_fixture(
    vars => {
      let date = equity_forecast_date()
      let ex_spot = vars.index.clone(
        vars.interest,
        vars.dividend,
        test_equity_quote_handle(),
      )
      let result = Ok(ex_spot.fixing(date)) catch { error => Err(error) }
      assert_true(
        result
        is Err(
          @base.QlError::Requirement(
            "Cannot forecast equity index, missing both spot and historical index",
          ),
        ),
      )
    },
    add_todays_fixing=false,
  )
}

///|
test "equityindex.cpp::testSpotChange" {
  with_equity_index_fixture(vars => {
    let new_spot : &@quotes.Quote = @quotes.SimpleQuote::new(Some(9000.0))
    vars.spot_handle.link_to(Some(new_spot))
    @testkit.assert_golden(
      @quotes.Quote::value(vars.index.spot().get()),
      @quotes.Quote::value(new_spot),
      atol=1.0e-8,
      rtol=0.0,
    )
    vars.spot_handle.link_to(Some(vars.spot))
    @testkit.assert_golden(
      @quotes.Quote::value(vars.index.spot().get()),
      @quotes.Quote::value(vars.spot),
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}

///|
test "equityindex.cpp::testErrorWhenInvalidFixingDate" {
  with_equity_index_fixture(vars => {
    let date = @time.Date::from_month(2023, @time.January, 1)
    let result = Ok(vars.index.fixing(date)) catch { error => Err(error) }
    assert_true(
      result
      is Err(
        @base.QlError::Requirement("Fixing date January 1st, 2023 is not valid"),
      ),
    )
  })
}

///|
test "equityindex.cpp::testErrorWhenFixingMissing" {
  with_equity_index_fixture(vars => {
    let date = @time.Date::from_month(2023, @time.January, 2)
    let result = Ok(vars.index.fixing(date)) catch { error => Err(error) }
    assert_true(
      result
      is Err(
        @base.QlError::Failure("Missing eqIndex fixing for January 2nd, 2023"),
      ),
    )
  })
}

///|
test "equityindex.cpp::testErrorWhenInterestHandleMissing" {
  with_equity_index_fixture(vars => {
    let date = equity_forecast_date()
    let index = vars.index.clone(
      test_equity_curve_handle(),
      test_equity_curve_handle(),
      test_equity_quote_handle(),
    )
    let result = Ok(index.fixing(date)) catch { error => Err(error) }
    assert_true(
      result
      is Err(
        @base.QlError::Requirement(
          "null interest rate term structure set to this instance of eqIndex",
        ),
      ),
    )
  })
}

///|
test "equityindex.cpp::testFixingObservability" {
  with_equity_index_fixture(vars => {
    let name = "observableEquityIndex"
    let manager = @curvebase.IndexManager::instance()
    let history = manager.get_history(name)
    defer manager.set_history(name, history)
    let currency = @currencies.eur_currency()
    let i1 = @indexes.EquityIndex::new(name, vars.calendar, currency)
    @curvebase.Index::clear_fixings(i1)
    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(i1))
    let before = observer.verify()
    let i2 : &@curvebase.Index = @indexes.EquityIndex::new(
      name,
      vars.calendar,
      currency,
    )
    @curvebase.Index::add_fixing(i2, vars.today, 100.0)
    assert_true(observer.verify() > before)
  })
}

///|
test "equityindex.cpp::testNoErrorIfTodayIsNotBusinessDay" {
  with_equity_index_fixture(vars => {
    let today = @time.Date::from_month(2023, @time.January, 28)
    let date = equity_forecast_date()
    @observe.Settings::set(evaluation_date=Some(today))
    let _ex_spot = vars.index.clone(
      vars.interest,
      vars.dividend,
      test_equity_quote_handle(),
    )
    // The source asserts on the original instance after constructing the clone.
    ignore(vars.index.fixing(date))
  })
}

///|
struct FixedEquityForecast {
  value : Double
}

///|
impl @indexes.EquityIndexForecast for FixedEquityForecast with fn forecast_fixing(
  self,
  _,
  _,
) {
  self.value
}

///|
test "equity fixing dispatches a custom forecast through Index" {
  with_equity_index_fixture(vars => {
    let forecast : &@indexes.EquityIndexForecast = FixedEquityForecast::{
      value: 9000.0,
    }
    let equity = @indexes.EquityIndex::new(
      vars.index.name(),
      vars.calendar,
      vars.index.currency(),
      forecast~,
    )
    assert_true(equity.equity_interest_rate_curve().empty())
    let index : &@curvebase.Index = equity
    assert_eq(@curvebase.Index::fixing(index, equity_forecast_date()), 9000.0)
    assert_eq(
      @curvebase.Index::fixing(index, vars.today, forecast_todays_fixing=true),
      9000.0,
    )
    assert_eq(@curvebase.Index::fixing(index, vars.today), 8690.0)
  })
}

///|
struct SpreadEquityForecast {
  spread : Double
}

///|
impl @indexes.EquityIndexForecast for SpreadEquityForecast with fn forecast_fixing(
  self,
  index,
  date,
) raise @base.QlError {
  index.default_forecast_fixing(date) + self.spread
}

///|
test "equity forecast override can call the default forecast on the same index" {
  with_equity_index_fixture(vars => {
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      vars.today,
      0.0,
      day_counter,
    )
    vars.interest.link_to(Some(curve))
    let forecast : &@indexes.EquityIndexForecast = SpreadEquityForecast::{
      spread: 10.0,
    }
    let equity = @indexes.EquityIndex::new(
      vars.index.name(),
      vars.calendar,
      vars.index.currency(),
      interest=vars.interest,
      spot=vars.spot_handle,
      forecast~,
    )
    let date = equity_forecast_date()
    let index : &@curvebase.Index = equity
    assert_eq(equity.default_forecast_fixing(date), 8700.0)
    assert_eq(equity.forecast_fixing(date), 8710.0)
    assert_eq(@curvebase.Index::fixing(index, date), 8710.0)
  })
}

///|
test "equity clone accepts read-only views and shares their live links" {
  with_equity_index_fixture(vars => {
    let date = equity_forecast_date()
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      vars.today,
      0.02,
      day_counter,
    )
    let dividend = test_equity_curve_handle()
    dividend.link_to(Some(dividend_curve))
    let clone = vars.index.clone(
      vars.index.equity_interest_rate_curve(),
      dividend,
      vars.index.spot(),
    )
    let dividend_discount = @yield.YieldTermStructure::discount(
      dividend_curve, date,
    )
    let initial_interest_discount = @yield.YieldTermStructure::discount(
      vars.interest.get(),
      date,
    )
    @testkit.assert_golden(
      clone.fixing(date),
      8700.0 * dividend_discount / initial_interest_discount,
      atol=1.0e-8,
      rtol=0.0,
    )
    let interest_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      vars.today,
      0.05,
      day_counter,
    )
    vars.interest.link_to(Some(interest_curve))
    let interest_discount = @yield.YieldTermStructure::discount(
      interest_curve, date,
    )
    @testkit.assert_golden(
      clone.fixing(date),
      8700.0 * dividend_discount / interest_discount,
      atol=1.0e-8,
      rtol=0.0,
    )
    let spot : &@quotes.Quote = @quotes.SimpleQuote::new(Some(9100.0))
    vars.spot_handle.link_to(Some(spot))
    @testkit.assert_golden(
      clone.fixing(date),
      9100.0 * dividend_discount / interest_discount,
      atol=1.0e-8,
      rtol=0.0,
    )
  })
}
