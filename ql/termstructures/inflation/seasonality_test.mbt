// Ported from QuantLib v1.44 ql/termstructures/inflation/seasonality.hpp.
// Ported from QuantLib v1.44 ql/termstructures/inflation/seasonality.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Piero Del Boca
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2015 Bernd Lewerenz

///|
test "multiplicative seasonality copies factors on input and output" {
  let january = @time.Date::new(2025, 1, 1)
  let february = @time.Date::new(2025, 2, 1)
  let input = Array::make(12, 1.0)
  let model : &@inflation.MultiplicativePriceSeasonality = @inflation.MultiplicativePriceSeasonalityBase::new(
    january,
    @time.Monthly,
    input,
  )
  input[1] = 1.10
  let snapshot = model.seasonality_factors()
  snapshot[1] = 1.20
  assert_eq(model.seasonality_factor(february), 1.0)
  model.set(january, @time.Monthly, input)
  input[1] = 1.30
  assert_eq(model.seasonality_factor(february), 1.10)
}

///|
test "Kerkhof dispatches factor and inherited setter through the parent trait" {
  let january = @time.Date::new(2025, 1, 1)
  let march = @time.Date::new(2025, 3, 1)
  let factors = Array::make(12, 1.0)
  factors[1] = 1.10
  factors[2] = 0.90
  let kerkhof = @inflation.KerkhofSeasonality::new(january, factors)
  let parent_factor = fn(
    model : &@inflation.MultiplicativePriceSeasonality,
    date : @time.Date,
  ) -> Double raise @base.QlError {
    model.seasonality_factor(date)
  }
  @testkit.assert_golden(
    parent_factor(kerkhof, march),
    0.99,
    atol=1.0e-15,
    rtol=0.0,
  )
  let parent : &@inflation.MultiplicativePriceSeasonality = kerkhof
  parent.set(march, @time.Monthly, factors)
  @testkit.assert_golden(
    parent_factor(parent, january),
    1.0 / 0.99,
    atol=1.0e-15,
    rtol=0.0,
  )
}

///|
test "multi-year monthly factors wrap across the seasonality base date" {
  let base_date = @time.Date::new(2025, 1, 31)
  let factors = Array::make(24, 1.0)
  factors[23] = 1.23
  factors[1] = 1.01
  let model : &@inflation.MultiplicativePriceSeasonality = @inflation.MultiplicativePriceSeasonalityBase::new(
    base_date,
    @time.Monthly,
    factors,
  )
  assert_eq(model.seasonality_factor(@time.Date::new(2024, 12, 1)), 1.23)
  assert_eq(model.seasonality_factor(@time.Date::new(2025, 2, 1)), 1.01)
  assert_eq(model.seasonality_factor(@time.Date::new(2027, 2, 1)), 1.01)
}
