// Ported from QuantLib v1.44 ql/experimental/volatility/blackatmvolcurve.hpp.
// Ported from QuantLib v1.44 ql/experimental/volatility/blackatmvolcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl
// Copyright (C) 2007 Ferdinando Ametrano

///|
struct AtmCurveFixture {
  base : @vol_base.VolatilityTermStructureBase
  max_date : @time.Date
}

///|
impl @observe.Observable for AtmCurveFixture with fn node(self) {
  self.base.term_structure().node
}

///|
impl @curvebase.TermStructure for AtmCurveFixture with fn base(self) {
  self.base.term_structure()
}

///|
impl @curvebase.TermStructure for AtmCurveFixture with fn max_date(self) {
  self.max_date
}

///|
impl @vol_base.VolatilityTermStructure for AtmCurveFixture with fn volatility_base(
  self,
) {
  self.base
}

///|
impl @vol_base.VolatilityTermStructure for AtmCurveFixture with fn min_strike(_) {
  @base.QL_MIN_REAL
}

///|
impl @vol_base.VolatilityTermStructure for AtmCurveFixture with fn max_strike(_) {
  @base.QL_MAX_REAL
}

///|
impl @volatility.BlackAtmVolCurve for AtmCurveFixture with fn atm_vol_impl(_, _) {
  0.25
}

///|
impl @volatility.BlackAtmVolCurve for AtmCurveFixture with fn atm_variance_impl(
  _,
  time,
) {
  0.25 * 0.25 * time
}

///|
test "ATM curve routes date and tenor queries through the time hooks" {
  let today = @time.Date::new(2026, 1, 15)
  let year = @time.Period::new(1, Years)
  let next_year = today.add_period(year)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let curve : &@volatility.BlackAtmVolCurve = AtmCurveFixture::{
    base: @vol_base.VolatilityTermStructureBase::with_reference_date(
      today,
      calendar,
      Following,
      day_counter=dc,
    ),
    max_date: next_year,
  }
  assert_eq(curve.atm_vol_time(1.0), 0.25)
  assert_eq(curve.atm_vol(next_year), 0.25)
  assert_eq(curve.atm_vol_tenor(year), 0.25)
  assert_eq(curve.atm_variance_time(1.0), 0.0625)
  assert_eq(curve.atm_variance(next_year), 0.0625)
  assert_eq(curve.atm_variance_tenor(year), 0.0625)
  let beyond = @time.Period::new(2, Years)
  let result = Ok(curve.atm_variance_tenor(beyond)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement(_)))
  assert_eq(curve.atm_variance_tenor(beyond, extrapolate=true), 0.125)
}
