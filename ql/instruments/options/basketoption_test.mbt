///|
struct BasketTestEngine {
  core : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  prices : @linear_algebra.QlArray
}

///|
impl @observe.Observable for BasketTestEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl @valuation.AbstractPricingEngine for BasketTestEngine with fn reset(self) {
  self.core.reset()
}

///|
impl @valuation.AbstractPricingEngine for BasketTestEngine with fn calculate(
  self,
) raise {
  let payoff = self.core.get_arguments().payoff.unwrap()
  let value = @options.BasketPayoff::evaluate_basket(payoff, self.prices)
  let results = self.core.get_results()
  results.instrument_results.set_values(value~)
  results.greeks.set_delta(Some(1.0))
}

///|
impl @options.BasketOptionEngine for BasketTestEngine with fn core(self) {
  self.core
}

///|
test "basket NPV passes a vector payoff to a reusable engine and clears expired Greeks" {
  @observe.with_saved_settings(fn() raise {
    let expiry = @time.Date::new(2026, 9, 15)
    @observe.Settings::set(evaluation_date=Some(expiry.sub_days(1)))
    let engine = {
      core: @valuation.GenericEngine::new(
        @options.BasketOptionArguments::new(),
        @instruments.MultiAssetOptionResults::new(),
      ),
      prices: @linear_algebra.QlArray::from_buffer([110.0, 100.0]),
    }
    for strike in [5.0, 8.0] {
      let option = @options.BasketOption::new(
        @options.SpreadBasketPayoff::new(
          @instruments.PlainVanillaPayoff::new(@valuation.Call, strike),
        ),
        @valuation.EuropeanExercise::new(expiry),
      )
      option.set_pricing_engine(engine)
      assert_eq(@valuation.Instrument::npv(option), 10.0 - strike)
      assert_eq(option.option.delta(), 1.0)
      @observe.Settings::set(evaluation_date=Some(expiry.add_days(1)))
      assert_eq(@valuation.Instrument::npv(option), 0.0)
      assert_eq(option.option.delta(), 0.0)
      @observe.Settings::set(evaluation_date=Some(expiry.sub_days(1)))
    }
  })
}

///|
test "basket payoff type publication casts only matching Min and Max payoffs" {
  let base_payoff : &@valuation.Payoff = @instruments.NullPayoff::new()
  let minimum : &@options.BasketPayoff = @options.MinBasketPayoff::new(
    base_payoff,
  )
  let maximum : &@options.BasketPayoff = @options.MaxBasketPayoff::new(
    base_payoff,
  )
  let average : &@options.BasketPayoff = @options.AverageBasketPayoff::new(
    base_payoff,
    @linear_algebra.QlArray::from_buffer([0.5, 0.5]),
  )
  let spread : &@options.BasketPayoff = @options.SpreadBasketPayoff::new(
    base_payoff,
  )

  assert_true(@options.as_min_basket_payoff(minimum) is Some(_))
  assert_true(@options.as_max_basket_payoff(maximum) is Some(_))
  assert_true(@options.as_min_basket_payoff(maximum) is None)
  assert_true(@options.as_max_basket_payoff(minimum) is None)
  assert_true(@options.as_min_basket_payoff(average) is None)
  assert_true(@options.as_max_basket_payoff(average) is None)
  assert_true(@options.as_min_basket_payoff(spread) is None)
  assert_true(@options.as_max_basket_payoff(spread) is None)

  assert_true(@options.as_min_basket_payoff(minimum) is Some(_))
  assert_true(@options.as_max_basket_payoff(maximum) is Some(_))
  assert_true(@options.as_min_basket_payoff(average) is None)
}

///|
test "spread basket payoff publication clears between casts" {
  let call = @instruments.PlainVanillaPayoff::new(@valuation.Call, 5.0)
  let put = @instruments.PlainVanillaPayoff::new(@valuation.Put, 15.0)
  let first = @options.SpreadBasketPayoff::new(call)
  let second = @options.SpreadBasketPayoff::new(put)
  let minimum = @options.MinBasketPayoff::new(call)
  let maximum = @options.MaxBasketPayoff::new(call)
  let average = @options.AverageBasketPayoff::equal_weighted(call, 2)
  assert_true(@options.as_spread_basket_payoff(minimum) is None)
  assert_true(@options.as_spread_basket_payoff(maximum) is None)
  let first = @options.as_spread_basket_payoff(first).unwrap()
  let second = @options.as_spread_basket_payoff(second).unwrap()
  assert_true(@options.as_spread_basket_payoff(average) is None)
  assert_eq(@valuation.Payoff::evaluate(first.payoff, 10.0), 5.0)
  assert_eq(@valuation.Payoff::evaluate(second.payoff, 20.0), 0.0)
}

///|
struct CountingBasketUnderlying {
  calls : Ref[Int32]
}

///|
impl @valuation.Payoff for CountingBasketUnderlying with fn name(_) {
  "CountingBasketUnderlying"
}

///|
impl @valuation.Payoff for CountingBasketUnderlying with fn description(_) {
  "Counts evaluations of the underlying payoff"
}

///|
impl @valuation.Payoff for CountingBasketUnderlying with fn evaluate(
  self,
  price,
) {
  self.calls.val += 1
  price
}

///|
test "basket cast preserves each erased payoff and its underlying" {
  let calls = Array::makei(4, _ => Ref(0))
  let underlyings = calls.map(calls => CountingBasketUnderlying::{ calls, })
  let payoffs : Array[&@valuation.Payoff] = [
    @options.MinBasketPayoff::new(underlyings[0]),
    @options.MaxBasketPayoff::new(underlyings[1]),
    @options.AverageBasketPayoff::equal_weighted(underlyings[2], 2),
    @options.SpreadBasketPayoff::new(underlyings[3]),
  ]
  let prices = @linear_algebra.QlArray::from_buffer([10.0, 6.0])
  let expected = [6.0, 10.0, 8.0, 4.0]
  let plain = @instruments.PlainVanillaPayoff::new(@valuation.Call, 5.0)
  for i in 0..<payoffs.length() {
    let recovered = @options.as_basket_payoff(payoffs[i]).unwrap()
    assert_eq(@options.as_min_basket_payoff(recovered) is Some(_), i == 0)
    assert_eq(@options.as_max_basket_payoff(recovered) is Some(_), i == 1)
    assert_eq(@options.as_spread_basket_payoff(recovered) is Some(_), i == 3)
    assert_eq(
      @options.BasketPayoff::evaluate_basket(recovered, prices),
      expected[i],
    )
    for j in 0..<calls.length() {
      assert_eq(calls[j].val, if j <= i { 1 } else { 0 })
    }
    assert_true(@options.as_basket_payoff(plain) is None)
  }
}
