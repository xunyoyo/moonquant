///|
struct MakeSwaptionTestEngine {
  node : @observe.Node
  core : @valuation.GenericEngine[
    @rates_options.SwaptionArguments,
    @valuation.InstrumentResults,
  ]
}

///|
fn MakeSwaptionTestEngine::new() -> Self {
  {
    node: @observe.Node::new(),
    core: @valuation.GenericEngine::new(
      @rates_options.SwaptionArguments::new(),
      @valuation.InstrumentResults::new(),
    ),
  }
}

///|
impl @observe.Observable for MakeSwaptionTestEngine with fn node(self) {
  self.node
}

///|
impl @valuation.AbstractPricingEngine for MakeSwaptionTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for MakeSwaptionTestEngine with fn calculate(
  self,
) raise {
  self.core.get_results().set_values(value=0.0)
}

///|
impl @rates_options.SwaptionEngine for MakeSwaptionTestEngine with fn core(self) {
  self.core
}

///|
test "MakeSwaption installs and clears its pricing engine" {
  @observe.with_saved_settings(fn() raise {
    let evaluation_date = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let currency = @currencies.eur_currency()
    let ibor_index = @indexes.IborIndex::new(
      "TestIbor",
      @time.Period::new(3, @time.Months),
      0,
      currency,
      calendar,
      @time.ModifiedFollowing,
      false,
      day_counter,
    )
    let swap_index : &@coupons.SwapIndex = @coupons.SwapIndexBase::new(
      "TestSwap",
      @time.Period::new(5, @time.Years),
      0,
      currency,
      calendar,
      @time.Period::new(1, @time.Years),
      @time.ModifiedFollowing,
      day_counter,
      ibor_index,
    )
    let engine : &@rates_options.SwaptionEngine = MakeSwaptionTestEngine::new()
    let swaption = MakeSwaption::new_with_fixing_date(
        swap_index,
        @time.Date::new(2026, 1, 2),
        strike=0.03,
      )
      .with_pricing_engine(Some(engine))
      .build()
    assert_true(@valuation.Instrument::pricing_engine(swaption) is Some(_))
    assert_eq(@valuation.Instrument::npv(swaption), 0.0)
    @valuation.Instrument::set_pricing_engine(swaption, None)
    assert_true(@valuation.Instrument::pricing_engine(swaption) is None)
  })
}

///|
test "MakeSwaption uses the swap index type and its own ATM fair rate" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(today))
    let fixing = @time.Date::new(2025, 2, 2)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let dc = @daycounters.Actual360::new().to_day_counter()
    let currency = @currencies.eur_currency()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(y => {
        @observe.Observable::node(y)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
    let overnight = @indexes.OvernightIndex::new(
      "TestON",
      0,
      currency,
      calendar,
      dc,
      forwarding=curve,
    )
    let tenor = @time.Period::new(3, @time.Months)
    let ois_index = @coupons.OvernightIndexedSwapIndex::new(
      "TestSimple",
      tenor,
      0,
      currency,
      overnight,
      averaging_method=@core.Simple,
    )
    let index_swap = ois_index.underlying_overnight_swap(fixing)
    let engine = @swapbase.DiscountingSwapEngine::new(
      discount_curve=curve,
      include_settlement_date_flows=false,
    )
    @swapbase.set_swap_pricing_engine(index_swap, engine)
    let expected = @swapbase.FixedVsFloatingSwap::fair_rate(index_swap)
    let ois = MakeSwaption::new(ois_index, @time.Period::new(1, @time.Months))
      .build()
      .underlying()
    assert_eq(ois.fixed_rate(), expected)
    guard @coupons.as_overnight_indexed_coupon(ois.floating_leg()[0])
      is Some(coupon) else {
      fail("expected an overnight coupon")
    }
    assert_true(coupon.averagingMethod() == @core.Compound)

    // An overnight rate index can also back an ordinary vanilla swap index.
    let vanilla_index = @coupons.SwapIndexBase::new(
      "TestVanillaON",
      tenor,
      0,
      currency,
      calendar,
      tenor,
      @time.ModifiedFollowing,
      dc,
      overnight.as_ibor_index(),
    )
    let index_swap = vanilla_index.underlying_vanilla_swap(fixing)
    @swapbase.set_swap_pricing_engine(index_swap, engine)
    let expected = @swapbase.FixedVsFloatingSwap::fair_rate(index_swap)
    let vanilla = MakeSwaption::new_with_fixing_date(vanilla_index, fixing)
      .build()
      .underlying()
    assert_eq(vanilla.fixed_rate(), expected)
    assert_true(@coupons.as_ibor_coupon(vanilla.floating_leg()[0]) is Some(_))
  })
}
