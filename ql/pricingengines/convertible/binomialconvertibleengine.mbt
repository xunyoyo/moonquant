// Ported from QuantLib v1.44 ql/pricingengines/bond/binomialconvertibleengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005, 2006 Theo Boafo
// Copyright (C) 2006, 2007 StatPro Italia srl

///|
/// Binomial Tsiveriotis-Fernandes engine for convertible bonds.
/// The C++ tree template parameter maps to a tree factory closure, following
/// the approved binomial-engine mapping in D0203.
pub struct BinomialConvertibleEngine {
  priv core : @valuation.GenericEngine[
    @bond.ConvertibleBondArguments,
    @bonds.BondResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv time_steps : Int32
  priv credit_spread : @observe.Handle[&@quotes.Quote]
  priv dividends : @instruments.DividendSchedule
  priv tree_factory : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@lattices.BinomialTree raise
}

///|
/// Creates an engine and observes both the process and credit-spread handle.
/// The tree factory runs during calculation, which propagates its errors.
pub fn BinomialConvertibleEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  time_steps : Int32,
  credit_spread : @observe.Handle[&@quotes.Quote],
  dividends~ : @instruments.DividendSchedule = [],
  tree_factory~ : (&@processes.StochasticProcess1D, Double, Int32, Double) -> &@lattices.BinomialTree raise,
) -> BinomialConvertibleEngine raise @base.QlError {
  @base.ql_require(
    time_steps > 0,
    "timeSteps must be positive, " + time_steps.to_string() + " not allowed",
  )
  let core = @valuation.GenericEngine::new(
    @bond.ConvertibleBondArguments::new(),
    @bonds.BondResults::new(),
  )
  let node = @observe.Observable::node(core)
  node.register_with(@observe.Observable::node(process))
  node.register_with(@observe.Observable::node(credit_spread))
  {
    core,
    process,
    time_steps,
    credit_spread,
    dividends: dividends.copy(),
    tree_factory,
  }
}

///|
/// Calculates the convertible value on a constant-coefficient binomial tree.
pub fn BinomialConvertibleEngine::calculate(
  self : BinomialConvertibleEngine,
) -> Unit raise {
  let arguments = self.core.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  let maturity_date = @valuation.Exercise::last_date(exercise)

  let risk_free = self.process.risk_free_rate().get()
  let dividend_yield = self.process.dividend_yield().get()
  let volatility = self.process.black_volatility().get()
  let risk_free_day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let dividend_day_counter = @curvebase.TermStructure::day_counter(
    dividend_yield,
  )
  let volatility_day_counter = @curvebase.TermStructure::day_counter(volatility)
  let volatility_calendar = @curvebase.TermStructure::calendar(volatility)
  let mut spot = @quotes.Quote::value(self.process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying")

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
      dividend_yield,
      maturity_date,
      dividend_day_counter,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ),
  )
  let reference_date = @curvebase.TermStructure::reference_date(risk_free)
  for dividend in self.dividends {
    let date = @observe.Event::date(dividend)
    if date >= reference_date {
      spot -= @core.CashFlow::amount(dividend) *
        @yield.YieldTermStructure::discount(risk_free, date)
    }
  }
  @base.ql_require(spot > 0.0, "negative value after subtracting dividends")

  let underlying = @observe.Handle::new(fn(quote : &@quotes.Quote) {
    @observe.Observable::node(quote)
  })
  underlying.link_to(Some(@quotes.SimpleQuote::new(Some(spot))))
  let flat_risk_free : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, risk_free_rate, risk_free_day_counter,
  )
  let flat_dividend_yield : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    reference_date, dividend_rate, dividend_day_counter,
  )
  let flat_volatility : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
    reference_date, volatility_calendar, sigma, volatility_day_counter,
  )
  let flat_risk_free_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  flat_risk_free_handle.link_to(Some(flat_risk_free))
  let flat_dividend_handle = @observe.Handle::new(fn(
    curve : &@yield.YieldTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  flat_dividend_handle.link_to(Some(flat_dividend_yield))
  let flat_volatility_handle = @observe.Handle::new(fn(
    curve : &@equityfx.BlackVolTermStructure,
  ) {
    @observe.Observable::node(curve)
  })
  flat_volatility_handle.link_to(Some(flat_volatility))
  let black_scholes_process = @equity.GeneralizedBlackScholesProcess::new(
    underlying, flat_dividend_handle, flat_risk_free_handle, flat_volatility_handle,
  )

  let maturity = risk_free_day_counter.year_fraction(
    arguments.settlement_date,
    maturity_date,
  )
  let strike = arguments.redemption / arguments.conversion_ratio
  let process_1d : &@processes.StochasticProcess1D = black_scholes_process
  let tree = (self.tree_factory)(process_1d, maturity, self.time_steps, strike)
  let credit_spread = @quotes.Quote::value(self.credit_spread.get())
  let lattice = TsiveriotisFernandesLattice::new(
    tree,
    risk_free_rate,
    maturity,
    self.time_steps,
    credit_spread,
    sigma,
    dividend_rate,
  )
  let convertible = DiscretizedConvertible::new(
    arguments,
    black_scholes_process,
    self.dividends,
    self.credit_spread,
    grid=@lattice.TimeGrid::new(maturity, self.time_steps),
  )
  @lattice.DiscretizedAsset::initialize(convertible, lattice, maturity)
  @lattice.Lattice::rollback(lattice, convertible, 0.0)
  let value = @lattice.DiscretizedAsset::present_value(convertible)
  let results = self.core.get_results()
  @valuation.InstrumentResults::set_values(
    @valuation.InstrumentEngineResults::instrument_results(results),
    value~,
  )
  results.settlement_value = Some(value)
  @base.ql_ensure(
    value < @base.QL_MAX_REAL,
    "floating-point overflow on tree grid",
  )
}

///|
#alias(creditSpread)
pub fn BinomialConvertibleEngine::credit_spread(
  self : BinomialConvertibleEngine,
) -> @observe.Handle[&@quotes.Quote] {
  self.credit_spread
}

///|
pub fn BinomialConvertibleEngine::dividends(
  self : BinomialConvertibleEngine,
) -> @instruments.DividendSchedule {
  self.dividends.copy()
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialConvertibleEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for BinomialConvertibleEngine with fn calculate(
  self,
) raise {
  BinomialConvertibleEngine::calculate(self)
}

///|
pub impl @observe.Observable for BinomialConvertibleEngine with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
pub impl @bond.ConvertibleBondEngine for BinomialConvertibleEngine with fn core(
  self,
) {
  self.core
}
