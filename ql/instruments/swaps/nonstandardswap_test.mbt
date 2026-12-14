// Ported from QuantLib v1.44 ql/instruments/nonstandardswap.hpp.
// Ported from QuantLib v1.44 ql/instruments/nonstandardswap.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2016 Peter Caspers
// Copyright (C) 2026 Kyrylo Protsenko

///|
struct NonstandardTestEngine {
  core : @valuation.GenericEngine[
    @swaps.NonstandardSwapArguments,
    @swaps.NonstandardSwapResults,
  ]
}

///|
impl @observe.Observable for NonstandardTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for NonstandardTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for NonstandardTestEngine with fn calculate(
  self,
) {
  let args = self.core.get_arguments()
  let results = self.core.get_results().swap_results
  results.leg_npv = [args.swap_arguments.payer[0] * args.fixed_coupons[1], 0.0]
  results.instrument_results.set_values(value=results.leg_npv[0])
}

///|
fn nonstandard_test_engine() -> NonstandardTestEngine {
  {
    core: @valuation.GenericEngine::new(
      @swaps.NonstandardSwapArguments::new(),
      @swaps.NonstandardSwapResults::new(),
    ),
  }
}

///|
impl @swaps.NonstandardSwapEngine for NonstandardTestEngine with fn core(self) {
  self.core
}

///|
test "NonstandardSwap exchanges capital and fills typed engine arguments" {
  @testkit.with_saved_settings(() => {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 1, 2)))
    let dates = [
      @time.Date::new(2024, 1, 15),
      @time.Date::new(2024, 4, 15),
      @time.Date::new(2024, 7, 15),
      @time.Date::new(2024, 10, 15),
    ]
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let schedule = @schedules.Schedule::from_dates(
      dates,
      calendar~,
      convention=@time.Following,
    )
    let dc = @daycounters.Actual360::new().to_day_counter()
    let index = @ibor.Euribor3M::new().as_ibor_index()
    let fixed = [100.0, 90.0, 90.0]
    let floating = [125.0, 145.0, 120.0]
    let gearing = [0.0, 0.75, 1.0]
    let spreads = [0.001, 0.002, 0.003]
    let swap = @swaps.NonstandardSwap::with_gearings_and_spreads(
      @swap.Payer,
      fixed,
      floating,
      schedule,
      [0.01, 0.02, 0.03],
      dc,
      schedule,
      index,
      gearing,
      spreads,
      dc,
      intermediate_capital_exchange=true,
      final_capital_exchange=true,
    )
    assert_eq(fixed, [100.0, 90.0, 90.0])
    assert_eq(floating, [125.0, 145.0, 120.0])
    assert_eq(gearing, [0.0, 0.75, 1.0])
    assert_eq(swap.gearings(), [@base.QL_EPSILON, 0.75, 1.0])
    assert_eq(swap.spreads(), spreads)
    swap.spreads()[0] = 0.0
    assert_eq(swap.spreads(), spreads)
    let spread_error = try {
      ignore(swap.spread())
      None
    } catch {
      error => Some(error)
    }
    assert_true(
      spread_error
      is Some(
        @base.Requirement("spread is a vector, use spreads inspector instead"),
      ),
    )
    let gearing_error = try {
      ignore(swap.gearing())
      None
    } catch {
      error => Some(error)
    }
    assert_true(
      gearing_error
      is Some(
        @base.Requirement("gearing is a vector, use gearings inspector instead"),
      ),
    )

    let args = @swaps.NonstandardSwapArguments::new()
    swap.setup_arguments(args)
    args.validate()
    assert_eq(args.swap_arguments.payer, [-1.0, 1.0])
    assert_eq(args.fixed_nominal, [100.0, 100.0, 90.0, 90.0, 90.0])
    assert_eq(args.floating_nominal, [125.0, 125.0, 145.0, 145.0, 120.0, 120.0])
    assert_eq(args.fixed_rate, [0.01, 0.0, 0.02, 0.03, 0.0])
    assert_eq(args.fixed_is_redemption_flow, [false, true, false, false, true])
    assert_eq(args.floating_is_redemption_flow, [
      false, true, false, true, false, true,
    ])
    assert_eq(args.fixed_reset_dates, [
      dates[0],
      dates[0],
      dates[1],
      dates[2],
      dates[2],
    ])
    assert_eq(args.fixed_pay_dates, [
      dates[1],
      dates[1],
      dates[2],
      dates[3],
      dates[3],
    ])
    assert_eq(args.floating_reset_dates, [
      dates[0],
      dates[0],
      dates[1],
      dates[1],
      dates[2],
      dates[2],
    ])
    assert_eq(args.floating_pay_dates, [
      dates[1],
      dates[1],
      dates[2],
      dates[2],
      dates[3],
      dates[3],
    ])
    let null_amount : Double = @base.null()
    assert_eq(args.floating_coupons, [
      null_amount, -20.0, null_amount, 25.0, null_amount, 120.0,
    ])
    assert_eq(args.floating_spreads, [0.001, 0.0, 0.002, 0.0, 0.003, 0.0])
    assert_eq(args.floating_gearings, [
      @base.QL_EPSILON,
      1.0,
      0.75,
      1.0,
      1.0,
      1.0,
    ])
    for i in [1, 3, 5] {
      assert_eq(
        args.floating_fixing_dates[i],
        args.floating_fixing_dates[i - 1],
      )
      assert_eq(args.floating_accrual_times[i], 0.0)
    }
    let engine = nonstandard_test_engine()
    @swaps.set_nonstandard_swap_pricing_engine(swap, engine)
    assert_eq(@valuation.Instrument::npv(swap), -10.0)
    assert_eq(@swap.Swap::leg_npv(swap, 0), -10.0)
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 10, 16)))
    assert_eq(@valuation.Instrument::npv(swap), 0.0)
    assert_eq(@swap.Swap::leg_npv(swap, 0), 0.0)
  })
}
