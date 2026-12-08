// Ported from QuantLib v1.44 ql/pricingengines/vanilla/binomialengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2007 StatPro Italia srl
// Copyright (C) 2007 Affine Group Limited

///|
/// Pricing engine for vanilla options using binomial trees.
/// T 模板参数映射为树工厂闭包，依据 D0203。
/// The C++ template parameter T maps to the tree factory closure, according
/// to D0203. Pass the corresponding tree constructor closure, for example
/// `fn(p, t, n, k) { @methods_lattices.CoxRossRubinstein::new(p, t, n, k) }`.
pub struct BinomialVanillaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv time_steps : Int32
  priv tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError
}

///|
/// Creates an engine with a tree factory and registers it with the process.
pub fn BinomialVanillaEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError,
) -> BinomialVanillaEngine raise @base.QlError {
  @base.ql_require(
    time_steps >= 2,
    "at least 2 time steps required, " + time_steps.to_string() + " provided",
  )
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, time_steps, tree_factory, }
}

///|
/// Uses constant-coefficient curves and rolls the discretized option back
/// through the binomial lattice, calculating value, delta, gamma, and theta.
pub fn BinomialVanillaEngine::calculate(
  self : BinomialVanillaEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("option arguments have no exercise")
  }
  let payoff = match arguments.payoff {
    Some(payoff) =>
      match @instruments.as_striked_type_payoff(payoff) {
        Some(payoff) if @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
          @instruments.PlainVanilla => payoff
        _ => @base.ql_fail("non-plain payoff given")
      }
    None => @base.ql_fail("option arguments have no payoff")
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
  let risk_free_rate = @curvebase.InterestRate::rate(
    @yield.YieldTermStructure::zero_rate_date(
      risk_free,
      maturity_date,
      risk_free_day_counter,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ),
  )
  let dividend_rate = @curvebase.InterestRate::rate(
    @yield.YieldTermStructure::zero_rate_date(
      dividends,
      maturity_date,
      dividend_day_counter,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ),
  )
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
  let black_scholes_process = @equity.GeneralizedBlackScholesProcess::new(
    self.process.state_variable(),
    flat_dividend_handle,
    flat_risk_free_handle,
    flat_volatility_handle,
  )
  let tree = (self.tree_factory)(
    black_scholes_process,
    maturity,
    self.time_steps,
    @instruments.StrikedTypePayoff::strike(payoff),
  )
  let lattice = @methods_lattices.BlackScholesLattice::new(
    tree,
    risk_free_rate,
    maturity,
    self.time_steps,
  )
  let process_1d : &@processes.StochasticProcess1D = self.process
  let option_process : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let option = DiscretizedVanillaOption::new(
    arguments,
    option_process,
    grid=@lattice.TimeGrid::new(maturity, self.time_steps),
  )
  @lattice.DiscretizedAsset::initialize(option, lattice, maturity)
  let grid = @lattice.Lattice::time_grid(lattice)

  @lattice.Lattice::rollback(lattice, option, grid.get(2))
  let values_at_second_step = @lattice.DiscretizedAsset::values(option)
  @base.ql_require(
    values_at_second_step.length() == 3,
    "Expect 3 nodes in grid at second step",
  )
  let payoff_up = values_at_second_step[2]
  let payoff_mid = values_at_second_step[1]
  let payoff_down = values_at_second_step[0]
  let spot_up = @methods_lattices.TreeLattice1D::underlying(lattice, 2, 2)
  let spot_mid = @methods_lattices.TreeLattice1D::underlying(lattice, 2, 1)
  let spot_down = @methods_lattices.TreeLattice1D::underlying(lattice, 2, 0)
  let gamma = if spot_up > spot_mid && spot_mid > spot_down {
    let delta_up = (payoff_up - payoff_mid) / (spot_up - spot_mid)
    let delta_down = (payoff_mid - payoff_down) / (spot_mid - spot_down)
    Some((delta_up - delta_down) / ((spot_up - spot_down) / 2.0))
  } else {
    None
  }

  @lattice.Lattice::rollback(lattice, option, grid.get(1))
  let values_at_first_step = @lattice.DiscretizedAsset::values(option)
  @base.ql_require(
    values_at_first_step.length() == 2,
    "Expect 2 nodes in grid at first step",
  )
  let payoff_up = values_at_first_step[1]
  let payoff_down = values_at_first_step[0]
  let spot_up = @methods_lattices.TreeLattice1D::underlying(lattice, 1, 1)
  let spot_down = @methods_lattices.TreeLattice1D::underlying(lattice, 1, 0)
  let delta = if spot_up > spot_down {
    Some((payoff_up - payoff_down) / (spot_up - spot_down))
  } else {
    None
  }

  @lattice.Lattice::rollback(lattice, option, 0.0)
  let value = @lattice.Lattice::present_value(lattice, option)
  let results = self.engine.get_results()
  @valuation.InstrumentResults::set_values(
    @valuation.InstrumentEngineResults::instrument_results(results),
    value~,
  )
  @valuation.Greeks::set_delta(results.greeks, delta)
  @valuation.Greeks::set_gamma(results.greeks, gamma)
  let theta = match (delta, gamma) {
    (Some(delta), Some(gamma)) =>
      Some(@framework.black_scholes_theta(self.process, value, delta, gamma))
    _ => None
  }
  @valuation.Greeks::set_theta(results.greeks, theta)
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialVanillaEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialVanillaEngine with fn calculate(
  self,
) raise {
  BinomialVanillaEngine::calculate(self)
}

///|
pub impl @observe.Observable for BinomialVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @instruments.OneAssetOptionEngine for BinomialVanillaEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
