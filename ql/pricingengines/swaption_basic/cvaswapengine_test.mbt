// Ported from QuantLib v1.44 ql/pricingengines/swap/cvaswapengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Jose Aparicio

///|
struct CvaTestSwaptionEngine {
  core : @valuation.GenericEngine[
    @rates_options.SwaptionArguments,
    @valuation.InstrumentResults,
  ]
  prices : Array[Double]
  observed : Array[(@time.Date, @swapbase.SwapType, Double)]
}

///|
impl @observe.Observable for CvaTestSwaptionEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @rates_options.SwaptionEngine for CvaTestSwaptionEngine with fn core(self) {
  self.core
}

///|
impl @valuation.AbstractPricingEngine for CvaTestSwaptionEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for CvaTestSwaptionEngine with fn publish_self(
  self,
) {
  @rates_options.publish_swaption_engine(self)
}

///|
impl @valuation.AbstractPricingEngine for CvaTestSwaptionEngine with fn calculate(
  self,
) raise {
  let args = self.core.get_arguments()
  guard args.exercise is Some(exercise) && args.swap is Some(swap) else {
    fail("expected swaption arguments")
  }
  let value = self.prices[self.observed.length()]
  self.observed.push(
    (
      @valuation.Exercise::last_date(exercise),
      args.swap_type,
      @swapbase.FixedVsFloatingSwap::fixed_rate(swap),
    ),
  )
  self.core.get_results().set_values(value~)
}

///|
fn cva_test_credit_curve(
  reference_date : @time.Date,
  hazard_rate : Double,
) -> @observe.Handle[&@credit.DefaultProbabilityTermStructure] raise @base.QlError {
  let handle : @observe.Handle[&@credit.DefaultProbabilityTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(
    Some(
      @credit.FlatHazardRate::with_reference_date(
        reference_date,
        @quotes.Value(hazard_rate),
        @daycounters.Actual365Fixed::new().to_day_counter(),
      ),
    ),
  )
  handle
}

///|
test "CounterpartyAdjSwapEngine weights both exposure directions by interval default probabilities" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(include_reference_date_events=false)
    let fixture = black_swaption_fixture(@time.Date::new(2025, 1, 2))
    let price_date = @time.Date::new(2025, 2, 3)
    let counterparty_curve = cva_test_credit_curve(price_date, 0.03)
    let investor_curve = cva_test_credit_curve(price_date, 0.07)
    let recovery = 0.40
    let investor_recovery_rate = 0.60
    let strike = 0.045
    let swap = black_swap(
      fixture,
      @time.Period::new(2, @time.Years),
      @time.Date::new(2025, 4, 2),
      strike,
      0.0,
      @swapbase.Payer,
    )
    let base_npv = @valuation.Instrument::npv(swap)
    let fixed_npv = @swapbase.FixedVsFloatingSwap::fixed_leg_npv(swap)
    let floating_npv = @swapbase.FixedVsFloatingSwap::floating_leg_npv(swap)
    let pay_dates = @swapbase.FixedVsFloatingSwap::fixed_leg(swap).map(cashflow => {
      @observe.Event::date(cashflow)
    })
    assert_eq(pay_dates.length(), 2)
    let swaption_engine : CvaTestSwaptionEngine = {
      core: @valuation.GenericEngine::new(
        @rates_options.SwaptionArguments::new(),
        @valuation.InstrumentResults::new(),
      ),
      prices: [0.10, 0.15, 0.03, 0.045],
      observed: [],
    }
    let handle : @observe.Handle[&@valuation.AbstractPricingEngine] = @observe.Handle::new(engine => {
        @observe.Observable::node(engine)
      },
    )
    handle.link_to(Some(swaption_engine))
    let engine = @swaption_basic.CounterpartyAdjSwapEngine::new(
      fixture.curve,
      handle,
      counterparty_curve,
      recovery,
      investor_curve~,
      investor_recovery_rate~,
    )
    @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, engine)
    let value = @valuation.Instrument::npv(swap)
    let first_pay = pay_dates[0]
    let maturity = pay_dates[1]
    let counterparty = counterparty_curve.get()
    let investor = investor_curve.get()
    let cva = (1.0 - recovery) *
      (
        0.10 *
        counterparty.default_probability_between_dates(price_date, first_pay) +
        0.03 *
        counterparty.default_probability_between_dates(first_pay, maturity)
      )
    let dva = (1.0 - investor_recovery_rate) *
      (
        0.15 * investor.default_probability_between_dates(price_date, first_pay) +
        0.045 * investor.default_probability_between_dates(first_pay, maturity)
      )
    @testkit.assert_golden(value, base_npv - cva + dva, atol=1.0e-12, rtol=0.0)
    @testkit.assert_golden(
      @swapbase.FixedVsFloatingSwap::fair_rate(swap),
      -strike * (floating_npv - cva + dva) / fixed_npv,
      atol=1.0e-12,
      rtol=0.0,
    )
    let expected = [
      (price_date, @swapbase.Payer),
      (price_date, @swapbase.Receiver),
      (first_pay, @swapbase.Payer),
      (first_pay, @swapbase.Receiver),
    ]
    assert_eq(swaption_engine.observed.length(), expected.length())
    for i, entry in swaption_engine.observed {
      let (exercise_date, swap_type, exercise_strike) = entry
      assert_eq(exercise_date, expected[i].0)
      assert_true(swap_type == expected[i].1)
      @testkit.assert_golden(
        exercise_strike,
        -strike * floating_npv / fixed_npv,
        atol=1.0e-12,
        rtol=0.0,
      )
    }

    // Relinking invalidates the swap and incompatible live arguments fail.
    handle.link_to(
      Some(@swapbase.DiscountingSwapEngine::new(discount_curve=fixture.curve)),
    )
    let repriced = Ok(@valuation.Instrument::npv(swap)) catch {
      error => Err(error)
    }
    assert_true(
      repriced is Err(@base.QlError::Requirement("wrong argument type")),
    )
  })
}

///|
test "CounterpartyAdjSwapEngine observes Black volatility quote changes" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(include_reference_date_events=false)
    let fixture = black_swaption_fixture(@time.Date::new(2025, 1, 2))
    let curve = cva_test_credit_curve(@time.Date::new(2025, 2, 3), 0.03)
    let swap = black_swap(
      fixture,
      @time.Period::new(2, @time.Years),
      @time.Date::new(2025, 4, 2),
      0.045,
      0.0,
      @swapbase.Payer,
    )
    let constant_engine = @swaption_basic.CounterpartyAdjSwapEngine::with_constant_vol(
      fixture.curve,
      0.20,
      curve,
      0.40,
    )
    @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, constant_engine)
    let constant_value = @valuation.Instrument::npv(swap)

    let quote = @quotes.SimpleQuote::new(Some(0.20))
    let quote_engine = @swaption_basic.CounterpartyAdjSwapEngine::with_quote(
      fixture.curve,
      @quotes.quote_handle(quote),
      curve,
      0.40,
    )
    @swapbase.set_fixed_vs_floating_swap_pricing_engine(swap, quote_engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(swap),
      constant_value,
      atol=1.0e-12,
      rtol=0.0,
    )
    quote.set_value(0.35)
    assert_true(@valuation.Instrument::npv(swap) < constant_value)
  })
}
