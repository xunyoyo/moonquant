///|
priv struct BasketTestEngine {
  base : BasketGeneratingEngineBase
  last_date : () -> @time.Date raise
  swap_type : () -> @swapbase.SwapType raise
  value : (@time.Date, Double) -> Double raise
  initial : @linear_algebra.QlArray
}

///|
impl BasketGeneratingEngine for BasketTestEngine with fn basket_generating_engine_base(
  self,
) {
  self.base
}

///|
impl BasketGeneratingEngine for BasketTestEngine with fn underlying_npv(
  self,
  expiry,
  y,
) raise {
  (self.value)(expiry, y)
}

///|
impl BasketGeneratingEngine for BasketTestEngine with fn underlying_type(self) raise {
  (self.swap_type)()
}

///|
impl BasketGeneratingEngine for BasketTestEngine with fn underlying_last_date(
  self,
) raise {
  (self.last_date)()
}

///|
impl BasketGeneratingEngine for BasketTestEngine with fn initial_guess(self, _) {
  self.initial.copy()
}

///|
test "basket filters expired exercises, reads rebates before dispatch and matches an underlying swap" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 2)
    let expiry = @time.Date::new(2026, 6, 8)
    let maturity = @time.Period::new(5, @time.Years)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.04, day_counter)))
    let model : &@gaussian.Gaussian1dModel = @gaussian.Gsr::new(
      curve,
      [],
      [0.01],
      0.03,
    )
    let ibor = @ibor.Euribor6M::new(forwarding=curve).as_ibor_index()
    let calendar = @indexes.InterestRateIndex::fixing_calendar(ibor)
    let fixed_tenor = @time.Period::new(1, @time.Years)
    let index : &@coupons_swaps.SwapIndex = @coupons_swaps.SwapIndexBase::new(
      "Basket",
      maturity,
      2,
      @currencies.eur_currency(),
      calendar,
      fixed_tenor,
      @time.ModifiedFollowing,
      day_counter,
      ibor,
      discounting=curve,
    )
    let volatility : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_reference_date(
      today,
      calendar,
      @time.ModifiedFollowing,
      0.20,
      day_counter,
      shift=0.01,
    )
    let nominal = 100.0
    let strike = 0.05
    let rebate = 0.20
    let oas = 0.025
    let rebate_date = expiry.add_days(5)
    let swap = index.underlying_vanilla_swap(expiry)
    let match_context : BasketMatchHelper = {
      swap_type: @swapbase.Payer,
      model,
      index,
      expiry,
      max_maturity: 100.0,
      npv: 0.0,
      delta: 0.0,
      gamma: 0.0,
      h: 0.0001,
    }
    let engine : &BasketGeneratingEngine = BasketTestEngine::{
      base: BasketGeneratingEngineBase::new(
        model,
        @quotes.make_quote_handle(oas),
        curve,
      ),
      last_date: fn() raise { @swapbase.Swap::maturity_date(swap) },
      swap_type: fn() raise { @swapbase.Payer },
      value: fn(date, y) raise {
        match_context.swap_npv(swap, strike, nominal, y, 1.0) -
        rebate *
        model.zerobond_date(rebate_date, reference_date=date, y~, yts=curve) *
        @math.exp(-oas * day_counter.year_fraction(date, rebate_date))
      },
      initial: @linear_algebra.QlArray::from_buffer([nominal, 5.0, strike]),
    }
    let exercise = @valuation.BermudanExercise::new([today, expiry])
    let rebated = @valuation.RebatedExercise::with_rebates(
      exercise,
      [1.0, rebate],
      rebate_settlement_days=5,
    )
    let naive = engine.calibration_basket(
      rebated,
      index,
      volatility,
      basket_type=Naive,
    )
    let matched = engine.calibration_basket(rebated, index, volatility)
    assert_eq(naive.length(), 1)
    assert_eq(matched.length(), 1)
    for helper in [naive[0], matched[0]] {
      let base = @models.BlackCalibrationHelper::black_helper_base(helper)
      assert_eq(@quotes.Quote::value(base.volatility_handle().get()), 0.20)
      assert_eq(base.shift(), 0.01)
    }
    let expected = @calibrationhelpers.SwaptionHelper::with_exercise_date(
      expiry,
      maturity,
      @quotes.make_quote_handle(0.20),
      ibor,
      fixed_tenor,
      day_counter,
      @indexes.InterestRateIndex::day_counter(ibor),
      curve,
      strike~,
      nominal~,
      shift=0.01,
    )
    let expected_price = @models.BlackCalibrationHelper::market_value(expected)
    let matched_price = @models.BlackCalibrationHelper::market_value(matched[0])
    assert_true((matched_price - expected_price).abs() < 1.0e-8)

    let american = @valuation.RebatedExercise::new(
      @valuation.AmericanExercise::new(today, expiry),
    )
    for
      basket_type in [
        CalibrationBasketType::Naive,
        CalibrationBasketType::MaturityStrikeByDeltaGamma,
      ] {
      let outcome = Ok(
        engine.calibration_basket(american, index, volatility, basket_type~),
      ) catch {
        @base.QlError::Requirement(message) => Err(message)
        other => raise other
      }
      guard outcome is Err(error) else {
        fail("expected the rebate payment date error")
      }
      assert_true(error.contains("for american style exercises"))
    }
  })
}

///|
// Exercises the SwapIndex representation that exposes its floating index only
// through overnightIndex(). Tenor clones use the usual base-index behavior.
priv struct OvernightOnlySwapIndex {
  index : @coupons_swaps.OvernightIndexedSwapIndex
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn iborIndex(_) {
  None
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn fixedLegTenor(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegTenor(self.index)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn fixedLegConvention(
  self,
) {
  @coupons_swaps.SwapIndex::fixedLegConvention(self.index)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn exogenousDiscount(
  self,
) {
  @coupons_swaps.SwapIndex::exogenousDiscount(self.index)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn discountingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::discountingTermStructure(self.index)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn forwardingTermStructure(
  self,
) {
  @coupons_swaps.SwapIndex::forwardingTermStructure(self.index)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn overnightIndex(
  self,
) {
  @coupons_swaps.SwapIndex::overnightIndex(self.index)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn underlyingSwap(
  self,
  date,
) {
  @coupons_swaps.SwapIndex::underlyingSwap(self.index, date)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn clone(
  self,
  forwarding,
) {
  @coupons_swaps.SwapIndex::clone(self.index, forwarding)
}

///|
impl @coupons_swaps.SwapIndex for OvernightOnlySwapIndex with fn clone_with_tenor(
  self,
  tenor,
) {
  @coupons_swaps.SwapIndex::clone_with_tenor(self.index, tenor)
}

///|
impl @indexes.InterestRateIndex for OvernightOnlySwapIndex with fn base(self) {
  @indexes.InterestRateIndex::base(self.index)
}

///|
impl @indexes.InterestRateIndex for OvernightOnlySwapIndex with fn maturity_date(
  self,
  date,
) {
  @indexes.InterestRateIndex::maturity_date(self.index, date)
}

///|
impl @indexes.InterestRateIndex for OvernightOnlySwapIndex with fn forecast_fixing(
  self,
  date,
) {
  @indexes.InterestRateIndex::forecast_fixing(self.index, date)
}

///|
impl @observe.Observable for OvernightOnlySwapIndex with fn node(self) {
  @observe.Observable::node(self.index)
}

///|
impl @curvebase.Index for OvernightOnlySwapIndex with fn name(self) {
  @curvebase.Index::name(self.index)
}

///|
impl @curvebase.Index for OvernightOnlySwapIndex with fn fixing_calendar(self) {
  @curvebase.Index::fixing_calendar(self.index)
}

///|
impl @curvebase.Index for OvernightOnlySwapIndex with fn is_valid_fixing_date(
  self,
  date,
) {
  @curvebase.Index::is_valid_fixing_date(self.index, date)
}

///|
impl @curvebase.Index for OvernightOnlySwapIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing~ = false,
) {
  @curvebase.Index::fixing(self.index, date, forecast_todays_fixing~)
}

///|
suberror BasketHookError {
  BasketHookError(String)
}

///|
test "both basket helpers preserve an overnight-only index and propagate hook errors" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 2)
    let expiry = @time.Date::new(2026, 6, 8)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    curve.link_to(Some(@yield.FlatForward::with_rate(today, 0.04, dc)))
    let model : &@gaussian.Gaussian1dModel = @gaussian.Gsr::new(
      curve,
      [],
      [0.01],
      0.03,
    )
    let overnight = @ibor.Sofr::new(forwarding=curve).as_overnight_index()
    let tenor = @time.Period::new(3, @time.Months)
    let index : &@coupons_swaps.SwapIndex = OvernightOnlySwapIndex::{
      index: @coupons_swaps.OvernightIndexedSwapIndex::new(
        "Overnight",
        tenor,
        2,
        @currencies.usd_currency(),
        overnight,
      ),
    }
    let volatility : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_reference_date(
      today,
      @indexes.InterestRateIndex::fixing_calendar(overnight),
      @time.Following,
      0.20,
      dc,
    )
    let swap = index.clone_with_tenor(tenor).underlying_vanilla_swap(expiry)
    let context : BasketMatchHelper = {
      swap_type: @swapbase.Payer,
      model,
      index,
      expiry,
      max_maturity: 10.0,
      npv: 0.0,
      delta: 0.0,
      gamma: 0.0,
      h: 0.0001,
    }
    let fixture : BasketTestEngine = {
      base: BasketGeneratingEngineBase::new(
        model,
        @quotes.make_quote_handle(0.0),
        curve,
      ),
      last_date: fn() raise { @swapbase.Swap::maturity_date(swap) },
      swap_type: fn() raise { @swapbase.Payer },
      value: fn(_, y) raise { context.swap_npv(swap, 0.05, 100.0, y, 1.0) },
      initial: @linear_algebra.QlArray::from_buffer([100.0, 0.25, 0.05]),
    }
    let engine : &BasketGeneratingEngine = fixture
    let helpers = [
      engine.naive_basket_helper(expiry, index, volatility),
      engine.matched_basket_helper(expiry, index, volatility, 0.0, expiry),
    ]
    for helper in helpers {
      guard @coupons_swaps.as_overnight_indexed_swap(helper.underlying())
        is Some(ois) else {
        fail("expected an overnight indexed swap")
      }
      assert_true(
        physical_equal(
          ois.overnight_index().as_ibor_index(),
          overnight.as_ibor_index(),
        ),
      )
    }

    let exercise = @valuation.EuropeanExercise::new(expiry)
    for fail_at in [1, 2] {
      let mut calls = 0
      let failing : &BasketGeneratingEngine = BasketTestEngine::{
        ..fixture,
        last_date: fn() raise {
          calls += 1
          if calls == fail_at {
            raise BasketHookError("last date")
          }
          (fixture.last_date)()
        },
      }
      try
        failing.calibration_basket(
          exercise,
          index,
          volatility,
          basket_type=Naive,
        )
      catch {
        BasketHookError(message) => assert_eq(message, "last date")
        other => raise other
      } noraise {
        _ => fail("expected the last date error")
      }
      assert_eq(calls, fail_at)
    }
    let failing : &BasketGeneratingEngine = BasketTestEngine::{
      ..fixture,
      swap_type: fn() raise { raise BasketHookError("swap type") },
    }
    try failing.calibration_basket(exercise, index, volatility) catch {
      BasketHookError(message) => assert_eq(message, "swap type")
      other => raise other
    } noraise {
      _ => fail("expected the swap type error")
    }
  })
}
