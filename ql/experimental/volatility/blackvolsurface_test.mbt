// Ported from QuantLib v1.44 ql/experimental/volatility/blackvolsurface.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
struct BlackSurfaceFixture {
  base : @vol_base.VolatilityTermStructureBase
  max_date : @time.Date
  smile : @vol_base.FlatSmileSection
}

///|
impl @observe.Observable for BlackSurfaceFixture with fn node(self) {
  self.base.term_structure().node
}

///|
impl @curvebase.TermStructure for BlackSurfaceFixture with fn base(self) {
  self.base.term_structure()
}

///|
impl @curvebase.TermStructure for BlackSurfaceFixture with fn max_date(self) {
  self.max_date
}

///|
impl @vol_base.VolatilityTermStructure for BlackSurfaceFixture with fn volatility_base(
  self,
) {
  self.base
}

///|
impl @vol_base.VolatilityTermStructure for BlackSurfaceFixture with fn min_strike(
  _,
) {
  0.0
}

///|
impl @vol_base.VolatilityTermStructure for BlackSurfaceFixture with fn max_strike(
  _,
) {
  @base.QL_MAX_REAL
}

///|
impl BlackVolSurface for BlackSurfaceFixture with fn smile_section_impl(self, _) {
  self.smile
}

///|
impl BlackAtmVolCurve for BlackSurfaceFixture with fn atm_vol_impl(self, time) raise @base.QlError {
  BlackVolSurface::atm_vol_from_smile(self, time)
}

///|
impl BlackAtmVolCurve for BlackSurfaceFixture with fn atm_variance_impl(
  self,
  time,
) raise @base.QlError {
  BlackVolSurface::atm_variance_from_smile(self, time)
}

///|
test "blackvolsurface computes ATM volatility and variance from smile" {
  let reference_date = @time.Date::new(2025, 1, 2)
  let max_date = @time.Date::new(2027, 1, 2)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let fixture : &BlackVolSurface = BlackSurfaceFixture::{
    base: @vol_base.VolatilityTermStructureBase::with_reference_date(
      reference_date,
      calendar,
      @time.Following,
      day_counter~,
    ),
    max_date,
    smile: @vol_base.FlatSmileSection::with_exercise_time(
      1.0,
      0.20,
      day_counter,
      atm_level=100.0,
    ),
  }
  @testkit.assert_golden(
    BlackAtmVolCurve::atm_vol_time(fixture, 1.0),
    0.20,
    atol=1.0e-14,
    rtol=0.0,
  )
  @testkit.assert_golden(
    BlackAtmVolCurve::atm_variance_time(fixture, 1.0),
    0.04,
    atol=1.0e-14,
    rtol=0.0,
  )
}
