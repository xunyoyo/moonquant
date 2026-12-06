// Ported from QuantLib v1.44 ql/indexes/inflationindex.hpp.
// Ported from QuantLib v1.44 ql/indexes/inflationindex.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Chris Kenyon
// Copyright (C) 2021 Ralf Konrad Eckel

///|
fn regression_zero_index(
  name : String,
) -> @inflation.ZeroInflationIndex raise @base.QlError {
  @inflation.ZeroInflationIndex::new(
    name,
    @indexes.USRegion,
    false,
    @time.Monthly,
    @time.Period::new(1, @time.Months),
    Default::default(),
  )
}

///|
test "inflation index stores fixings across a period via Index" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 3, 15)))
    let zero = regression_zero_index("Inflation fixing dispatch")
    let index : &@curvebase.Index = zero
    let first = @time.Date::new(2024, 2, 1)
    let last = @time.Date::new(2024, 2, 29)
    assert_true(zero.needs_forecast(first))
    index.add_fixing(last, 123.0)
    assert_true(index.has_historical_fixing(first))
    assert_true(index.has_historical_fixing(last))
    assert_false(zero.needs_forecast(last))
    assert_eq(index.fixing(last, forecast_todays_fixing=true), 123.0)
    assert_eq(zero.last_fixing_date(), first)
    assert_true(zero.needs_forecast(@time.Date::new(2024, 3, 1)))
    index.clear_fixings()
  })
}

///|
test "CPI uses observation month weights and skips the next fixing at period start" {
  @observe.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 6, 15)))
    let zero = regression_zero_index("Inflation interpolation weights")
    let lag = @time.Period::new(1, @time.Months)
    @curvebase.Index::add_fixing(zero, @time.Date::new(2024, 2, 1), 100.0)
    assert_eq(
      @inflation.CPI::lagged_fixing(
        zero,
        @time.Date::new(2024, 3, 1),
        lag,
        @inflation.Linear,
      ),
      100.0,
    )
    @curvebase.Index::add_fixing(zero, @time.Date::new(2024, 3, 1), 131.0)
    assert_eq(
      @inflation.CPI::lagged_fixing(
        zero,
        @time.Date::new(2024, 3, 16),
        lag,
        @inflation.Linear,
      ),
      115.0,
    )
    @curvebase.Index::clear_fixings(zero)
  })
}
