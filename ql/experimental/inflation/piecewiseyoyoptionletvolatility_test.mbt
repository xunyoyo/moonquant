// Ported from QuantLib v1.44 ql/experimental/inflation/piecewiseyoyoptionletvolatility.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon
// Copyright (C) 2011 Ferdinando Ametrano

///|
priv struct PillarBootstrap {
  mut target : &@piecewise.BootstrapCurve?
}

///|
impl @inflation.YoYOptionletBootstrap for PillarBootstrap with fn copy_configuration(
  _,
) {
  PillarBootstrap::{ target: None, }
}

///|
impl @inflation.YoYOptionletBootstrap for PillarBootstrap with fn setup(
  self,
  target,
) {
  self.target = Some(target)
}

///|
impl @inflation.YoYOptionletBootstrap for PillarBootstrap with fn calculate(
  self,
) {
  guard self.target is Some(curve) else { fail("missing bootstrap target") }
  let date = curve.traits().initial_date(curve)
  let vol = curve.traits().initial_value(curve)
  let times = [0.0, 1.0]
  let data = [vol, vol]
  curve.set_times(times)
  curve.set_dates([date, date.add_days(365)])
  curve.set_data(data)
  curve.set_interpolation(@interpolations.Linear::interpolate(times, data))
}

///|
test "shared bootstrap configuration keeps independent targets for lazy and surface queries" {
  @observe.with_saved_settings(() => {
    let date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(date))
    let prototype = PillarBootstrap::{ target: None, }
    let curves = [0.01, 0.02].map(vol => {
      @inflation.PiecewiseYoYOptionletVolatilityCurve::new(
        0,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        @time.Unadjusted,
        @daycounters.Actual365Fixed::new().to_day_counter(),
        @time.Period::new(0, @time.Days),
        @time.Monthly,
        true,
        -0.1,
        0.1,
        vol,
        [],
        bootstrap=prototype,
      )
    })
    for i, curve in curves {
      let vol = [0.01, 0.02][i]
      let parent : &@inflation.InterpolatedYoYOptionletVolatilityCurve = curve
      let surface : &@inflation_volatility.YoYOptionletVolatilitySurface = parent
      let lazy : &@observe.LazyObjectBehavior = curve
      assert_eq(curve.times(), [0.0, 1.0])
      assert_eq(surface.volatility_time(0.5, 0.0), vol)
      assert_true(curve.baseDate() == date)
      assert_true(surface.base_date() == date)
      assert_true(curve.maxDate() == date.add_days(365))
      assert_true(@curvebase.TermStructure::max_date(curve) == curve.maxDate())
      assert_true(parent.dates() == [date, date.add_days(365)])
      assert_eq(parent.data(), [vol, vol])
      assert_true(parent.nodes().is_empty())
      surface.yoy_base().set_base_level(vol + 0.003)
      lazy.recalculate()
      assert_eq(curve.data()[1], vol + 0.003)
      surface.yoy_base().set_base_level(vol)
      @curvebase.TermStructure::update(curve)
      assert_eq(surface.volatility_time(0.5, 0.0), vol)
    }
    assert_eq(curves[0].data(), [0.01, 0.01])
    assert_true(prototype.target is None)
  })
}
