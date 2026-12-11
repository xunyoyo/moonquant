// Ported from QuantLib v1.44 ql/experimental/inflation/yoyinflationoptionletvolatilitystructure2.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
test "YoY curve extrapolates its base level and rounds its last time up to years" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2023, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let last = reference.add_days(540)
    let curve = @inflation.InterpolatedYoYOptionletVolatilityCurveBase::new(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Following,
      @daycounters.Actual360::new().to_day_counter(),
      @time.Period::new(180, @time.Days),
      @time.Monthly,
      true,
      [reference, last],
      [2.0, 5.0],
      -0.1,
      0.1,
    )
    let surface : &@inflation_volatility.YoYOptionletVolatilitySurface = curve
    assert_eq(curve.times(), [0.0, 1.5])
    assert_true(curve.nodes() == [(reference, 2.0), (last, 5.0)])
    assert_eq(surface.base_level(), 1.0)
    assert_eq(surface.volatility_time(0.5, -0.1), 3.0)
    assert_eq(surface.volatility_time(0.5, 0.1), 3.0)
    assert_true(curve.max_date_checked() == @time.Date::new(2025, 1, 2))
  })
}

///|
/// A downstream curve exposes just the prefix of pillars it has solved.
/// `*_test.mbt` is compiled as an external test package. The fixture therefore
/// exercises implementation of the product package's `pub(open)` trait from
/// outside its defining package.
pub struct SolvedPillars {
  parent : &@inflation.InterpolatedYoYOptionletVolatilityCurve
  count : Int32
}

///|
pub fn SolvedPillars::new(
  parent : &@inflation.InterpolatedYoYOptionletVolatilityCurve,
  count : Int32,
) -> SolvedPillars {
  { parent, count, }
}

///|
impl @inflation.InterpolatedYoYOptionletVolatilityCurve for SolvedPillars with fn curve_base(
  self,
) {
  self.parent.curve_base()
}

///|
impl @inflation.InterpolatedYoYOptionletVolatilityCurve for SolvedPillars with fn times(
  self,
) raise @base.QlError {
  self.parent.times()[:self.count].to_owned()
}

///|
impl @inflation.InterpolatedYoYOptionletVolatilityCurve for SolvedPillars with fn dates(
  self,
) raise @base.QlError {
  self.parent.dates()[:self.count].to_owned()
}

///|
impl @inflation.InterpolatedYoYOptionletVolatilityCurve for SolvedPillars with fn data(
  self,
) raise @base.QlError {
  self.parent.data()[:self.count].to_owned()
}

///|
impl @inflation.InterpolatedYoYOptionletVolatilityCurve for SolvedPillars with fn nodes(
  self,
) raise @base.QlError {
  self.parent.nodes()[:self.count].to_owned()
}

///|
impl @observe.Observable for SolvedPillars with fn node(self) {
  @observe.Observable::node(self.parent)
}

///|
impl @curvebase.TermStructure for SolvedPillars with fn base(self) {
  @curvebase.TermStructure::base(self.parent)
}

///|
impl @curvebase.TermStructure for SolvedPillars with fn max_date(self) {
  @curvebase.TermStructure::max_date(self.parent)
}

///|
impl @volatility.VolatilityTermStructure for SolvedPillars with fn volatility_base(
  self,
) {
  @volatility.VolatilityTermStructure::volatility_base(self.parent)
}

///|
impl @volatility.VolatilityTermStructure for SolvedPillars with fn min_strike(
  self,
) {
  @volatility.VolatilityTermStructure::min_strike(self.parent)
}

///|
impl @volatility.VolatilityTermStructure for SolvedPillars with fn max_strike(
  self,
) {
  @volatility.VolatilityTermStructure::max_strike(self.parent)
}

///|
impl @inflation_volatility.YoYOptionletVolatilitySurface for SolvedPillars with fn yoy_base(
  self,
) {
  @inflation_volatility.YoYOptionletVolatilitySurface::yoy_base(self.parent)
}

///|
impl @inflation_volatility.YoYOptionletVolatilitySurface for SolvedPillars with fn volatility_impl(
  self,
  time,
  strike,
) raise @base.QlError {
  @inflation_volatility.YoYOptionletVolatilitySurface::volatility_impl(
    self.parent,
    time,
    strike,
  )
}

///|
test "derived curves dispatch bootstrap inspectors and price with the installed interpolation" {
  @observe.with_saved_settings(() => {
    let reference = @time.Date::new(2023, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let dc = @daycounters.Actual360::new().to_day_counter()
    let base = @inflation.InterpolatedYoYOptionletVolatilityCurveBase::with_base_volatility(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Following,
      dc,
      @time.Period::new(180, @time.Days),
      @time.Monthly,
      true,
      -0.1,
      0.1,
      0.5,
    )
    let first = SolvedPillars::new(base, 2)
    let second = SolvedPillars::new(first, 1)
    let curves : Array[&@inflation.InterpolatedYoYOptionletVolatilityCurve] = [
      base, first, second,
    ]
    for curve in curves {
      assert_eq(curve.times(), [])
      assert_eq(curve.data(), [])
      assert_true(curve.dates().is_empty())
      assert_true(curve.nodes().is_empty())
      assert_eq(
        @inflation_volatility.YoYOptionletVolatilitySurface::base_level(curve),
        0.5,
      )
    }
    let dates = [reference, reference.add_days(360), reference.add_days(900)]
    let times = [0.0, 1.0, 2.5]
    let vols = [2.0, 4.0, 7.0]
    let nodes = Array::makei(3, i => (dates[i], vols[i]))
    let state = curves[2].curve_base()
    state.set_dates(dates)
    state.set_data(vols)
    state.set_nodes(nodes)
    state.set_times([0.0, 0.5, 1.5])
    for depth, curve in curves {
      let count = 3 - depth
      assert_eq(curve.times(), [0.0, 0.5, 1.5][:count].to_owned())
      assert_eq(curve.data(), vols[:count].to_owned())
      assert_true(curve.dates() == dates[:count].to_owned())
      assert_true(curve.nodes() == nodes[:count].to_owned())
    }
    state.setup_times(dates, reference, dc)
    state.setup_interpolation()
    fn check_interpolation(vol : Double, year : Int32) raise {
      let expiry = @time.Date::new(year, 1, 2)
      assert_true(base.max_date_checked() == expiry)
      for curve in curves {
        let surface : &@inflation_volatility.YoYOptionletVolatilitySurface = curve
        assert_true(@curvebase.TermStructure::max_date(curve) == expiry)
        assert_eq(surface.volatility_time(0.5, 0.0), vol)
      }
    }
    for depth, curve in curves {
      assert_eq(curve.times(), times[:3 - depth].to_owned())
    }
    check_interpolation(3.0, 2026)
    // Only the first two pillars have been solved in this bootstrap pass.
    state.set_interpolation(
      @interpolations.Linear::interpolate(curves[1].times(), [4.0, 8.0]),
    )
    check_interpolation(6.0, 2024)
    assert_eq(state.interpolation().x_max(), 1.0)
    assert_eq(base.data(), vols)
    state.setup_interpolation()
    check_interpolation(3.0, 2026)
  })
}
