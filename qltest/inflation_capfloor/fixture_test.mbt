// Ported from QuantLib v1.44 test-suite/inflationcapfloor.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl
// Copyright (C) 2004, 2005, 2006, 2007, 2008 StatPro Italia srl
// Copyright (C) 2009 Chris Kenyon

///|
fn months(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Months)
}

///|
fn years(n : Int32) -> @time.Period {
  @time.Period::new(n, @time.Years)
}

///|
fn date(
  day : Int32,
  month : Int32,
  year : Int32,
) -> @time.Date raise @base.QlError {
  @time.Date::new(year, month, day)
}

///|
fn set_date(
  day : Int32,
  month : Int32,
  year : Int32,
) -> @time.Date raise @base.QlError {
  let today = date(day, month, year)
  @observe.Settings::set(evaluation_date=Some(today))
  today
}

///|
fn with_inflation_test_settings(action : () -> Unit raise) -> Unit raise {
  let index_manager = @curvebase.IndexManager::instance()
  defer index_manager.clear_histories()
  @observe.with_saved_settings(action)
}

///|
fn uk_rpi_fixings() -> Array[Double] {
  [
    189.9, 189.9, 189.6, 190.5, 191.6, 192.0, 192.2, 192.2, 192.6, 193.1, 193.3,
    193.6, 194.1, 193.4, 194.2, 195.0, 196.5, 197.7, 198.5, 198.5, 199.2, 200.1,
    200.4, 201.1, 202.7, 201.6, 203.1, 204.4, 205.4, 206.2, 207.3,
  ]
}

///|
fn uk_yoy_swap_quotes() -> Array[(Int32, Int32, Double)] {
  [
    (13, 2008, 2.95),
    (13, 2009, 2.95),
    (13, 2010, 2.93),
    (15, 2011, 2.955),
    (13, 2012, 2.945),
    (13, 2013, 2.985),
    (13, 2014, 3.01),
    (13, 2015, 3.035),
    (13, 2016, 3.055),
    (13, 2017, 3.075),
    (13, 2019, 3.105),
    (15, 2022, 3.135),
    (13, 2027, 3.155),
    (13, 2032, 3.145),
    (13, 2037, 3.145),
  ]
}

///|
fn uk_yoy_helpers(
  index : @inflation.YoYInflationIndex,
  calendar : @time.Calendar,
  dc : @time.DayCounter,
  nominal : @observe.Handle[&@yield.YieldTermStructure],
) -> Array[@curves.YearOnYearInflationSwapHelper] raise @base.QlError {
  let helpers = []
  for (day, year, rate) in uk_yoy_swap_quotes() {
    helpers.push(
      @curves.YearOnYearInflationSwapHelper::new(
        @quotes.handle_from_variant(Value(rate / 100.0)),
        months(2),
        date(day, 8, year),
        calendar,
        @time.ModifiedFollowing,
        dc,
        index,
        @inflation.Flat,
        nominal,
      ),
    )
  }
  helpers
}

///|
fn inflation_yoy_schedule(
  start : @time.Date,
  end : @time.Date,
  calendar : @time.Calendar,
) -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(start)
  .to(end)
  .with_convention(@time.Unadjusted)
  .with_calendar(calendar)
  .with_tenor(years(1))
  .backwards()
  .build()
}

///|
fn cpi_bond_nominal(
  today : @time.Date,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  handle.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
  handle
}
