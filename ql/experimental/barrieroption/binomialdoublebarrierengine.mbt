// Ported from QuantLib v1.44 ql/experimental/barrieroption/binomialdoublebarrierengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
/// Double-barrier pricing engine using a binomial lattice.
pub struct BinomialDoubleBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv time_steps : Int32
  priv tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise
  priv option_factory : (
    @options.DoubleBarrierOptionArguments,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
  ) -> &@lattice.DiscretizedAsset raise
}

///|
/// Constructs an engine with configurable binomial tree and discretized option factories.
pub fn BinomialDoubleBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise,
  option_factory? : (
    @options.DoubleBarrierOptionArguments,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
  ) -> &@lattice.DiscretizedAsset raise,
) -> Self raise @base.QlError {
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, " + time_steps.to_string() + " not allowed",
  )
  let engine = @valuation.GenericEngine::new(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  let option_factory = option_factory.unwrap_or(fn(
    arguments : @options.DoubleBarrierOptionArguments,
    process : &@processes.StochasticProcess,
    grid : @lattice.TimeGrid,
  ) raise {
    DiscretizedDoubleBarrierOption::new(arguments, process, grid~)
  })
  { engine, process, time_steps, tree_factory, option_factory, }
}

///|
/// Constructs a Cox–Ross–Rubinstein engine using the standard discretized option.
pub fn BinomialDoubleBarrierEngine::crr(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
) -> Self raise @base.QlError {
  BinomialDoubleBarrierEngine::new(process, time_steps, fn(
    process,
    maturity,
    steps,
    strike,
  ) raise {
    @methods_lattices.CoxRossRubinstein::new(process, maturity, steps, strike)
  })
}

///|
/// Prices the option and calculates delta, gamma and theta from the tree.
pub fn BinomialDoubleBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("missing payoff")
  }
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  let risk_free = self.process.risk_free_rate().get()
  let dividends = self.process.dividend_yield().get()
  let volatility = self.process.black_volatility().get()
  let risk_free_day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let dividend_day_counter = @curvebase.TermStructure::day_counter(dividends)
  let volatility_day_counter = @curvebase.TermStructure::day_counter(volatility)
  let volatility_calendar = @curvebase.TermStructure::calendar(volatility)
  let spot = @quotes.Quote::value(self.process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let maturity_date = @valuation.Exercise::last_date(exercise)
  let sigma = @equityfx.BlackVolTermStructure::black_vol(
    volatility, maturity_date, spot,
  )
  let risk_free_rate = @yield.YieldTermStructure::zero_rate_date(
    risk_free,
    maturity_date,
    risk_free_day_counter,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let dividend_rate = @yield.YieldTermStructure::zero_rate_date(
    dividends,
    maturity_date,
    dividend_day_counter,
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
  ).rate()
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  let maturity = risk_free_day_counter.year_fraction(
    reference_date, maturity_date,
  )
  let flat_risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, risk_free_rate, risk_free_day_counter,
  )
  let flat_dividends : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, dividend_rate, dividend_day_counter,
  )
  let flat_volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    reference_date, volatility_calendar, sigma, volatility_day_counter,
  )
  let flat_dividend_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  flat_dividend_handle.link_to(Some(flat_dividends))
  let flat_risk_free_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  flat_risk_free_handle.link_to(Some(flat_risk_free))
  let flat_volatility_handle = @observe.Handle::new(fn(
    curve : &@equityfx.BlackVolTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  flat_volatility_handle.link_to(Some(flat_volatility))
  let flat_process = @equity.GeneralizedBlackScholesProcess::new(
    self.process.state_variable(),
    flat_dividend_handle,
    flat_risk_free_handle,
    flat_volatility_handle,
  )
  let grid = @lattice.TimeGrid::new(maturity, self.time_steps)
  let flat_process_1d : &@processes.StochasticProcess1D = flat_process
  let tree = (self.tree_factory)(
    flat_process_1d,
    maturity,
    self.time_steps,
    strike,
  )
  let lattice = @methods_lattices.BlackScholesLattice::new(
    tree,
    risk_free_rate,
    maturity,
    self.time_steps,
  )
  let original_process_1d : &@processes.StochasticProcess1D = self.process
  let process_view : &@processes.StochasticProcess = original_process_1d.stochastic_process_1d_as_process()
  let option = (self.option_factory)(arguments, process_view, grid)
  @lattice.DiscretizedAsset::initialize(option, lattice, maturity)
  let time_grid = @lattice.Lattice::time_grid(lattice)
  @base.ql_require(
    time_grid.size() > 2,
    "at least two time steps required to calculate Greeks",
  )
  @lattice.DiscretizedAsset::rollback(option, time_grid.get(2))
  let values_at_second_step = @lattice.DiscretizedAsset::values(option)
  @base.ql_ensure(
    values_at_second_step.length() == 3,
    "Expect 3 nodes in grid at second step",
  )
  let payoff_up = values_at_second_step[2]
  let payoff_mid = values_at_second_step[1]
  let payoff_down = values_at_second_step[0]
  let spot_up = @methods_lattices.TreeLattice1D::underlying(lattice, 2, 2)
  let spot_mid = @methods_lattices.TreeLattice1D::underlying(lattice, 2, 1)
  let spot_down = @methods_lattices.TreeLattice1D::underlying(lattice, 2, 0)
  let delta_up = (payoff_up - payoff_mid) / (spot_up - spot_mid)
  let delta_down = (payoff_mid - payoff_down) / (spot_mid - spot_down)
  let gamma = (delta_up - delta_down) / ((spot_up - spot_down) / 2.0)
  @lattice.DiscretizedAsset::rollback(option, time_grid.get(1))
  let values_at_first_step = @lattice.DiscretizedAsset::values(option)
  @base.ql_ensure(
    values_at_first_step.length() == 2,
    "Expect 2 nodes in grid at first step",
  )
  let delta = (values_at_first_step[1] - values_at_first_step[0]) /
    (
      @methods_lattices.TreeLattice1D::underlying(lattice, 1, 1) -
      @methods_lattices.TreeLattice1D::underlying(lattice, 1, 0)
    )
  @lattice.DiscretizedAsset::rollback(option, 0.0)
  let value = @lattice.DiscretizedAsset::present_value(option)
  let results = self.engine.get_results()
  @valuation.InstrumentResults::set_values(
    @valuation.InstrumentEngineResults::instrument_results(results),
    value~,
  )
  @valuation.Greeks::set_delta(results.greeks, Some(delta))
  @valuation.Greeks::set_gamma(results.greeks, Some(gamma))
  @valuation.Greeks::set_theta(
    results.greeks,
    Some((payoff_mid - value) / time_grid.get(2)),
  )
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialDoubleBarrierEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialDoubleBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @observe.Observable for BinomialDoubleBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @options.DoubleBarrierOptionEngine for BinomialDoubleBarrierEngine with fn core(
  self,
) {
  self.engine
}
