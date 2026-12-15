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
priv struct BoundBasketTestEngine {
  basket : BasketTestEngine
  core : @valuation.GenericEngine[
    FloatFloatSwaptionArguments,
    @valuation.InstrumentResults,
  ]
  nonstandard_core : @valuation.GenericEngine[
    NonstandardSwaptionArguments,
    @valuation.InstrumentResults,
  ]
}

///|
impl FloatFloatSwaptionEngine for BoundBasketTestEngine with fn core(self) {
  self.core
}

///|
impl NonstandardSwaptionEngine for BoundBasketTestEngine with fn core(self) {
  self.nonstandard_core
}

///|
impl @observe.Observable for BoundBasketTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for BoundBasketTestEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.core)
  @valuation.GenericEngine::reset(self.nonstandard_core)
  self.core.get_arguments().swap = None
  self.nonstandard_core.get_arguments().swap = None
}

///|
impl @valuation.AbstractPricingEngine for BoundBasketTestEngine with fn calculate(
  _,
) raise {
  fail("calibration basket must not calculate the price")
}

///|
impl @valuation.AbstractPricingEngine for BoundBasketTestEngine with fn publish_self(
  self,
) {
  publish_basket_generating_engine(self)
}

///|
impl BasketGeneratingEngine for BoundBasketTestEngine with fn basket_generating_engine_base(
  self,
) {
  BasketGeneratingEngine::basket_generating_engine_base(self.basket)
}

///|
impl BasketGeneratingEngine for BoundBasketTestEngine with fn underlying_npv(
  self,
  expiry,
  y,
) raise {
  BasketGeneratingEngine::underlying_npv(self.basket, expiry, y)
}

///|
impl BasketGeneratingEngine for BoundBasketTestEngine with fn underlying_type(
  self,
) raise {
  BasketGeneratingEngine::underlying_type(self.basket)
}

///|
impl BasketGeneratingEngine for BoundBasketTestEngine with fn underlying_last_date(
  self,
) raise {
  BasketGeneratingEngine::underlying_last_date(self.basket)
}

///|
impl BasketGeneratingEngine for BoundBasketTestEngine with fn initial_guess(
  self,
  exercise_date,
) raise {
  BasketGeneratingEngine::initial_guess(self.basket, exercise_date)
}

///|
fn BoundBasketTestEngine::new() -> Self raise {
  let date = @time.Date::new(2030, 1, 1)
  {
    basket: {
      base: BasketGeneratingEngineBase::with_handle(
        @observe.Handle::new(model => @observe.Observable::node(model)),
        @quotes.make_quote_handle(0.0),
        @observe.Handle::new(curve => @observe.Observable::node(curve)),
      ),
      last_date: fn() raise { date },
      swap_type: fn() raise { @swapbase.Payer },
      value: fn(_, _) raise { 0.0 },
      initial: @linear_algebra.QlArray::new(0),
    },
    core: @valuation.GenericEngine::new(
      FloatFloatSwaptionArguments::new(),
      @valuation.InstrumentResults::new(value=99.0),
    ),
    nonstandard_core: @valuation.GenericEngine::new(
      NonstandardSwaptionArguments::new(),
      @valuation.InstrumentResults::new(value=99.0),
    ),
  }
}

///|
priv struct PlainPricingEngine {
  core : @valuation.GenericEngine[
    FloatFloatSwaptionArguments,
    @valuation.InstrumentResults,
  ]
}

///|
impl @observe.Observable for PlainPricingEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for PlainPricingEngine with fn reset(self) {
  @valuation.GenericEngine::reset(self.core)
}

///|
impl @valuation.AbstractPricingEngine for PlainPricingEngine with fn calculate(
  _,
) raise {

}

///|
fn make_swaption_for_engine_conversion_test() -> (
  FloatFloatSwaption,
  NonstandardSwaption,
  &@coupons_swaps.SwapIndex,
  &@swaption.SwaptionVolatilityStructure,
) raise {
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let start = @time.Date::new(2025, 1, 6)
  @observe.Settings::set(evaluation_date=Some(start))
  let end = calendar.advance(start, 5, @time.Years)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve = @yield.FlatForward::with_rate(start, 0.04, day_counter)
  let curve_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  curve_handle.link_to(Some(curve))
  let ibor = @ibor.Euribor6M::new(forwarding=curve_handle).as_ibor_index()
  let schedule = @schedules.Schedule::new(
    start,
    end,
    @time.Period::new(6, @time.Months),
    calendar,
    @time.ModifiedFollowing,
    @time.ModifiedFollowing,
    @time.Forward,
    false,
  )
  let swap = @swaps.FloatFloatSwap::new(
    @swapbase.Payer,
    100.0,
    100.0,
    schedule,
    ibor,
    day_counter,
    schedule,
    ibor,
    day_counter,
  )
  let exercise_date = calendar.advance(start, 1, @time.Years)
  let exercise : &@valuation.Exercise = @valuation.BermudanExercise::new([
    exercise_date,
    exercise_date.add_days(30),
  ])
  let swaption = FloatFloatSwaption::new(swap, exercise)
  let index : &@coupons_swaps.SwapIndex = @coupons_swaps.SwapIndexBase::new(
    "conversion-test",
    @time.Period::new(5, @time.Years),
    2,
    @currencies.eur_currency(),
    calendar,
    @time.Period::new(1, @time.Years),
    @time.ModifiedFollowing,
    day_counter,
    ibor,
    discounting=curve_handle,
  )
  let volatility : &@swaption.SwaptionVolatilityStructure = @swaption.ConstantSwaptionVolatility::with_reference_date(
    start,
    calendar,
    @time.ModifiedFollowing,
    0.20,
    day_counter,
  )
  let standard = @rates_options.Swaption::new(
    index.underlying_vanilla_swap(exercise_date),
    exercise,
  )
  (swaption, NonstandardSwaption::from_swaption(standard), index, volatility)
}

///|
test "bound abstract pricing engines convert to basket-generating engines" {
  @observe.with_saved_settings(() => {
    let date = @time.Date::new(2030, 1, 1)
    let dual = BoundBasketTestEngine::new()
    let core = dual.core
    let nonstandard_core = dual.nonstandard_core
    let recovered = match as_basket_generating_engine(dual) {
      Some(engine) => engine
      None => fail("expected basket-generating engine conversion")
    }
    assert_eq(BasketGeneratingEngine::underlying_last_date(recovered), date)

    let plain_core = @valuation.GenericEngine::new(
      FloatFloatSwaptionArguments::new(),
      @valuation.InstrumentResults::new(),
    )
    let plain : &@valuation.AbstractPricingEngine = PlainPricingEngine::{
      core: plain_core,
    }
    assert_true(as_basket_generating_engine(plain) is None)

    let (swaption, nonstandard, index, volatility) = make_swaption_for_engine_conversion_test()
    let float_float_dates = @valuation.Exercise::dates(swaption.exercise())
    let nonstandard_dates = @valuation.Exercise::dates(nonstandard.exercise())
    assert_eq(float_float_dates.length(), 2)
    assert_eq(nonstandard_dates.length(), 2)
    assert_eq(float_float_dates[0], nonstandard_dates[0])
    assert_eq(float_float_dates[1], nonstandard_dates[1])
    let error_message = "engine is not a basket generating engine"
    assert_basket_engine_requirement(
      () => swaption.calibrationBasket(index, volatility),
      error_message,
      failure=true,
    )
    assert_basket_engine_requirement(
      () => nonstandard.calibrationBasket(index, volatility),
      error_message,
      failure=true,
    )
    swaption.set_pricing_engine(dual)
    assert_eq(
      swaption.calibrationBasket(index, volatility, basket_type=Naive).length(),
      2,
    )
    assert_true(core.get_arguments().swap is Some(_))
    assert_true(core.get_results().value is None)
    nonstandard.set_pricing_engine(dual)
    assert_eq(
      nonstandard
      .calibrationBasket(index, volatility, basket_type=Naive)
      .length(),
      2,
    )
    assert_true(nonstandard_core.get_arguments().swap is Some(_))
    assert_true(nonstandard_core.get_results().value is None)
    let binding = @valuation.EngineBinding::new(
      plain,
      plain_core,
      fn(arguments) raise { swaption.setupArguments(arguments) },
      fn(_) {  },
    )
    @valuation.Instrument::set_pricing_engine(swaption, Some(binding))
    @valuation.Instrument::set_pricing_engine(nonstandard, Some(binding))
    assert_basket_engine_requirement(
      () => swaption.calibrationBasket(index, volatility),
      error_message,
      failure=true,
    )
    assert_basket_engine_requirement(
      () => nonstandard.calibrationBasket(index, volatility),
      error_message,
      failure=true,
    )
  })
}

///|
test "calibration baskets prepare the current Instrument binding" {
  @observe.with_saved_settings(() => {
    let (float_float, converted, index, volatility) = make_swaption_for_engine_conversion_test()
    let direct = NonstandardSwaption::new(
      converted.underlyingSwap(),
      converted.exercise(),
    )
    let typed = BoundBasketTestEngine::new()
    let first = BoundBasketTestEngine::new()
    let second = BoundBasketTestEngine::new()
    let invalid_binding = BoundBasketTestEngine::new()

    fn float_float_binding(
      swaption : FloatFloatSwaption,
      engine : BoundBasketTestEngine,
    ) {
      @valuation.EngineBinding::new(
        engine,
        engine.core,
        fn(arguments) raise { swaption.setupArguments(arguments) },
        fn(_) {  },
      )
    }
    fn nonstandard_binding(
      swaption : NonstandardSwaption,
      engine : BoundBasketTestEngine,
    ) {
      @valuation.EngineBinding::new(
        engine,
        engine.nonstandard_core,
        fn(arguments) raise { swaption.setupArguments(arguments) },
        fn(_) {  },
      )
    }
    fn assert_float_float_basket(engine : BoundBasketTestEngine) raise {
      assert_eq(
        float_float
        .calibrationBasket(index, volatility, basket_type=Naive)
        .length(),
        2,
      )
      let arguments = engine.core.get_arguments()
      assert_true(
        arguments.swap is Some(swap) &&
        physical_equal(swap, float_float.underlyingSwap()),
      )
      assert_true(arguments.exercise is Some(_))
      assert_true(engine.core.get_results().value is None)
    }
    fn assert_nonstandard_basket(
      swaption : NonstandardSwaption,
      engine : BoundBasketTestEngine,
    ) raise {
      assert_eq(
        swaption
        .calibrationBasket(index, volatility, basket_type=Naive)
        .length(),
        2,
      )
      let arguments = engine.nonstandard_core.get_arguments()
      assert_true(
        arguments.swap is Some(swap) &&
        physical_equal(swap, swaption.underlyingSwap()),
      )
      assert_true(arguments.exercise is Some(_))
      assert_true(engine.nonstandard_core.get_results().value is None)
    }

    @valuation.Instrument::set_pricing_engine(
      float_float,
      Some(float_float_binding(float_float, first)),
    )
    assert_float_float_basket(first)
    for swaption in [direct, converted] {
      @valuation.Instrument::set_pricing_engine(
        swaption,
        Some(nonstandard_binding(swaption, first)),
      )
      assert_nonstandard_basket(swaption, first)
    }

    float_float.set_pricing_engine(typed)
    @valuation.Instrument::set_pricing_engine(
      float_float,
      Some(float_float_binding(float_float, second)),
    )
    assert_float_float_basket(second)
    assert_true(typed.core.get_arguments().swap is None)
    for swaption in [direct, converted] {
      swaption.set_pricing_engine(typed)
      @valuation.Instrument::set_pricing_engine(
        swaption,
        Some(nonstandard_binding(swaption, second)),
      )
      assert_nonstandard_basket(swaption, second)
      assert_true(typed.nonstandard_core.get_arguments().swap is None)
    }

    @valuation.Instrument::set_pricing_engine(
      float_float,
      Some(
        @valuation.EngineBinding::new(
          invalid_binding,
          invalid_binding.core,
          fn(_) {  },
          fn(_) {  },
        ),
      ),
    )
    assert_basket_engine_requirement(
      () => float_float.calibrationBasket(index, volatility),
      "index1 is null",
    )
    assert_true(invalid_binding.core.get_results().value is None)
    for swaption in [direct, converted] {
      @valuation.Instrument::set_pricing_engine(
        swaption,
        Some(
          @valuation.EngineBinding::new(
            invalid_binding,
            invalid_binding.nonstandard_core,
            fn(_) {  },
            fn(_) {  },
          ),
        ),
      )
      assert_basket_engine_requirement(
        () => swaption.calibrationBasket(index, volatility),
        "underlying non standard swap not set",
      )
    }
    assert_true(typed.core.get_arguments().swap is None)
    assert_true(typed.nonstandard_core.get_arguments().swap is None)

    let invalid_float_float = FloatFloatSwaption::new(
      float_float.underlyingSwap(),
      float_float.exercise(),
      settlement_method=@rates_options.ParYieldCurve,
    )
    let invalid_nonstandard = NonstandardSwaption::new(
      direct.underlyingSwap(),
      direct.exercise(),
      settlement_method=@rates_options.ParYieldCurve,
    )
    @valuation.Instrument::set_pricing_engine(
      invalid_float_float,
      Some(float_float_binding(invalid_float_float, first)),
    )
    @valuation.Instrument::set_pricing_engine(
      invalid_nonstandard,
      Some(nonstandard_binding(invalid_nonstandard, first)),
    )
    let settlement_error = "invalid settlement method for physical settlement"
    assert_basket_engine_requirement(
      () => {
        invalid_float_float.calibrationBasket(
          index,
          volatility,
          basket_type=Naive,
        )
      },
      settlement_error,
    )
    assert_basket_engine_requirement(
      () => {
        invalid_nonstandard.calibrationBasket(
          index,
          volatility,
          basket_type=Naive,
        )
      },
      settlement_error,
    )

    @valuation.Instrument::set_pricing_engine(float_float, None)
    assert_basket_engine_requirement(
      () => float_float.calibrationBasket(index, volatility),
      "engine is not a basket generating engine",
      failure=true,
    )
    for swaption in [direct, converted] {
      @valuation.Instrument::set_pricing_engine(swaption, None)
      assert_basket_engine_requirement(
        () => swaption.calibrationBasket(index, volatility),
        "engine is not a basket generating engine",
        failure=true,
      )
    }
  })
}

///|
fn assert_basket_engine_requirement(
  calculate : () -> Array[&@models.BlackCalibrationHelper] raise,
  expected : String,
  failure~ : Bool = false,
) -> Unit raise {
  let outcome = Ok(calculate()) catch {
    @base.QlError::Requirement(message) if !failure => Err(message)
    @base.QlError::Failure(message) if failure => Err(message)
    other => raise other
  }
  guard outcome is Err(message) else {
    fail("expected a calibration basket error")
  }
  assert_eq(message, expected)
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
