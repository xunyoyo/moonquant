///|
test "cash flow default constructors expose empty state through every base" {
  let ibor = @basismodels.IborLegCashFlows::new_empty()
  let swap = @basismodels.SwapCashFlows::new_empty()
  let swaption = @basismodels.SwaptionCashFlows::new_empty()
  for
    flows in [
      ibor,
      swap.as_ibor_leg_cash_flows(),
      swaption.as_ibor_leg_cash_flows(),
      swaption.as_swap_cash_flows().as_ibor_leg_cash_flows(),
    ] {
    assert_eq(flows.floatLeg().length(), 0)
    assert_eq(flows.floatTimes(), [])
    assert_eq(flows.floatWeights(), [])
  }
  for flows in [swap, swaption.as_swap_cash_flows()] {
    assert_eq(flows.fixedLeg().length(), 0)
    assert_eq(flows.fixedTimes(), [])
    assert_eq(flows.fixedWeights(), [])
    assert_eq(flows.annuityWeights(), [])
    assert_eq(flows.floatLeg().length(), 0)
    assert_eq(flows.floatTimes(), [])
    assert_eq(flows.floatWeights(), [])
  }
  assert_eq(swaption.fixedLeg().length(), 0)
  assert_eq(swaption.fixedTimes(), [])
  assert_eq(swaption.fixedWeights(), [])
  assert_eq(swaption.annuityWeights(), [])
  assert_eq(swaption.floatLeg().length(), 0)
  assert_eq(swaption.floatTimes(), [])
  assert_eq(swaption.floatWeights(), [])
  assert_eq(swaption.exerciseTimes(), [])
  assert_true(swaption.swaption() is None)
}

///|
struct CashFlowsTestSwap {
  base : @swapbase.FixedVsFloatingSwapBase
}

///|
impl @observe.Observable for CashFlowsTestSwap with fn node(self) {
  self.base.swap_base.instrument().node()
}

///|
impl @valuation.Instrument for CashFlowsTestSwap with fn base(self) {
  self.base.swap_base.instrument()
}

///|
impl @valuation.Instrument for CashFlowsTestSwap with fn is_expired(self) {
  self.base.swap_base.is_expired()
}

///|
impl @swapbase.Swap for CashFlowsTestSwap with fn swap_base(self) {
  self.base.swap_base
}

///|
impl @swapbase.FixedVsFloatingSwap for CashFlowsTestSwap with fn fixed_vs_floating_base(
  self,
) {
  self.base
}

///|
impl @swapbase.FixedVsFloatingSwap for CashFlowsTestSwap with fn setup_floating_arguments(
  _,
  _,
) {
  ()
}

///|
fn assert_ibor_cash_flows(
  flows : @basismodels.IborLegCashFlows,
  start_date : @time.Date,
  end_date : @time.Date,
  cont_tenor_spread : Bool,
) -> Unit raise {
  let spread_date = if cont_tenor_spread { start_date } else { end_date }
  let spread_time = if cont_tenor_spread { 1.0 } else { 2.0 }
  let leg = flows.floatLeg()
  assert_eq(leg.length(), 3)
  assert_eq(@observe.Event::date(leg[0]), start_date)
  assert_eq(@observe.Event::date(leg[1]), spread_date)
  assert_eq(@observe.Event::date(leg[2]), end_date)
  assert_eq(flows.floatTimes(), [1.0, spread_time, 2.0])
  let weights = flows.floatWeights()
  assert_eq(weights.length(), 3)
  for i, expected in [100.0, 5.0, -100.0] {
    assert_true((weights[i] - expected).abs() < 1.0e-12)
    assert_true((@core.CashFlow::amount(leg[i]) - expected).abs() < 1.0e-12)
  }
}

///|
fn assert_swap_cash_flows(
  flows : @basismodels.SwapCashFlows,
  end_date : @time.Date,
) -> Unit raise {
  assert_eq(flows.fixedLeg().length(), 1)
  assert_eq(@observe.Event::date(flows.fixedLeg()[0]), end_date)
  assert_eq(flows.fixedTimes(), [2.0])
  assert_eq(flows.fixedWeights().length(), 1)
  assert_true((flows.fixedWeights()[0] - 3.0).abs() < 1.0e-12)
  assert_true(
    (@core.CashFlow::amount(flows.fixedLeg()[0]) - 3.0).abs() < 1.0e-12,
  )
  assert_eq(flows.annuityWeights(), [100.0])
}

///|
test "constructed swaption exposes inherited data and concrete base conversions" {
  @observe.with_saved_settings(() => {
    let reference_date = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(reference_date))
    let start_date = reference_date.add_days(365)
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
      "CASH FLOWS TEST",
      @time.Period::new(1, @time.Years),
      0,
      Default::default(),
      calendar,
      @time.Unadjusted,
      false,
      day_counter,
    )
    let base = @swapbase.FixedVsFloatingSwapBase::new(
      @swapbase.Payer,
      [100.0],
      schedule,
      0.03,
      day_counter,
      [100.0],
      schedule,
      index,
      0.0,
      day_counter,
    )
    let coupon : &@core.CashFlow = @core.FixedRateCoupon::new(
      end_date, 100.0, 0.05, day_counter, start_date, end_date,
    )
    base.swap_base.legs[1] = [coupon]
    let swap = CashFlowsTestSwap::{ base, }
    let exercise = @valuation.BermudanExercise::new([
      reference_date.sub_days(1),
      reference_date,
      reference_date.add_days(180),
    ])
    let swaption = @rates_options.Swaption::new(swap, exercise)
    assert_eq(swaption.exercise().dates().length(), 3)
    assert_eq(swaption.exercise().date(2), reference_date.add_days(180))
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      reference_date, 0.0, day_counter,
    )
    let discount_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    discount_curve.link_to(Some(curve))
    for cont_tenor_spread in [true, false] {
      let ibor_flows = @basismodels.IborLegCashFlows::new(
        [coupon],
        discount_curve,
        cont_tenor_spread~,
      )
      let swap_flows = @basismodels.SwapCashFlows::new(
        swap,
        discount_curve,
        cont_tenor_spread~,
      )
      let flows = @basismodels.SwaptionCashFlows::new(
        swaption,
        discount_curve,
        cont_tenor_spread~,
      )
      for
        ibor in [
          ibor_flows,
          swap_flows.as_ibor_leg_cash_flows(),
          flows.as_ibor_leg_cash_flows(),
          flows.as_swap_cash_flows().as_ibor_leg_cash_flows(),
        ] {
        assert_ibor_cash_flows(ibor, start_date, end_date, cont_tenor_spread)
      }
      for swap in [swap_flows, flows.as_swap_cash_flows()] {
        assert_swap_cash_flows(swap, end_date)
      }
      assert_eq(flows.floatLeg().length(), 3)
      for i, cashflow in flows.floatLeg() {
        assert_true(
          physical_equal(cashflow, flows.as_ibor_leg_cash_flows().floatLeg()[i]),
        )
      }
      assert_eq(flows.floatTimes(), flows.as_ibor_leg_cash_flows().floatTimes())
      assert_eq(
        flows.floatWeights(),
        flows.as_ibor_leg_cash_flows().floatWeights(),
      )
      assert_eq(flows.fixedLeg().length(), 1)
      assert_true(
        physical_equal(
          flows.fixedLeg()[0],
          flows.as_swap_cash_flows().fixedLeg()[0],
        ),
      )
      assert_eq(flows.fixedTimes(), flows.as_swap_cash_flows().fixedTimes())
      assert_eq(flows.fixedWeights(), flows.as_swap_cash_flows().fixedWeights())
      assert_eq(
        flows.annuityWeights(),
        flows.as_swap_cash_flows().annuityWeights(),
      )
      assert_eq(flows.exerciseTimes(), [180.0 / 365.0])
      guard flows.swaption() is Some(original) else { fail("missing swaption") }
      assert_true(physical_equal(original, swaption))

      // Mutating any inherited inspector result must preserve all base views.
      let float_leg = flows.floatLeg()
      float_leg[0] = coupon
      for
        values in [
          flows.floatTimes(),
          flows.floatWeights(),
          flows.fixedTimes(),
          flows.fixedWeights(),
          flows.annuityWeights(),
          flows.exerciseTimes(),
        ] {
        values[0] = -999.0
      }
      let fixed_leg = flows.fixedLeg()
      fixed_leg[0] = coupon
      assert_ibor_cash_flows(
        flows.as_ibor_leg_cash_flows(),
        start_date,
        end_date,
        cont_tenor_spread,
      )
      assert_swap_cash_flows(flows.as_swap_cash_flows(), end_date)
      assert_eq(flows.exerciseTimes(), [180.0 / 365.0])

      let base_weights = flows.as_ibor_leg_cash_flows().floatWeights()
      base_weights[0] = -999.0
      let base_fixed_weights = flows.as_swap_cash_flows().fixedWeights()
      base_fixed_weights[0] = -999.0
      assert_eq(flows.floatWeights()[0], 100.0)
      assert_true((flows.fixedWeights()[0] - 3.0).abs() < 1.0e-12)
    }
  })
}
