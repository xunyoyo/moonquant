// Ported from QuantLib v1.44 ql/pricingengines/vanilla/binomialengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl
// Copyright (C) 2007 Affine Group Limited

///|
fn binomial_test_process() -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let today = @time.Date::new(2026, 1, 1)
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let spot = @quotes.make_quote_handle(100.0)
  let dividends : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.0, day_counter,
  )
  let risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.05, day_counter,
  )
  let volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today,
    @time.Calendar::new(),
    0.2,
    day_counter,
  )
  let dividend_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_handle.link_to(Some(dividends))
  let risk_free_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free_handle.link_to(Some(risk_free))
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  volatility_handle.link_to(Some(volatility))
  @observe.Settings::set(evaluation_date=Some(today))
  @equity.GeneralizedBlackScholesProcess::new(
    spot, dividend_handle, risk_free_handle, volatility_handle,
  )
}

///|
fn binomial_test_price(
  tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError,
  payoff : &@valuation.Payoff,
  exercise : &@valuation.Exercise,
) -> Double raise {
  let process = binomial_test_process()
  let engine = BinomialVanillaEngine::new(process, 400, tree_factory)
  let option = @instruments.OneAssetOption::new(payoff, exercise)
  @instruments.OneAssetOption::set_pricing_engine(option, engine)
  @valuation.Instrument::npv(option)
}

///|
fn crr_test_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.CoxRossRubinstein::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
fn jarrow_rudd_test_tree(
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  steps : Int32,
  strike : Double,
) -> &@methods_lattices.BinomialTree raise @base.QlError {
  let tree : &@methods_lattices.BinomialTree = @methods_lattices.JarrowRudd::new(
    process, maturity, steps, strike,
  )
  tree
}

///|
test "binomial engine prices European calls with CRR and Jarrow-Rudd trees" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    let payoff : &@valuation.Payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Call,
      100.0,
    )
    let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let crr = binomial_test_price(crr_test_tree, payoff, exercise)
    let jarrow_rudd = binomial_test_price(
      jarrow_rudd_test_tree, payoff, exercise,
    )
    @testkit.assert_golden(crr, 10.4506, atol=0.02, rtol=0.0)
    @testkit.assert_golden(jarrow_rudd, 10.4506, atol=0.02, rtol=0.0)
  })
}

///|
test "binomial engine exercises an American put before expiry" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    let expiry = today.add_days(365)
    let payoff : &@valuation.Payoff = @instruments.PlainVanillaPayoff::new(
      @valuation.Put,
      100.0,
    )
    let european : &@valuation.Exercise = @valuation.EuropeanExercise::new(
      expiry,
    )
    let american : &@valuation.Exercise = @valuation.AmericanExercise::new(
      today, expiry,
    )
    let tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError = crr_test_tree
    let european_value = binomial_test_price(tree_factory, payoff, european)
    let american_value = binomial_test_price(tree_factory, payoff, american)
    assert_true(american_value > european_value)
  })
}
