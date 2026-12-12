// Scenarios 3-4: 1000-step CRR binomial American put and 100k-path Monte Carlo
// European call.  Market: eval date 2026-01-15, r = 5%, q = 2%, vol = 25%,
// Actual365Fixed, flat curves, strike 100, one year to expiry.

///|
fn[T] link_handle(
  node_of : (T) -> @observe.Node,
  target : T,
) -> @observe.Handle[T] raise {
  let handle : @observe.Handle[T] = @observe.Handle::new(node_of)
  handle.link_to(Some(target))
  handle
}

///|
fn equity_process(
  spot : @quotes.SimpleQuote,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let today = @time.Date::new(2026, 1, 15)
  @observe.Settings::set(evaluation_date=Some(today))
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@calendars.TARGET::new()),
  )
  let rf : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.05, dc,
  )
  let div : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.02, dc,
  )
  let vol : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    today, calendar, 0.25, dc,
  )
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    link_handle(c => @observe.Observable::node(c), div),
    link_handle(c => @observe.Observable::node(c), rf),
    link_handle(c => @observe.Observable::node(c), vol),
  )
}

///|
fn scenario_tree_american() -> Scenario raise {
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let process = equity_process(spot)
  let today = @time.Date::new(2026, 1, 15)
  let expiry = @time.Date::new(2027, 1, 15)
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 100.0)
  let exercise : &@valuation.Exercise = @valuation.AmericanExercise::new(
    today, expiry,
  )
  let option = @options.VanillaOption::new(payoff, exercise)
  let engine = @vanilla_pde_lattice.BinomialVanillaEngine::new(process, 1000, (
    p,
    t,
    n,
    k,
  ) => {
    let tree : &@methods_lattices.BinomialTree = @methods_lattices.CoxRossRubinstein::new(
      p, t, n, k,
    )
    tree
  })
  option.set_pricing_engine(engine)
  let units = 20
  {
    name: "tree_american",
    units,
    reps: 5,
    run: () => {
      let mut s = 0.0
      for j in 0..<units {
        spot.set_value(90.0 + j.to_double())
        s = s + @valuation.Instrument::npv(option)
      }
      s
    },
  }
}

///|
fn scenario_mc_european() -> Scenario raise {
  let spot = @quotes.SimpleQuote::new(Some(100.0))
  let process = equity_process(spot)
  let expiry = @time.Date::new(2027, 1, 15)
  let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
  let exercise : &@valuation.Exercise = @valuation.EuropeanExercise::new(expiry)
  let option = @options.VanillaOption::new(payoff, exercise)
  let engine = @vanilla_mc.MakeMCEuropeanEngine::new(process)
    .with_steps(1)
    .with_samples(100000)
    .with_seed(42)
    .operator()
  option.set_pricing_engine(engine)
  let units = 10
  {
    name: "mc_european",
    units,
    reps: 5,
    run: () => {
      let mut s = 0.0
      for j in 0..<units {
        spot.set_value(95.0 + j.to_double())
        s = s + @valuation.Instrument::npv(option)
      }
      s
    },
  }
}
