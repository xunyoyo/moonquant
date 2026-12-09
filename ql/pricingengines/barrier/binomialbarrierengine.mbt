// Ported from QuantLib v1.44 ql/pricingengines/barrier/binomialbarrierengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Thema Consulting SA

///|

///|
/// Pricing engine for barrier options using a binomial tree.
/// The C++ tree and discretized-option template parameters are represented by
/// constructor callbacks. Set `crr_family` to true only for
/// Cox-Ross-Rubinstein trees. QuantLib v1.44 has no derived CRR tree types.
pub struct BinomialBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv time_steps : Int32
  priv max_time_steps : Int32
  priv tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError
  priv crr_family : Bool
  priv option_factory : (
    @options.BarrierOptionArguments,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
  ) -> &@lattice.DiscretizedAsset raise @base.QlError
}

///|
/// Creates an engine and registers it with the underlying process.
pub fn BinomialBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@methods_lattices.BinomialTree raise @base.QlError,
  crr_family : Bool,
  max_time_steps? : Int32,
  option_factory? : (
    @options.BarrierOptionArguments,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
  ) -> &@lattice.DiscretizedAsset raise @base.QlError,
) -> Self raise @base.QlError {
  let max_time_steps = max_time_steps.unwrap_or(0)
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, " + time_steps.to_string() + " not allowed",
  )
  @base.ql_require(
    max_time_steps == 0 || max_time_steps >= time_steps,
    "maxTimeSteps must be zero or greater than or equal to timeSteps, " +
    max_time_steps.to_string() +
    " not allowed",
  )
  let engine = @valuation.GenericEngine::new(
    @options.BarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  let option_factory = option_factory.unwrap_or(fn(
    arguments : @options.BarrierOptionArguments,
    process : &@processes.StochasticProcess,
    grid : @lattice.TimeGrid,
  ) {
    DiscretizedBarrierOption::new(arguments, process, grid~)
  })
  {
    engine,
    process,
    time_steps,
    crr_family,
    max_time_steps: if max_time_steps == 0 {
      if time_steps * 5 > 1000 {
        time_steps * 5
      } else {
        1000
      }
    } else {
      max_time_steps
    },
    tree_factory,
    option_factory,
  }
}

///|
/// Creates a CRR barrier engine. In QuantLib v1.44, CRR has no derived tree
/// types, so the Boyle-Lau adjustment applies only to this tree family.
pub fn BinomialBarrierEngine::crr(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  max_time_steps? : Int32,
  option_factory? : (
    @options.BarrierOptionArguments,
    &@processes.StochasticProcess,
    @lattice.TimeGrid,
  ) -> &@lattice.DiscretizedAsset raise @base.QlError,
) -> Self raise @base.QlError {
  BinomialBarrierEngine::new(
    process,
    time_steps,
    fn(process, maturity, steps, strike) {
      @methods_lattices.CoxRossRubinstein::new(process, maturity, steps, strike)
    },
    true,
    max_time_steps=max_time_steps.unwrap_or(0),
    option_factory=option_factory.unwrap_or(fn(
      arguments : @options.BarrierOptionArguments,
      process : &@processes.StochasticProcess,
      grid : @lattice.TimeGrid,
    ) {
      DiscretizedBarrierOption::new(arguments, process, grid~)
    }),
  )
}

///|
/// Prices the barrier option on a constant-coefficient binomial lattice and
/// calculates value, delta, gamma, and theta.
pub fn BinomialBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let payoff = match arguments.payoff {
    Some(payoff) =>
      match @instruments.as_striked_type_payoff(payoff) {
        Some(payoff) => payoff
        None => @base.ql_fail("non-striked payoff given")
      }
    None => @base.ql_fail("missing payoff")
  }
  @base.ql_require(payoff.strike() > 0.0, "strike must be positive")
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
  let barrier = arguments.barrier.unwrap_or(@base.null())
  let barrier_type = match arguments.barrier_type {
    Some(value) => value
    None => @base.ql_fail("unknown barrier type")
  }
  let touched = match barrier_type {
    @instruments.DownIn | @instruments.DownOut => spot < barrier
    @instruments.UpIn | @instruments.UpOut => spot > barrier
  }
  @base.ql_require(!touched, "barrier touched")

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

  let mut optimum_steps = self.time_steps
  if self.crr_family &&
    self.max_time_steps > self.time_steps &&
    spot > 0.0 &&
    barrier > 0.0 {
    let log_distance = if spot > barrier {
      @math.ln(spot / barrier)
    } else {
      @math.ln(barrier / spot)
    }
    let divisor = log_distance * log_distance
    if !@ql_math.close(divisor, 0.0) {
      for i in 1..<self.time_steps {
        let i_double = i.to_double()
        let optimum = (i_double * i_double * sigma * sigma * maturity / divisor).to_int()
        if self.time_steps < optimum {
          optimum_steps = optimum
          break
        }
      }
    }
    if optimum_steps > self.max_time_steps {
      optimum_steps = self.max_time_steps
    }
  }

  let grid = @lattice.TimeGrid::new(maturity, optimum_steps)
  let process_1d : &@processes.StochasticProcess1D = self.process
  let flat_process_1d : &@processes.StochasticProcess1D = black_scholes_process
  let tree = (self.tree_factory)(
    flat_process_1d,
    maturity,
    optimum_steps,
    payoff.strike(),
  )
  let lattice = @methods_lattices.BlackScholesLattice::new(
    tree, risk_free_rate, maturity, optimum_steps,
  )
  let process_view : &@processes.StochasticProcess = process_1d.stochastic_process_1d_as_process()
  let option = (self.option_factory)(arguments, process_view, grid)
  @lattice.DiscretizedAsset::initialize(option, lattice, maturity)
  let time_grid = @lattice.Lattice::time_grid(lattice)

  @base.ql_require(
    @lattice.TimeGrid::size(time_grid) > 2,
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
  let payoff_up = values_at_first_step[1]
  let payoff_down = values_at_first_step[0]
  let spot_up = @methods_lattices.TreeLattice1D::underlying(lattice, 1, 1)
  let spot_down = @methods_lattices.TreeLattice1D::underlying(lattice, 1, 0)
  let delta = (payoff_up - payoff_down) / (spot_up - spot_down)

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
pub impl @valuation.AbstractPricingEngine for BinomialBarrierEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialBarrierEngine with fn calculate(
  self,
) raise {
  BinomialBarrierEngine::calculate(self)
}

///|
pub impl @observe.Observable for BinomialBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @options.BarrierOptionEngine for BinomialBarrierEngine with fn core(
  self,
) {
  self.engine
}
