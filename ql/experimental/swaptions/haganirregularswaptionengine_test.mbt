// Ported from QuantLib v1.44 ql/experimental/swaptions/haganirregularswaptionengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/swaptions/haganirregularswaptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011, 2012 Andre Miemiec
// Copyright (C) 2011, 2012, 2013, 2023 Andre Miemiec
// Copyright (C) 2012 Samuel Tebege

///|
fn hagan_test_market() -> (
  @time.Date,
  @observe.Handle[&@yield.YieldTermStructure],
  @observe.Handle[&@swaption.SwaptionVolatilityStructure],
  @quotes.SimpleQuote,
) raise @base.QlError {
  let today = @time.Date::new(2024, 1, 2)
  @observe.Settings::set(
    evaluation_date=Some(today),
    include_reference_date_events=false,
    include_todays_cash_flows=None,
    enforces_todays_historic_fixings=false,
  )
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @observe.Handle::new((curve : &@yield.YieldTermStructure) => {
    @observe.Observable::node(curve)
  })
  curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.03, day_counter)))
  let quote = @quotes.SimpleQuote::new(Some(0.01))
  let surface = @swaption.ConstantSwaptionVolatility::with_reference_date_quote(
    today,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    Following,
    @quotes.quote_handle(quote),
    day_counter,
    volatility_type=Normal,
  )
  let volatility = @observe.Handle::new((
    surface : &@swaption.SwaptionVolatilityStructure,
  ) => @observe.Observable::node(surface))
  volatility.link_to(Some(surface))
  (@time.Date::new(2025, 1, 2), curve, volatility, quote)
}

///|
test "Hagan single-payment replication matches a vanilla swaption with spread" {
  @observe.with_saved_settings(fn() raise {
    let (start, curve, volatility, quote) = hagan_test_market()
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      start,
    )
    for direction in [@swapbase.Payer, @swapbase.Receiver] {
      let vanilla = @coupons_swaps.MakeVanillaSwap::new(
          @time.Period::new(1, Years),
          index,
          fixed_rate=0.037,
        )
        .with_type(direction)
        .with_effective_date(start)
        .with_floating_leg_spread(0.005)
        .build()
      let irregular = @swaptions.IrregularSwap::new(
        direction,
        @swapbase.FixedVsFloatingSwap::fixed_leg(vanilla),
        @swapbase.FixedVsFloatingSwap::floating_leg(vanilla),
      )
      let irregular_option = @swaptions.IrregularSwaption::new(
        irregular, exercise,
      )
      let hagan = @swaptions.HaganIrregularSwaptionEngine::new(
        volatility,
        term_structure=curve,
      )
      irregular_option.set_pricing_engine(hagan)
      let vanilla_option = @rates_options.Swaption::new(vanilla, exercise)
      vanilla_option.set_pricing_engine(
        @swaption_basic.BachelierSwaptionEngine::new(curve, volatility),
      )
      quote.set_value(0.01)
      let price = @valuation.Instrument::npv(irregular_option)
      @testkit.assert_golden(
        price,
        @valuation.Instrument::npv(vanilla_option),
        atol=1.0e-8,
        rtol=0.0,
      )
      quote.set_value(0.02)
      let repriced = @valuation.Instrument::npv(irregular_option)
      assert_true(repriced > price)
      @testkit.assert_golden(
        repriced,
        @valuation.Instrument::npv(vanilla_option),
        atol=1.0e-8,
        rtol=0.0,
      )
    }
  })
}

///|
test "Hagan basket weights match the cash flows of an amortizing swap" {
  @observe.with_saved_settings(fn() raise {
    let (start, curve, volatility, _) = hagan_test_market()
    let index = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let middle = @time.Date::new(2026, 1, 2)
    let end = @time.Date::new(2026, 7, 2)
    let vanilla = @coupons_swaps.MakeVanillaSwap::new(
        @time.Period::new(1, Years),
        index,
        fixed_rate=0.04,
      )
      .with_effective_date(start)
      .with_termination_date(end)
      .build()
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let first = @core.FixedRateCoupon::new(
      middle, 2.0, 0.035, day_counter, start, middle,
    )
    let last = @core.FixedRateCoupon::new(
      end, 1.0, 0.04, day_counter, middle, end,
    )
    let floating_leg = @swapbase.FixedVsFloatingSwap::floating_leg(vanilla)
    let irregular = @swaptions.IrregularSwap::new(
      Payer,
      [first, last],
      floating_leg,
    )
    let basket = @swaptions.Basket::new(irregular, curve, volatility)
    assert_true(physical_equal(basket.swap(), irregular))
    let first_accrual = @core.Coupon::accrual_period(first)
    let last_accrual = @core.Coupon::accrual_period(last)
    let discount = curve.get()
    let first_annuity = first_accrual * discount.discount(middle)
    let total_annuity = first_annuity + last_accrual * discount.discount(end)
    let first_floating_leg = floating_leg.filter(cashflow => {
      @observe.Event::date(cashflow) <= middle
    })
    let first_rate = @core.CashFlows::npv(first_floating_leg, discount) /
      first_annuity
    let last_rate = @core.CashFlows::npv(floating_leg, discount) / total_annuity
    let lambda = 0.01
    let shift = basket.lambda()
    shift.val = lambda
    let weights = basket.weights()
    let last_weight = (1.0 + 0.04 * last_accrual) /
      (1.0 + (last_rate + lambda) * last_accrual)
    let first_weight = (
        1.0 +
        2.0 * 0.035 * first_accrual -
        (last_rate + lambda) * first_accrual * last_weight
      ) /
      (1.0 + (first_rate + lambda) * first_accrual)
    @testkit.assert_golden(weights[0], first_weight, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(weights[1], last_weight, atol=1.0e-12, rtol=0.0)
    let component = basket.component(1)
    assert_eq(@swapbase.Swap::maturity_date(component), end)
    let component_leg = @swapbase.FixedVsFloatingSwap::fixed_leg(component)
    let component_annuity = 10000.0 *
      @core.CashFlows::bps(component_leg, discount)
    @testkit.assert_golden(
      @swapbase.FixedVsFloatingSwap::fixed_rate(component) * component_annuity,
      (last_rate + lambda) * total_annuity,
      atol=1.0e-12,
      rtol=0.0,
    )
    @testkit.assert_golden(
      basket.call(lambda),
      -@valuation.Instrument::npv(irregular) -
      lambda * (first_weight * first_annuity + last_weight * total_annuity),
      atol=1.0e-12,
      rtol=0.0,
    )
    ignore(basket.compute())
    assert_eq(shift.val, 0.0)
  })
}
