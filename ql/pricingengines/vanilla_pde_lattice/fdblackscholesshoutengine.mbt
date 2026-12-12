// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdblackscholesshoutengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdblackscholesshoutengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2021 Klaus Spanderen

///|
/// Finite-difference engine for vanilla shout options.
pub struct FdBlackScholesShoutEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv dividends : @instruments.DividendSchedule
  priv t_grid : Int32
  priv x_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
/// Creates a shout engine with no discrete dividends and registers it with
/// the process.
pub fn FdBlackScholesShoutEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdBlackScholesShoutEngine raise @base.QlError {
  FdBlackScholesShoutEngine::with_dividends(
    process,
    [],
    t_grid~,
    x_grid~,
    damping_steps~,
    scheme_desc~,
  )
}

///|
/// Creates a shout engine with a discrete dividend schedule and registers it
/// with the process.
pub fn FdBlackScholesShoutEngine::with_dividends(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
) -> FdBlackScholesShoutEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  {
    engine,
    process,
    dividends: dividends.copy(),
    t_grid,
    x_grid,
    damping_steps,
    scheme_desc,
  }
}

///|
/// Prices the option and publishes value and Black-Scholes Greeks.
pub fn FdBlackScholesShoutEngine::calculate(
  self : FdBlackScholesShoutEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("option arguments have no exercise")
  }
  let exercise_date = @valuation.Exercise::last_date(exercise)
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    exercise_date,
  )
  let risk_free_handle = self.process.risk_free_rate()
  let risk_free = risk_free_handle.get()
  let settlement_date = @curvebase.TermStructure::reference_date(risk_free)
  let adjustment = @models.EscrowedDividendAdjustment::new(
    self.dividends[:],
    risk_free_handle,
    self.process.dividend_yield(),
    fn(date) raise { @processes.StochasticProcess1D::time(self.process, date) },
    maturity,
  )
  let dividend_adjustment = adjustment.dividend_adjustment(
    @processes.StochasticProcess1D::time(self.process, settlement_date),
  )
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(
    spot + dividend_adjustment > 0.0,
    "spot minus dividends becomes negative",
  )
  guard arguments.payoff is Some(raw_payoff) &&
    @instruments.as_plain_vanilla_payoff(raw_payoff) is Some(payoff) else {
    @base.ql_fail("non plain vanilla payoff given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(
    @models.FdmBlackScholesMesher::new(
      self.x_grid,
      self.process,
      maturity,
      strike,
      eps=0.0001,
      scale_factor=1.5,
      c_point=(strike, 0.1),
      dividend_schedule=[],
      spot_adjustment=dividend_adjustment,
    ),
  )
  let calculator = @models.FdmShoutLogInnerValueCalculator::new(
    self.process.black_volatility(),
    adjustment,
    maturity,
    payoff,
    mesher,
    0,
  )
  let zero_dividends : Array[&@core.Dividend] = []
  for dividend in self.dividends {
    zero_dividends.push(
      @core.FixedDividend::new(0.0, @core.Dividend::date(dividend)),
    )
  }
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    zero_dividends[:],
    exercise,
    mesher,
    calculator,
    settlement_date,
    @curvebase.TermStructure::day_counter(risk_free),
  )
  let solver_desc = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let process_handle = @observe.Handle::new(fn(
    process : @equity.GeneralizedBlackScholesProcess,
  ) {
    @observe.Observable::node(process)
  })
  process_handle.link_to(Some(self.process))
  let solver = @solvers.FdmBlackScholesSolver::new(
    process_handle,
    strike,
    solver_desc,
    scheme_desc=self.scheme_desc,
  )
  let adjusted_spot = @processes.StochasticProcess1D::x0(self.process) +
    dividend_adjustment
  results.instrument_results.set_values(value=solver.valueAt(adjusted_spot))
  results.greeks.set_delta(Some(solver.deltaAt(adjusted_spot)))
  results.greeks.set_gamma(Some(solver.gammaAt(adjusted_spot)))
  let theta = solver.thetaAt(adjusted_spot)
  results.greeks.set_theta(
    if @base.is_null(theta) {
      None
    } else {
      Some(theta)
    },
  )
}

///|
pub impl @observe.Observable for FdBlackScholesShoutEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesShoutEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesShoutEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for FdBlackScholesShoutEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesShoutEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
