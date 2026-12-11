// Ported from QuantLib v1.44 ql/experimental/inflation/yoyoptionlethelpers.hpp.
// Ported from QuantLib v1.44 ql/experimental/inflation/yoyoptionlethelpers.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Chris Kenyon

///|
test "helper reprices replaced instruments and calibrates independent iterative curves" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    let expiry = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(0, @time.Days)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let yoy = @curves.InterpolatedYoYInflationCurve::new(
      today,
      [today, expiry],
      [0.03, 0.03],
      @time.Monthly,
      dc,
    )
    let forwarding : @observe.Handle[&@inflation_term.YoYInflationTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    forwarding.link_to(Some(yoy))
    let index = @inflation.YYGenericCPI::new(
      @time.Monthly,
      false,
      lag,
      Default::default(),
      term_structure=forwarding,
    ).as_yoy_inflation_index()
    let discounting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    let discount = @yield.FlatForward::with_rate(today, 0.0, dc)
    discounting.link_to(Some(discount))
    let bootstrap = @piecewise.IterativeBootstrap::new()
    let traits = @inflation.YoYInflationVolatilityTraits::new()
    let market_vols = [0.008, 0.014]
    let curves = market_vols.map(vol => {
      let constant = @inflation_volatility.ConstantYoYOptionletVolatility::new(
        vol,
        0,
        calendar,
        @time.Unadjusted,
        dc,
        lag,
        @time.Monthly,
        false,
      )
      let make_helper = (price, notional) => {
        let handle : @observe.Handle[
          &@inflation_volatility.YoYOptionletVolatilitySurface,
        ] = @observe.Handle::new(@observe.Observable::node)
        let engine = @inflation_engine.YoYInflationBachelierCapFloorEngine::new(
          index, handle, discounting,
        )
        @inflation.YoYOptionletHelper::new(
          @quotes.Value(price),
          notional,
          @rates_options.Cap,
          lag,
          dc,
          calendar,
          0U,
          index,
          @inflation_term.Flat,
          0.03,
          1,
          engine,
        )
      }
      let benchmark = make_helper(0.0, 100.0)
      benchmark.setTermStructure(Some(constant))
      let price = benchmark.impliedQuote()
      assert_true(price > 0.0)
      assert_true(traits.initial_date(constant) == today)
      let helper = make_helper(price, 100.0)
      let parent : &@termstructures.BootstrapHelper = helper
      guard @inflation_volatility.as_yoy_optionlet_volatility_surface(constant)
        is Some(_) else {
        fail("constant surface conversion failed")
      }
      parent.set_term_structure(Some(constant))
      assert_eq(parent.implied_quote(), price)
      guard @inflation_volatility.as_yoy_optionlet_volatility_surface(constant)
        is Some(constant_view) else {
        fail("missing constant surface")
      }
      assert_true(constant_view.base_date() == today)
      let interpolated = @inflation.InterpolatedYoYOptionletVolatilityCurveBase::new(
        0,
        calendar,
        @time.Unadjusted,
        dc,
        lag,
        @time.Monthly,
        false,
        [today, expiry],
        [vol, vol],
        -0.1,
        0.1,
      )
      parent.set_term_structure(Some(interpolated))
      assert_eq(parent.implied_quote(), price)
      assert_true(
        parent.earliest_date() == expiry && parent.latest_date() == expiry,
      )
      assert_true(traits.initial_date(interpolated) == today)
      assert_eq(traits.initial_value(interpolated), vol)
      let derived = SolvedPillars::new(interpolated, 2)
      let nested = SolvedPillars::new(derived, 1)
      assert_true(traits.initial_date(nested) == today)
      assert_eq(traits.initial_value(nested), vol)
      assert_true(
        @inflation_volatility.as_yoy_optionlet_volatility_surface(discount)
        is None,
      )
      guard @inflation_volatility.as_yoy_optionlet_volatility_surface(
          interpolated,
        )
        is Some(view) else {
        fail("missing interpolated surface")
      }
      assert_eq(view.volatility_time(0.5, 0.03), vol)

      let state = benchmark.protected_state()
      let replacement_handle : @observe.Handle[
        &@inflation_volatility.YoYOptionletVolatilitySurface,
      ] = @observe.Handle::new(@observe.Observable::node)
      let replacement_engine = @inflation_engine.YoYInflationBachelierCapFloorEngine::new(
        index, replacement_handle, discounting,
      )
      state.pricer_ = replacement_engine
      state.notional_ = 200.0
      state.fixing_days_ = 0U
      state.calendar_ = calendar
      state.n_ = 1
      benchmark.helper_base.yoy_cap_floor_ = @builders.MakeYoYInflationCapFloor::new(
          state.cap_floor_type_,
          state.index_,
          state.n_,
          state.calendar_,
          state.lag_,
          @inflation_term.Flat,
        )
        .with_strike(state.strike_)
        .with_nominal(state.notional_)
        .with_fixing_days(state.fixing_days_)
        .with_payment_day_counter(state.yoy_day_counter_)
        .with_pricing_engine(Some(state.pricer_))
        .build()
      benchmark.setTermStructure(Some(constant))
      assert_eq(benchmark.impliedQuote(), 2.0 * price)
      assert_eq(
        @termstructures.BootstrapHelper::implied_quote(benchmark),
        2.0 * price,
      )
      @inflation.PiecewiseYoYOptionletVolatilityCurve::new(
        0,
        calendar,
        @time.Unadjusted,
        dc,
        lag,
        @time.Monthly,
        false,
        -0.1,
        0.1,
        0.01,
        [parent],
        bootstrap~,
      )
    })
    for i, curve in curves {
      let surface : &@inflation_volatility.YoYOptionletVolatilitySurface = curve
      assert_eq(curve.times(), [0.0, 1.0])
      assert_true(
        (surface.volatility(expiry, 0.03) - market_vols[i]).abs() < 1.0e-12,
      )
      @observe.LazyObjectBehavior::recalculate(curve)
      assert_true((curve.data()[1] - market_vols[i]).abs() < 1.0e-12)
    }
  })
}
