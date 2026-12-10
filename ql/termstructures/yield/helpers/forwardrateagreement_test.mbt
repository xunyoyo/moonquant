// Ported from QuantLib v1.44 test-suite/forwardrateagreement.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Tom Anderson

///|
struct FraCubicInterpolator {
  cubic : @interpolations.Cubic
}

///|
impl @piecewise.BootstrapInterpolator for FraCubicInterpolator with fn global(_) {
  @interpolations.CUBIC_GLOBAL
}

///|
impl @piecewise.BootstrapInterpolator for FraCubicInterpolator with fn required_points(
  _,
) {
  @interpolations.CUBIC_REQUIRED_POINTS
}

///|
impl @piecewise.BootstrapInterpolator for FraCubicInterpolator with fn factory(
  self,
) {
  @interpolations.InterpolationFactory::with_update_flag((x, y, update) => {
    self.cubic.interpolate(x, y, update~)
  })
}

///|
test "forwardrateagreement.cpp::testConstructionWithoutACurve" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2024, 6, 10)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let index = @ibor.USDLibor::new(
      @time.Period::new(3, @time.Months),
      forwarding=curve_handle,
    ).as_ibor_index()
    let settlement_date = @curvebase.Index::fixing_calendar(index).advance(
      today,
      @indexes.InterestRateIndex::fixing_days(index),
      @time.Days,
    )
    let quotes = [
      @quotes.SimpleQuote::new(None),
      @quotes.SimpleQuote::new(None),
      @quotes.SimpleQuote::new(None),
    ]
    let helpers : Array[&@termstructures.BootstrapHelper] = []
    for i in 0..<quotes.length() {
      helpers.push(
        @helpers.FraRateHelper::with_period_start(
          @quotes.ExistingHandle(@quotes.quote_handle(quotes[i])),
          @time.Period::new(i + 1, @time.Years),
          index,
          use_indexed_coupon=true,
        ),
      )
    }
    let curve = @piecewise.PiecewiseYieldCurve::new(
      today,
      helpers,
      @indexes.InterestRateIndex::day_counter(index),
      traits=@piecewise.ForwardRate,
      interpolator=FraCubicInterpolator::{
        cubic: @interpolations.Cubic::new(),
      },
    )
    curve_handle.link_to(Some(curve))
    let start = settlement_date.add_period(@time.Period::new(12, @time.Months))
    let fra = @forwards.ForwardRateAgreement::new(
      index,
      start,
      @valuation.Long,
      0.0,
      1.0,
      discount_curve=curve_handle,
    )
    quotes[0].set_value(0.01)
    quotes[1].set_value(0.02)
    quotes[2].set_value(0.03)
    @testkit.assert_golden(
      fra.forward_rate().rate(),
      0.01,
      atol=1.0e-6,
      rtol=0.0,
    )
    let end = settlement_date.add_period(@time.Period::new(15, @time.Months))
    let explicit = @forwards.ForwardRateAgreement::with_maturity_date(
      index,
      start,
      end,
      @valuation.Long,
      0.0,
      1.0,
      discount_curve=curve_handle,
    )
    @testkit.assert_golden(
      explicit.forward_rate().rate(),
      0.01,
      atol=1.0e-6,
      rtol=0.0,
    )
  })
}
