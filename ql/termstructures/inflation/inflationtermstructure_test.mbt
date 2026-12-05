// Ported from QuantLib v1.44 ql/termstructures/inflationtermstructure.hpp.
// Ported from QuantLib v1.44 ql/termstructures/inflationtermstructure.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2009 Chris Kenyon

///|
priv struct TestInflationCurve {
  state : @inflation.InflationTermStructureBase
  last_date : @time.Date
}

///|
impl @observe.Observable for TestInflationCurve with fn node(self) {
  self.state.term_structure().node
}

///|
impl @curvebase.TermStructure for TestInflationCurve with fn base(self) {
  self.state.term_structure()
}

///|
impl @curvebase.TermStructure for TestInflationCurve with fn max_date(self) {
  self.last_date
}

///|
impl @inflation.InflationTermStructure for TestInflationCurve with fn inflation_base(
  self,
) {
  self.state
}

///|
impl @inflation.ZeroInflationTermStructure for TestInflationCurve with fn zero_rate_impl(
  _,
  time,
) {
  time
}

///|
impl @inflation.YoYInflationTermStructure for TestInflationCurve with fn yoy_rate_impl(
  _,
  time,
) {
  time
}

///|
test "inflation periods and interpolation use the requested day counter" {
  let first = @time.Date::new(2024, 2, 21)
  let second = @time.Date::new(2024, 3, 15)
  let (start, end) = @inflation.inflation_period(first, @time.Monthly)
  assert_eq(start, @time.Date::new(2024, 2, 1))
  assert_eq(end, @time.Date::new(2024, 2, 29))
  let (quarter_start, quarter_end) = @inflation.inflation_period(
    first,
    @time.Quarterly,
  )
  assert_eq(quarter_start, @time.Date::new(2024, 1, 1))
  assert_eq(quarter_end, @time.Date::new(2024, 3, 31))
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  assert_eq(
    @inflation.inflation_year_fraction(
      @time.Monthly,
      true,
      counter,
      first,
      second,
    ),
    23.0 / 365.0,
  )
  assert_eq(
    @inflation.inflation_year_fraction(
      @time.Monthly,
      false,
      counter,
      first,
      second,
    ),
    29.0 / 365.0,
  )
}

///|
test "lagged zero and YoY interpolation use their original date weights" {
  let january = @time.Date::new(2025, 1, 1)
  let march = @time.Date::new(2025, 3, 15)
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let state = @inflation.InflationTermStructureBase::with_reference_date(
    january,
    january,
    @time.Monthly,
    day_counter=counter,
  )
  let curve = TestInflationCurve::{ state, last_date: march, }
  let zero : &@inflation.ZeroInflationTermStructure = curve
  let yoy : &@inflation.YoYInflationTermStructure = curve
  let lag = @time.Period::new(1, @time.Months)
  @testkit.assert_golden(
    zero.zero_rate_with_lag(march, lag, force_linear_interpolation=true),
    73.0 / 365.0,
    atol=1.0e-15,
    rtol=0.0,
  )
  @testkit.assert_golden(
    yoy.yoy_rate_with_lag(march, lag, force_linear_interpolation=true),
    45.0 / 365.0,
    atol=1.0e-15,
    rtol=0.0,
  )
  assert_eq(
    zero.zero_rate_with_lag(march, @time.Period::new(-1, @time.Days)),
    zero.zero_rate(march),
  )
  assert_eq(yoy.yoy_rate_with_lag(march, lag), 31.0 / 365.0)
}

///|
test "inflation range checks use the base date and enforce the upper bound" {
  let january = @time.Date::new(2025, 1, 1)
  let march = @time.Date::new(2025, 3, 1)
  let april = @time.Date::new(2025, 4, 1)
  let state = @inflation.InflationTermStructureBase::with_reference_date(
    march,
    january,
    @time.Monthly,
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let curve : &@inflation.ZeroInflationTermStructure = TestInflationCurve::{
    state,
    last_date: march,
  }
  assert_eq(curve.zero_rate(january), -59.0 / 365.0)
  assert_eq(curve.zero_rate_time(-59.0 / 365.0), -59.0 / 365.0)
  let before_base = Ok(curve.zero_rate_time(-1.0, extrapolate=true)) catch {
    error => Err(error)
  }
  assert_true(before_base is Err(@base.QlError::Requirement(_)))
  let after_max = Ok(curve.zero_rate(april)) catch { error => Err(error) }
  assert_true(after_max is Err(@base.QlError::Requirement(_)))
  @curvebase.TermStructure::enable_extrapolation(curve)
  assert_eq(curve.zero_rate(april), 31.0 / 365.0)
}

///|
test "curve attachment preserves Kerkhof correction and time queries bypass seasonality" {
  let january = @time.Date::new(2025, 1, 1)
  let march = @time.Date::new(2025, 3, 1)
  let maturity = @time.Date::new(2026, 3, 1)
  let factors = Array::make(12, 1.0)
  factors[1] = 1.10
  factors[2] = 0.90
  let model = @inflation.KerkhofSeasonality::new(january, factors)
  let state = @inflation.InflationTermStructureBase::with_reference_date(
    march,
    march,
    @time.Monthly,
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    seasonality=model,
    base_rate=0.02,
  )
  let concrete = TestInflationCurve::{ state, last_date: maturity, }
  let curve : &@inflation.InflationTermStructure = concrete
  let zero : &@inflation.ZeroInflationTermStructure = concrete
  let yoy : &@inflation.YoYInflationTermStructure = concrete
  assert_eq(curve.base_rate(), 0.02)
  @testkit.assert_golden(zero.zero_rate(maturity), 0.98, atol=1.0e-15, rtol=0.0)
  assert_eq(zero.zero_rate_time(1.0), 1.0)
  let unsupported = Ok(yoy.yoy_rate(maturity)) catch { error => Err(error) }
  assert_true(unsupported is Err(@base.QlError::Failure(_)))
  let node = @observe.Observable::node(curve)
  let revision = node.changed_at()
  curve.set_seasonality(None)
  assert_true(node.changed_at() > revision)
  assert_false(curve.has_seasonality())
  assert_eq(yoy.yoy_rate(maturity), 1.0)
}
