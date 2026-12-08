///|
struct FixedVsFloatingTestSwap {
  fixed_floating : @swapbase.FixedVsFloatingSwapBase
}

///|
impl @observe.Observable for FixedVsFloatingTestSwap with fn node(self) {
  self.fixed_floating.swap_base.instrument().node()
}

///|
impl @valuation.Instrument for FixedVsFloatingTestSwap with fn base(self) {
  self.fixed_floating.swap_base.instrument()
}

///|
impl @valuation.Instrument for FixedVsFloatingTestSwap with fn is_expired(self) {
  self.fixed_floating.swap_base.is_expired()
}

///|
impl @valuation.Instrument for FixedVsFloatingTestSwap with fn setup_expired(
  self,
) {
  self.fixed_floating.setup_expired()
}

///|
impl @swapbase.Swap for FixedVsFloatingTestSwap with fn swap_base(self) {
  self.fixed_floating.swap_base
}

///|
impl @swapbase.Swap for FixedVsFloatingTestSwap with fn fetch_results(
  self,
  results,
) {
  self.fixed_floating.fetch_results(results)
}

///|
impl @swapbase.FixedVsFloatingSwap for FixedVsFloatingTestSwap with fn fixed_vs_floating_base(
  self,
) {
  self.fixed_floating
}

///|
impl @swapbase.FixedVsFloatingSwap for FixedVsFloatingTestSwap with fn setup_floating_arguments(
  _,
  _,
) {
  ()
}

///|
struct FixedVsFloatingTestEngine {
  core : @valuation.GenericEngine[
    @swapbase.FixedVsFloatingSwapArguments,
    @swapbase.FixedVsFloatingSwapResults,
  ]
}

///|
impl @observe.Observable for FixedVsFloatingTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for FixedVsFloatingTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for FixedVsFloatingTestEngine with fn calculate(
  self,
) {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  results.swap_results.instrument_results.set_values(value=100.0)
  results.swap_results.leg_bps = [-2.0, 2.0]
  results.fair_rate = arguments.fixed_coupons[0] / arguments.nominal + 0.01
}

///|
impl @swapbase.FixedVsFloatingSwapEngine for FixedVsFloatingTestEngine with fn core(
  self,
) {
  self.core
}

///|
fn fixed_vs_floating_test_swap(
  start_date : @time.Date,
) -> FixedVsFloatingTestSwap raise @base.QlError {
  let end_date = start_date.add_days(365)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates(
    [start_date, end_date],
    calendar~,
  )
  let index = @indexes.IborIndex::new(
    "SWAP TEST",
    @time.Period::new(1, @time.Years),
    0,
    Default::default(),
    calendar,
    @time.Unadjusted,
    false,
    day_counter,
  )
  let fixed_floating = @swapbase.FixedVsFloatingSwapBase::new(
    @swapbase.Payer,
    [20000.0],
    schedule,
    0.03,
    day_counter,
    [20000.0],
    schedule,
    index,
    0.001,
    day_counter,
  )
  // A single floating-leg coupon whose fixing gives a 3.5% payment rate.
  let floating_coupon = @core.FixedRateCoupon::new(
    end_date, 20000.0, 0.035, day_counter, start_date, end_date,
  )
  fixed_floating.swap_base.legs[1] = [floating_coupon as &@core.CashFlow]
  { fixed_floating, }
}

///|
fn fixed_vs_floating_discount_engine(
  start_date : @time.Date,
) -> @swapbase.DiscountingSwapEngine raise @base.QlError {
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(start_date, 0.0, day_counter)
  let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  discount_curve.link_to(Some(curve))
  @swapbase.DiscountingSwapEngine::new(discount_curve~)
}

///|
test "standard discounting swap binding derives the fair fixed rate" {
  @observe.with_saved_settings(() => {
    let start_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start_date))
    let swap = fixed_vs_floating_test_swap(start_date)
    @swapbase.set_swap_pricing_engine(
      swap,
      fixed_vs_floating_discount_engine(start_date),
    )
    assert_true(
      (@swapbase.FixedVsFloatingSwap::fair_rate(swap) - 0.035).abs() < 1.0e-14,
    )
    assert_true((@valuation.Instrument::npv(swap) - 100.0).abs() < 1.0e-10)
    assert_eq(@swapbase.FixedVsFloatingSwap::fixed_leg_bps(swap), -2.0)
    assert_true(@valuation.Instrument::valuation_date(swap) == start_date)
    let estimate = Ok(@valuation.Instrument::error_estimate(swap)) catch {
      error => Err(error)
    }
    assert_true(
      estimate is Err(@base.Requirement("error estimate not provided")),
    )
  })
}

///|
test "standard discounting swap binding derives the fair floating spread" {
  @observe.with_saved_settings(() => {
    let start_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start_date))
    let swap = fixed_vs_floating_test_swap(start_date)
    @swapbase.set_swap_pricing_engine(
      swap,
      fixed_vs_floating_discount_engine(start_date),
    )
    assert_true(
      (@swapbase.FixedVsFloatingSwap::fair_spread(swap) + 0.004).abs() < 1.0e-14,
    )
    assert_eq(@swapbase.FixedVsFloatingSwap::floating_leg_bps(swap), 2.0)
    @observe.Settings::set(evaluation_date=Some(start_date.add_days(366)))
    let spread = Ok(@swapbase.FixedVsFloatingSwap::fair_spread(swap)) catch {
      error => Err(error)
    }
    assert_true(spread is Err(@base.Requirement("result not available")))
    assert_true(@base.is_null(swap.fixed_floating.fair_rate))
  })
}

///|
test "unbound swap copies both supplied fair values without an NPV" {
  @observe.with_saved_settings(() => {
    let start_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start_date))
    let swap = fixed_vs_floating_test_swap(start_date)
    let results = @swapbase.FixedVsFloatingSwapResults::new()
    results.fair_rate = 0.04
    results.fair_spread = 0.005
    results.swap_results.leg_bps = [-2.0, 2.0]
    @swapbase.FixedVsFloatingSwap::fetch_fixed_vs_floating_results(
      swap, results,
    )
    assert_eq(swap.fixed_floating.fair_rate, 0.04)
    assert_eq(swap.fixed_floating.fair_spread, 0.005)
  })
}

///|
test "zero or absent leg BPS leave fair values unavailable on an unbound swap" {
  @observe.with_saved_settings(() => {
    let start_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start_date))
    let swap = fixed_vs_floating_test_swap(start_date)
    let supplied = @swapbase.FixedVsFloatingSwapResults::new()
    supplied.fair_rate = 0.04
    supplied.fair_spread = 0.005
    for bps in [[0.0, 0.0], [], [@base.null(), @base.null()]] {
      @swapbase.FixedVsFloatingSwap::fetch_fixed_vs_floating_results(
        swap, supplied,
      )
      let results = @swapbase.SwapResults::new()
      results.leg_bps = bps
      @swapbase.Swap::fetch_results(swap, results)
      assert_true(@base.is_null(swap.fixed_floating.fair_rate))
      assert_true(@base.is_null(swap.fixed_floating.fair_spread))
    }
  })
}

///|
test "unbound swap derives only the missing fair value from specialized results" {
  @observe.with_saved_settings(() => {
    let start_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start_date))
    let swap = fixed_vs_floating_test_swap(start_date)
    let results = @swapbase.FixedVsFloatingSwapResults::new()
    results.swap_results.instrument_results.set_values(value=100.0)
    results.swap_results.leg_bps = [-2.0, 2.0]
    results.fair_rate = 0.04
    @swapbase.FixedVsFloatingSwap::fetch_fixed_vs_floating_results(
      swap, results,
    )
    assert_eq(swap.fixed_floating.fair_rate, 0.04)
    assert_true((swap.fixed_floating.fair_spread + 0.004).abs() < 1.0e-14)

    results.fair_rate = @base.null()
    results.fair_spread = 0.005
    @swapbase.FixedVsFloatingSwap::fetch_fixed_vs_floating_results(
      swap, results,
    )
    assert_true((swap.fixed_floating.fair_rate - 0.035).abs() < 1.0e-14)
    assert_eq(swap.fixed_floating.fair_spread, 0.005)

    results.reset()
    results.swap_results.leg_bps = [0.0, @base.null()]
    @swapbase.FixedVsFloatingSwap::fetch_fixed_vs_floating_results(
      swap, results,
    )
    assert_true(@base.is_null(swap.fixed_floating.fair_rate))
    assert_true(@base.is_null(swap.fixed_floating.fair_spread))
  })
}

///|
test "specialized swap binding preserves supplied fair values and derives missing ones" {
  @observe.with_saved_settings(() => {
    let start_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(start_date))
    let swap = fixed_vs_floating_test_swap(start_date)
    let engine = FixedVsFloatingTestEngine::{
      core: @valuation.GenericEngine::new(
        @swapbase.FixedVsFloatingSwapArguments::new(),
        @swapbase.FixedVsFloatingSwapResults::new(),
      ),
    }
    @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, engine)
    assert_true(
      (@swapbase.FixedVsFloatingSwap::fair_rate(swap) - 0.04).abs() < 1.0e-14,
    )
    assert_true(
      (@swapbase.FixedVsFloatingSwap::fair_spread(swap) + 0.004).abs() < 1.0e-14,
    )
  })
}
