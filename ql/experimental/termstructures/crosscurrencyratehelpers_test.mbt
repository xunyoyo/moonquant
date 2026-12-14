// Ported from QuantLib v1.44 test-suite/mtmcrosscurrencybasisswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Kyrylo Protsenko

///|
test "mtmcrosscurrencybasisswap.cpp::testRepricesToParOffHelperBootstrappedCurve" {
  @testkit.with_saved_settings(() => {
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let today = calendar.adjust(@time.Date::new(2013, 9, 6))
    @observe.Settings::set(evaluation_date=Some(today))
    let fixing_days = 2
    let fx_reset_fixing_days = 2
    let settlement_date = calendar.advance(today, fixing_days, @time.Days)
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let eur_forecast : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.007, day_counter,
    )
    let usd_forecast : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.015, day_counter,
    )
    let eur_curve = @observe.Handle::new(@observe.Observable::node)
    eur_curve.link_to(Some(eur_forecast))
    let usd_curve = @observe.Handle::new(@observe.Observable::node)
    usd_curve.link_to(Some(usd_forecast))
    let tenor = @time.Period::new(3, @time.Months)
    let eur_index = @ibor.Euribor::new(tenor, forwarding=eur_curve).as_ibor_index()
    let usd_index = @ibor.USDLibor::new(tenor, forwarding=usd_curve).as_ibor_index()
    let basis_data = [
      (1, -14.5),
      (2, -20.5),
      (5, -26.5),
      (10, -26.25),
      (30, -20.50),
    ]
    let bp = 1.0e-4
    let tolerance = 1.0e-8
    for base_collateral in [false, true] {
      for base_basis in [false, true] {
        for base_resettable in [false, true] {
          let collateral = if base_collateral { eur_curve } else { usd_curve }
          let helpers : Array[
            @termstructures.MtMCrossCurrencyBasisSwapRateHelper,
          ] = []
          let bootstrap_helpers : Array[&@bootstrap.BootstrapHelper] = []
          for row in basis_data {
            let (years, spread) = row
            let helper = @termstructures.MtMCrossCurrencyBasisSwapRateHelper::new(
              @quotes.make_quote_handle(spread * bp),
              @time.Period::new(years, @time.Years),
              fixing_days,
              calendar,
              @time.Following,
              false,
              eur_index,
              usd_index,
              collateral,
              base_collateral,
              base_basis,
              base_resettable,
              fx_reset_fixing_days~,
              fx_reset_fixing_calendar=calendar,
            )
            helpers.push(helper)
            bootstrap_helpers.push(helper)
          }
          let curve = @piecewise.PiecewiseYieldCurve::new(
            today,
            bootstrap_helpers,
            day_counter,
            traits=@piecewise.Discount,
            interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
          )
          @curvebase.TermStructure::enable_extrapolation(curve)
          let resetting : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
            @observe.Observable::node,
          )
          resetting.link_to(Some(curve))
          let eur_discount = if base_collateral { eur_curve } else { resetting }
          let usd_discount = if base_collateral { resetting } else { usd_curve }
          let eur = @currencies.eur_currency()
          let usd = @currencies.usd_currency()
          let engine = @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
            usd,
            usd_discount,
            eur,
            eur_discount,
            @quotes.make_quote_handle(1.0),
          )
          for row in basis_data {
            let (years, spread) = row
            let basis = spread * bp
            let base_leg_basis = if base_basis { basis } else { 0.0 }
            let quote_leg_basis = if base_basis { 0.0 } else { basis }
            let end = settlement_date.add_period(
              @time.Period::new(years, @time.Years),
            )
            let eur_schedule = @schedules.Schedule::new(
              settlement_date,
              end,
              @indexes.InterestRateIndex::tenor(eur_index),
              calendar,
              @time.Following,
              @time.Following,
              @time.Backward,
              false,
            )
            let usd_schedule = @schedules.Schedule::new(
              settlement_date,
              end,
              @indexes.InterestRateIndex::tenor(usd_index),
              calendar,
              @time.Following,
              @time.Following,
              @time.Backward,
              false,
            )
            let swap = @fx.MtMCrossCurrencyBasisSwap::new(
              @fx.PayFxBaseCurrency,
              1.0,
              eur,
              eur_schedule,
              eur_index,
              base_leg_basis,
              1.0,
              1.0,
              usd,
              usd_schedule,
              usd_index,
              quote_leg_basis,
              1.0,
              base_resettable,
              fx_reset_fixing_days~,
              fx_reset_fixing_calendar=calendar,
            )
            @fx.set_mtm_cross_currency_basis_swap_pricing_engine(swap, engine)
            let npv = @valuation.Instrument::npv(swap)
            assert_true(npv.abs() <= tolerance)
          }
          for i, helper in helpers {
            assert_eq(helper.fxResetFixingDays(), fx_reset_fixing_days)
            assert_true(helper.fxResetFixingCalendar().equal(calendar))
            let underlying = helper.swap()
            @swapbase.Swap::deep_update_swap(underlying)
            let mut found_fx_reset_coupon = false
            for flow in underlying.resettingLeg() {
              if @fx.as_fx_reset_coupon(flow) is Some(coupon) {
                found_fx_reset_coupon = true
                let expected_fixing = calendar.advance(
                  coupon.fxResetValueDate(),
                  -fx_reset_fixing_days,
                  @time.Days,
                )
                assert_eq(coupon.fxResetDate(), expected_fixing)
                break
              }
            }
            assert_true(found_fx_reset_coupon)
            let fair = if base_basis {
              underlying.fairFxBaseSpread()
            } else {
              underlying.fairFxQuoteSpread()
            }
            let (_, spread) = basis_data[i]
            assert_true((fair - spread * bp).abs() <= tolerance)
          }
        }
      }
    }
  })
}

///|
priv struct RebindingCrossCurrencyHelper {
  state : @termstructures.CrossCurrencyBasisSwapRateHelperBase
  relative : @bootstrap.RelativeDateBootstrapHelperBase
  forwarding : @observe.Handle[&@yield.YieldTermStructure]
}

///|
impl @observe.Observable for RebindingCrossCurrencyHelper with fn node(self) {
  self.state.base.helper_base.node
}

///|
impl @bootstrap.BootstrapHelper for RebindingCrossCurrencyHelper with fn base(
  self,
) {
  self.state.base.helper_base
}

///|
impl @bootstrap.BootstrapHelper for RebindingCrossCurrencyHelper with fn implied_quote(
  _,
) raise {
  0.0
}

///|
impl @bootstrap.BootstrapHelper for RebindingCrossCurrencyHelper with fn set_term_structure(
  self,
  structure,
) raise {
  let curve = match structure {
    Some(structure) => @yield.as_yield_term_structure(structure)
    None => None
  }
  self.state.base.bind_yield_curve(curve)
  self.forwarding.link_to(curve, register_as_observer=false)
}

///|
impl @bootstrap.RelativeDateBootstrapHelper for RebindingCrossCurrencyHelper with fn relative_date_base(
  self,
) {
  self.relative
}

///|
impl @termstructures.CrossCurrencySwapRateHelperBehavior for RebindingCrossCurrencyHelper with fn cross_currency_swap_rate_helper_base(
  self,
) {
  self.state.base
}

///|
impl @termstructures.CrossCurrencyBasisSwapRateHelperBehavior for RebindingCrossCurrencyHelper with fn cross_currency_basis_swap_rate_helper_base(
  self,
) {
  self.state
}

///|
test "cross-currency helper views dispatch curve bindings to the downstream override" {
  @testkit.with_saved_settings(() => {
    let today = @time.Date::new(2024, 7, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let tenor = @time.Period::new(3, @time.Months)
    let collateral : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    collateral.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.01, day_counter)),
    )
    let eur_index = @ibor.Euribor::new(tenor, forwarding=collateral).as_ibor_index()
    let usd_index = @ibor.USDLibor::new(tenor, forwarding=collateral).as_ibor_index()
    let state = @termstructures.CrossCurrencyBasisSwapRateHelperBase::new(
      @quotes.make_quote_handle(0.0),
      @time.Period::new(1, @time.Years),
      2,
      calendar,
      @time.Following,
      false,
      eur_index,
      usd_index,
      collateral,
      true,
      true,
    )
    let relative = @bootstrap.RelativeDateBootstrapHelperBase::new(
      state.base.helper_base,
      fn() { () },
      update_dates=false,
    )
    let forwarding = @observe.Handle::new(@observe.Observable::node)
    let helper = RebindingCrossCurrencyHelper::{ state, relative, forwarding, }
    let bootstrap : &@bootstrap.BootstrapHelper = helper
    let relative_date : &@bootstrap.RelativeDateBootstrapHelper = helper
    let swap : &@termstructures.CrossCurrencySwapRateHelperBehavior = helper
    let basis : &@termstructures.CrossCurrencyBasisSwapRateHelperBehavior = helper
    let bindings : Array[
      (&@curvebase.TermStructure?) -> Unit raise @base.QlError,
    ] = [
      curve => @bootstrap.BootstrapHelper::set_term_structure(bootstrap, curve),
      curve => {
        @bootstrap.BootstrapHelper::set_term_structure(relative_date, curve)
      },
      curve => @bootstrap.BootstrapHelper::set_term_structure(swap, curve),
      curve => @bootstrap.BootstrapHelper::set_term_structure(basis, curve),
    ]
    for i, bind in bindings {
      for j in 0..<2 {
        let reference_date = today.add_days(2 * i + j + 1)
        bind(
          Some(@yield.FlatForward::with_rate(reference_date, 0.02, day_counter)),
        )
        assert_eq(
          @curvebase.TermStructure::reference_date(forwarding.get()),
          reference_date,
        )
        assert_eq(
          @curvebase.TermStructure::reference_date(
            state.base.term_structure_handle.get(),
          ),
          reference_date,
        )
      }
    }
  })
}
