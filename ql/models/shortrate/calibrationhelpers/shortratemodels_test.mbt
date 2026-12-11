// Ported from QuantLib v1.44 test-suite/shortratemodels.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2006 Chiara Fornarola
// Copyright (C) 2005 StatPro Italia srl
// Copyright (C) 2013 Peter Caspers

///|
fn model_curve_handle(
  curve : &@yield.YieldTermStructure,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  handle
}

///|
fn short_rate_evaluation_date() -> @time.Date raise @base.QlError {
  // Default valuation date of QuantLibGlobalFixture when no --date is passed.
  @observe.Settings::current()
  .evaluation_date()
  .unwrap_or(@time.Date::new(2015, 9, 16))
}

///|
test "shortratemodels.cpp::testHullWhiteUpdatesR0WhenTermStructureRelinks" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 5, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = model_curve_handle(
      @yield.FlatForward::with_rate(today, 0.02, dc),
    )
    let model = @onefactor.HullWhite::new(curve)
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
    let expected = curve
      .get()
      .forward_rate_times(
        0.0,
        0.0,
        @curvebase.Continuous,
        frequency=@time.NoFrequency,
      )
      .rate()
    @testkit.assert_golden(model.r0(), expected, atol=1.0e-12, rtol=0.0)
  })
}

///|
test "shortratemodels.cpp::testExtendedCoxIngersollRossUpdatesWhenTermStructureRelinks" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 5, 19)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = model_curve_handle(
      @yield.FlatForward::with_rate(today, 0.02, dc),
    )
    let model = @onefactor.ExtendedCoxIngersollRoss::new(
      curve,
      theta=0.02,
      k=1.0,
      sigma=1.0e-4,
      x0=0.02,
    )
    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(model))
    // Pull-based observation replaces the C++ Flag callback.
    let before = observer.verify()
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
    assert_true(observer.verify() > before)
  })
}

///|
test "shortratemodels.cpp::testFuturesConvexityBias" {
  let future_quote = 94.0
  let sigma = 0.015
  let t = 5.0
  let tolerance = 0.0000001
  for
    row in [
      (5.25, 0.03, 0.0573037),
      (5.25, 1.0e-4, 0.0568627),
      (5.25, 0.0, 0.0568611),
      (5.001, 0.03, 0.0575736),
      (5.0, 0.03, 0.0575747),
    ] {
    let (maturity, a, expected) = row
    let actual = (100.0 - future_quote) / 100.0 -
      @onefactor.HullWhite::convexity_bias(future_quote, t, maturity, sigma, a)
    assert_true((actual - expected).abs() < tolerance)
  }
}

///|
test "shortratemodels.cpp::testExtendedCoxIngersollRossDiscountFactor" {
  @observe.with_saved_settings(() => {
    let today = short_rate_evaluation_date()
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let rate = 0.1
    let curve = model_curve_handle(
      @yield.FlatForward::with_rate(today, rate, dc),
    )
    let now = 1.5
    let maturity = 2.5
    let model = @onefactor.ExtendedCoxIngersollRoss::new(
      curve,
      theta=rate,
      k=1.0,
      sigma=1.0e-4,
      x0=rate,
    )
    let expected = curve.get().discount_time(maturity) /
      curve.get().discount_time(now)
    let actual = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
      model, now, maturity, rate,
    )
    @testkit.assert_golden(actual, expected, atol=1.0e-6, rtol=0.0)
  })
}

///|
test "shortratemodels.cpp::testVasicekDiscountFactorForSmallMeanReversion" {
  let r0 = 0.05
  let a = 1.0e-12
  let b = 0.05
  let sigma = 0.01
  let lambda = 0.0
  let now = 0.0
  let maturity = 1.0
  let model = @onefactor.Vasicek::new(r0~, a~, b~, sigma~, lambda~)
  let expected = @math.exp(
    -r0 * maturity + sigma * sigma * maturity * maturity * maturity / 6.0,
  )
  let actual = @shortrate.OneFactorAffineModel::affine_discount_bond_rate(
    model, now, maturity, r0,
  )
  @testkit.assert_golden(actual, expected, atol=1.0e-12, rtol=0.0)
}

///|
test "shortratemodels.cpp::testSwaps" {
  @observe.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let today = calendar.adjust(short_rate_evaluation_date())
    @observe.Settings::set(evaluation_date=Some(today))
    let settlement = calendar.advance(today, 2, @time.Days)
    let dates = [
      settlement,
      calendar.advance(settlement, 1, @time.Weeks),
      calendar.advance(settlement, 1, @time.Months),
      calendar.advance(settlement, 3, @time.Months),
      calendar.advance(settlement, 6, @time.Months),
      calendar.advance(settlement, 9, @time.Months),
      calendar.advance(settlement, 1, @time.Years),
      calendar.advance(settlement, 2, @time.Years),
      calendar.advance(settlement, 3, @time.Years),
      calendar.advance(settlement, 5, @time.Years),
      calendar.advance(settlement, 10, @time.Years),
      calendar.advance(settlement, 15, @time.Years),
    ]
    let discounts = [
      1.0, 0.999258, 0.996704, 0.990809, 0.981798, 0.972570, 0.963430, 0.929532,
      0.889267, 0.803693, 0.596903, 0.433022,
    ]
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve = model_curve_handle(
      @yield.InterpolatedDiscountCurve::new(dates, discounts, dc),
    )
    let model = @onefactor.HullWhite::new(curve)
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let manager = @curvebase.IndexManager::instance()
    let name = @curvebase.Index::name(index)
    let history = if manager.has_history(name) {
      Some(manager.get_history(name))
    } else {
      None
    }
    @curvebase.Index::clear_fixings(index)
    defer (match history {
      Some(values) => manager.set_history(name, values)
      None => @curvebase.Index::clear_fixings(index) catch { _ => () }
    })
    let engine = @swap_lattice_ccy.TreeVanillaSwapEngine::new(model, 120)
    let tolerance = if @coupons.usingAtParCoupons() { 1.0e-8 } else { 4.0e-3 }
    let lengths = [2, 5, 10]
    for i, start in [-3, 0, 3] {
      let start_date = calendar.advance(settlement, start, @time.Months)
      if start_date < today {
        let fixing_date = calendar.advance(start_date, -2, @time.Days)
        @curvebase.Index::add_fixing(index, fixing_date, 0.03)
      }
      for _ in lengths {
        // QuantLib v1.44 indexes length by i inside the inner loop.
        let maturity = calendar.advance(start_date, lengths[i], @time.Years)
        let fixed_schedule = @schedules.Schedule::new(
          start_date,
          maturity,
          @time.Period::from_frequency(@time.Annual),
          calendar,
          @time.Unadjusted,
          @time.Unadjusted,
          @time.Forward,
          false,
        )
        let floating_schedule = @schedules.Schedule::new(
          start_date,
          maturity,
          @time.Period::from_frequency(@time.Semiannual),
          calendar,
          @time.Following,
          @time.Following,
          @time.Forward,
          false,
        )
        for rate in [0.02, 0.04, 0.06] {
          let swap = @coupons.VanillaSwap::new(
            @swapbase.Payer,
            1000000.0,
            fixed_schedule,
            rate,
            @daycounters.Thirty360::new(
              @daycounters.Thirty360Convention::BondBasis,
            ).to_day_counter(),
            floating_schedule,
            index,
            0.0,
            @daycounters.Actual360::new().to_day_counter(),
          )
          @swapbase.set_swap_pricing_engine(
            swap,
            @swapbase.DiscountingSwapEngine::new(discount_curve=curve),
          )
          let expected = @valuation.Instrument::npv(swap)
          @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, engine)
          let actual = @valuation.Instrument::npv(swap)
          let error = ((expected - actual) / expected).abs()
          @testkit.assert_golden(error, 0.0, atol=tolerance, rtol=0.0)
        }
      }
    }
  })
}
