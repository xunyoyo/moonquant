///|
fn mtm_results_test_swap(
  start : @time.Date,
) -> @fx.MtMCrossCurrencyBasisSwap raise @base.QlError {
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let schedule = @schedules.Schedule::from_dates(
    [start, start.add_days(365)],
    calendar~,
  )
  let currency : @currency.Currency = Default::default()
  let index = @indexes.IborIndex::new(
    "MTM RESULTS TEST",
    @time.Period::new(1, @time.Years),
    0,
    currency,
    calendar,
    @time.Unadjusted,
    false,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  @fx.MtMCrossCurrencyBasisSwap::new(
    @fx.PayFxBaseCurrency,
    100.0,
    currency,
    schedule,
    index,
    0.01,
    1.0,
    125.0,
    currency,
    schedule,
    index,
    0.02,
    1.0,
    false,
  )
}

///|
struct MtMResultsTestEngine {
  core : @valuation.GenericEngine[
    @fx.MtMCrossCurrencyBasisSwapArguments,
    @fx.MtMCrossCurrencyBasisSwapResults,
  ]
  calls : Ref[Int32]
}

///|
impl @observe.Observable for MtMResultsTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for MtMResultsTestEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for MtMResultsTestEngine with fn calculate(
  self,
) raise {
  self.calls.val += 1
  assert_eq(self.calls.val, 1)
  let args = self.core.get_arguments()
  assert_eq(args.resetting_leg_index, 1)
  assert_eq(args.constant_leg_index, 0)
  assert_eq(args.fx_base_spread, 0.01)
  assert_eq(args.fx_quote_spread, 0.02)
  let results = self.core.get_results()
  results.swap_results.swap_results.instrument_results.set_values(value=200.0)
  results.swap_results.swap_results.leg_bps = [-2.0, 4.0]
  results.swap_results.in_ccy_leg_bps = [-1.0, 1.0]
  results.fx_reset_rates = [1.25]
  results.fx_reset_notionals = [125.0]
}

///|
impl @fx.MtMCrossCurrencyBasisSwapEngine for MtMResultsTestEngine with fn mtm_core(
  self,
) {
  self.core
}

///|
test "MtM engine derives both fair spreads from its own results in one calculation" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let swap = mtm_results_test_swap(today.add_days(7))
    let engine = MtMResultsTestEngine::{
      core: @valuation.GenericEngine::new(
        @fx.MtMCrossCurrencyBasisSwapArguments::new(),
        @fx.MtMCrossCurrencyBasisSwapResults::new(),
      ),
      calls: Ref(0),
    }
    @fx.set_mtm_cross_currency_basis_swap_pricing_engine(swap, engine)
    assert_eq(swap.in_ccy_leg_bps(1), 1.0)
    assert_eq(@valuation.Instrument::npv(swap), 200.0)
    assert_eq(swap.fairFxBaseSpread(), 0.01 - 200.0 / (-2.0 / 1.0e-4))
    assert_eq(swap.fairFxQuoteSpread(), 0.02 - 200.0 / (4.0 / 1.0e-4))
    assert_eq(swap.fxResetRates(), [1.25])
    assert_eq(swap.fxResetNotionals(), [125.0])
    assert_eq(engine.calls.val, 1)
  })
}

///|
test "MtM fetch accepts explicit spreads before an engine is attached and handles plain cross-currency results" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let swap = mtm_results_test_swap(today.add_days(7))
    let mtm = @fx.MtMCrossCurrencyBasisSwapResults::new()
    mtm.swap_results.swap_results.instrument_results.set_values(value=100.0)
    mtm.fair_fx_base_spread = 0.06
    mtm.fair_fx_quote_spread = 0.07
    mtm.fx_reset_rates = [1.25]
    mtm.fx_reset_notionals = [125.0]
    swap.fetchResults(mtm)
    @valuation.Instrument::set_calculated(swap, true)
    assert_eq(swap.fairFxBaseSpread(), 0.06)
    assert_eq(swap.fairFxQuoteSpread(), 0.07)
    assert_eq(swap.fxResetRates(), [1.25])
    assert_eq(swap.fxResetNotionals(), [125.0])

    let plain = @swaps.CrossCurrencySwapResults::new()
    plain.swap_results.instrument_results.set_values(value=200.0)
    plain.swap_results.leg_bps = [-4.0, 2.0]
    swap.fetch_cross_currency_results(plain)
    assert_eq(swap.fairFxBaseSpread(), 0.01 - 200.0 / (-4.0 / 1.0e-4))
    assert_eq(swap.fairFxQuoteSpread(), 0.02 - 200.0 / (2.0 / 1.0e-4))
    assert_true(swap.fxResetRates().is_empty())
    assert_true(swap.fxResetNotionals().is_empty())

    mtm.fair_fx_quote_spread = @base.null()
    mtm.swap_results.swap_results.leg_bps = [0.0, 2.0]
    swap.fetchResults(mtm)
    assert_eq(swap.fairFxBaseSpread(), 0.06)
    assert_eq(swap.fairFxQuoteSpread(), 0.02 - 100.0 / (2.0 / 1.0e-4))

    plain.swap_results.leg_bps = [@base.null(), 2.0]
    swap.fetch_cross_currency_results(plain)
    let missing = Ok(swap.fairFxBaseSpread()) catch { error => Err(error) }
    assert_true(
      missing
      is Err(@base.QlError::Requirement("Fair FX-base spread is not available")),
    )
    assert_eq(swap.fairFxQuoteSpread(), 0.02 - 200.0 / (2.0 / 1.0e-4))

    plain.swap_results.leg_bps = [0.0, 2.0]
    let zero_base = Ok(swap.fetch_cross_currency_results(plain)) catch {
      error => Err(error)
    }
    assert_true(
      zero_base
      is Err(
        @base.QlError::Requirement(
          "cannot calculate fair FX-base spread: null leg BPS",
        ),
      ),
    )
    mtm.swap_results.swap_results.leg_bps = [0.0, 0.0]
    let zero_quote = Ok(swap.fetchResults(mtm)) catch { error => Err(error) }
    assert_true(
      zero_quote
      is Err(
        @base.QlError::Requirement(
          "cannot calculate fair FX-quote spread: null leg BPS",
        ),
      ),
    )
  })
}
