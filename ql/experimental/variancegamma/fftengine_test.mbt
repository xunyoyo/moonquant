///|
struct UnrelatedInstrumentFixture {
  base : @valuation.InstrumentBase
  node : @observe.Node
}

///|
impl @observe.Observable for UnrelatedInstrumentFixture with fn node(self) {
  self.node
}

///|
impl @valuation.Instrument for UnrelatedInstrumentFixture with fn base(self) {
  self.base
}

///|
impl @valuation.Instrument for UnrelatedInstrumentFixture with fn is_expired(_) raise {
  false
}

///|
test "VanillaOption Instrument conversion clears publication slot" {
  let expiry = @time.Date::new(2026, 9, 15)
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
  let exercise = @valuation.EuropeanExercise::new(expiry)
  let option = @options.VanillaOption::new(payoff, exercise)
  let instrument : &@valuation.Instrument = option
  guard @options.as_vanilla_option(instrument) is Some(converted) else {
    fail("VanillaOption conversion failed")
  }
  assert_true(physical_equal(option, converted))

  let other : UnrelatedInstrumentFixture = {
    base: @valuation.InstrumentBase::new(),
    node: @observe.Node::new(),
  }
  let other_instrument : &@valuation.Instrument = other
  assert_true(@options.as_vanilla_option(other_instrument) is None)
  guard @options.as_vanilla_option(instrument) is Some(converted_again) else {
    fail("VanillaOption conversion was contaminated by another Instrument")
  }
  assert_true(physical_equal(option, converted_again))
  assert_true(@options.as_vanilla_option(other_instrument) is None)
}

///|
struct FftTestEngine {
  state : @variancegamma.FFTEngineBase
  process : @variancegamma.VarianceGammaProcess
  prepared_expiries : Array[@time.Date]
  clone_count : Ref[Int32]
  mut failing_expiry : @time.Date?
}

///|
fn FftTestEngine::new(
  process : @variancegamma.VarianceGammaProcess,
  clone_count : Ref[Int32],
  failing_expiry? : @time.Date,
) -> FftTestEngine raise @base.QlError {
  {
    state: @variancegamma.FFTEngineBase::new(process, 0.05),
    process,
    prepared_expiries: [],
    clone_count,
    failing_expiry,
  }
}

///|
impl @observe.Observable for FftTestEngine with fn node(self) {
  @observe.Observable::node(self.state.core)
}

///|
impl @instruments.OneAssetOptionEngine for FftTestEngine with fn core(self) {
  self.state.core
}

///|
impl @valuation.AbstractPricingEngine for FftTestEngine with fn reset(self) {
  self.state.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for FftTestEngine with fn calculate(self) raise {
  @variancegamma.FFTEngine::calculate_fft(self)
}

///|
impl @variancegamma.FFTEngine for FftTestEngine with fn fft_base(self) {
  self.state
}

///|
impl @variancegamma.FFTEngine for FftTestEngine with fn clone(self) raise {
  self.clone_count.val += 1
  FftTestEngine::new(
    self.process,
    self.clone_count,
    failing_expiry?=self.failing_expiry,
  )
}

///|
impl @variancegamma.FFTEngine for FftTestEngine with fn precalculate_expiry(
  self,
  expiry,
) raise {
  self.prepared_expiries.push(expiry)
  if self.failing_expiry == Some(expiry) {
    @base.ql_fail("fixture expiry outside curve range")
  }
}

///|
impl @variancegamma.FFTEngine for FftTestEngine with fn complex_fourier_transform(
  _,
  _,
) raise {
  // Isolate put-call parity from the model's call-price contribution.
  @complex.Complex::new(0.0)
}

///|
impl @variancegamma.FFTEngine for FftTestEngine with fn discount_factor(
  self,
  expiry,
) raise {
  self.process.risk_free_rate().get().discount(expiry)
}

///|
impl @variancegamma.FFTEngine for FftTestEngine with fn dividend_yield(
  self,
  expiry,
) raise {
  self.process.dividend_yield().get().discount(expiry)
}

///|
fn fft_test_curve(
  today : @time.Date,
  rate : @quotes.SimpleQuote,
) -> &@yield.YieldTermStructure raise @base.QlError {
  @yield.FlatForward::new(
    today,
    @quotes.quote_handle(rate),
    day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
  )
}

///|
fn fft_test_curve_handle(
  today : @time.Date,
  rate : @quotes.SimpleQuote,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let handle = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  handle.link_to(Some(fft_test_curve(today, rate)))
  handle
}

///|
fn fft_test_put(
  expiry : @time.Date,
) -> @options.VanillaOption raise @base.QlError {
  @options.VanillaOption::new(
    @instruments.PlainVanillaPayoff::new(@valuation.Put, 120.0),
    @valuation.EuropeanExercise::new(expiry),
  )
}

///|
fn fft_test_calculate(
  engine : &@variancegamma.FFTEngine,
  option : @options.VanillaOption,
) -> Double raise {
  let core = @instruments.OneAssetOptionEngine::core(engine)
  @valuation.OptionInstrument::setup_arguments(option, core.get_arguments())
  @valuation.AbstractPricingEngine::calculate(engine)
  guard core.get_results().instrument_results.value is Some(value) else {
    fail("missing FFT price")
  }
  value
}

///|
test "FFT cache uses payoff identity and isolates cloned valuations" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(365)
    let expired = today.sub_days(1)
    let spot = @quotes.make_quote_handle(100.0)
    let rate = @quotes.SimpleQuote::new(Some(0.0))
    let curve = fft_test_curve_handle(expired, rate)
    let process = @variancegamma.VarianceGammaProcess::new(
      spot, curve, curve, 0.2, 0.25, 0.0,
    )
    let clones = Ref(0)
    let engine = FftTestEngine::new(process, clones)
    let first = fft_test_put(expiry)
    let second = fft_test_put(expiry)
    let distinct = fft_test_put(expiry)
    @variancegamma.FFTEngine::precalculate(engine, [first, second])
    assert_eq(fft_test_calculate(engine, first), 20.0)
    assert_eq(fft_test_calculate(engine, second), 20.0)
    assert_eq(clones.val, 0)
    assert_eq(fft_test_calculate(engine, distinct), 20.0)
    assert_eq(clones.val, 1)
    assert_eq(fft_test_calculate(engine, first), 20.0)
    assert_eq(clones.val, 1)
    assert_eq(engine.prepared_expiries.length(), 1)
    assert_eq(fft_test_calculate(engine, fft_test_put(expired)), 0.0)
    assert_eq(clones.val, 2)

    engine.failing_expiry = Some(expiry)
    let failure = Ok(fft_test_calculate(engine, distinct)) catch {
      error => Err(error)
    }
    assert_true(
      failure
      is Err(@base.QlError::Failure("fixture expiry outside curve range")),
    )
    assert_eq(fft_test_calculate(engine, second), 20.0)
    assert_eq(clones.val, 3)
    assert_eq(engine.prepared_expiries.length(), 1)
  })
}

///|
test "FFT precomputation visits expiries in order and retains the completed group" {
  let today = @time.Date::new(2026, 9, 14)
  let near = today.add_days(365)
  let far = today.add_days(730)
  let rate = @quotes.SimpleQuote::new(Some(0.0))
  let curve = fft_test_curve_handle(today, rate)
  let process = @variancegamma.VarianceGammaProcess::new(
    @quotes.make_quote_handle(100.0),
    curve,
    curve,
    0.2,
    0.25,
    0.0,
  )
  let clones = Ref(0)
  let engine = FftTestEngine::new(process, clones, failing_expiry=far)
  let near_option = fft_test_put(near)
  let failure = Ok(
    @variancegamma.FFTEngine::precalculate(engine, [
      fft_test_put(far),
      near_option,
    ]),
  ) catch {
    error => Err(error)
  }
  assert_true(
    failure is Err(@base.QlError::Failure("fixture expiry outside curve range")),
  )
  assert_eq(engine.prepared_expiries.map(date => date.serial_number()), [
    near.serial_number(),
    far.serial_number(),
  ])
  assert_eq(fft_test_calculate(engine, near_option), 20.0)
  assert_eq(clones.val, 0)
}

///|
test "FFT cache observes changes and relinks of process inputs" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 9, 14)
    @observe.Settings::set(evaluation_date=Some(today))
    let expiry = today.add_days(365)
    let spot = @quotes.SimpleQuote::new(Some(100.0))
    let dividend = @quotes.SimpleQuote::new(Some(0.0))
    let interest = @quotes.SimpleQuote::new(Some(0.0))
    let dividend_handle = fft_test_curve_handle(today, dividend)
    let interest_handle = fft_test_curve_handle(today, interest)
    let process = @variancegamma.VarianceGammaProcess::new(
      @quotes.quote_handle(spot),
      dividend_handle,
      interest_handle,
      0.2,
      0.25,
      0.0,
    )
    let clones = Ref(0)
    let engine = FftTestEngine::new(process, clones)
    let option = fft_test_put(expiry)
    option.set_pricing_engine(engine)

    fn check_change(change : () -> Unit raise) -> Unit raise {
      @variancegamma.FFTEngine::precalculate(engine, [option])
      let cached_price = fft_test_calculate(engine, option)
      let clone_count = clones.val
      change()
      let price = @valuation.Instrument::npv(option)
      let expected = -@quotes.Quote::value(spot) *
        dividend_handle.get().discount(expiry) +
        120.0 * interest_handle.get().discount(expiry)
      assert_eq(price, expected)
      assert_true(price != cached_price)
      assert_eq(clones.val, clone_count + 1)
    }

    check_change(fn() { spot.set_value(110.0) })
    check_change(fn() { dividend.set_value(0.02) })
    check_change(fn() { interest.set_value(0.01) })
    check_change(fn() raise {
      dividend_handle.link_to(
        Some(fft_test_curve(today, @quotes.SimpleQuote::new(Some(0.04)))),
      )
    })
    check_change(fn() raise {
      interest_handle.link_to(
        Some(fft_test_curve(today, @quotes.SimpleQuote::new(Some(0.03)))),
      )
    })
    @variancegamma.FFTEngine::precalculate(engine, [option])
    let clone_count = clones.val
    @variancegamma.FFTEngine::update(engine)
    ignore(fft_test_calculate(engine, option))
    assert_eq(clones.val, clone_count + 1)
  })
}
