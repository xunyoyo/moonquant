// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestonbarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestonbarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
/// Finite-difference Heston engine for single-barrier options.
pub struct FdHestonBarrierEngine {
  priv engine : @framework.GenericModelEngine[
    @equity_models.HestonModel,
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv dividends : Array[&@cashflows.Dividend]
  priv t_grid : Int32
  priv x_grid : Int32
  priv v_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv leverage_fct : &@equityfx.LocalVolTermStructure?
  priv mixing_factor : Double
}

///|
/// Creates an engine without discrete dividends.
pub fn FdHestonBarrierEngine::new(
  model : @equity_models.HestonModel,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> Self raise @base.QlError {
  FdHestonBarrierEngine::with_dividends(
    model,
    [],
    t_grid~,
    x_grid~,
    v_grid~,
    damping_steps~,
    scheme_desc~,
    leverage_fct~,
    mixing_factor~,
  )
}

///|
/// Creates an engine with a discrete dividend schedule.
pub fn FdHestonBarrierEngine::with_dividends(
  model : @equity_models.HestonModel,
  dividends : Array[&@cashflows.Dividend],
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> Self raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @options.BarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    engine,
    dividends: dividends.copy(),
    t_grid,
    x_grid,
    v_grid,
    damping_steps,
    scheme_desc,
    leverage_fct,
    mixing_factor,
  }
}

///|
/// Calculates a single-barrier option value and its main Greeks.
pub fn FdHestonBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("missing payoff")
  }
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("null exercise given")
  }
  guard arguments.barrier_type is Some(barrier_type) else {
    @base.ql_fail("unknown type")
  }
  let barrier = arguments.barrier.unwrap_or(@base.null())
  let rebate = arguments.rebate.unwrap_or(@base.null())
  let process = self.engine.model().get().process()
  let maturity = @processes.StochasticProcess::time(
    process,
    exercise.last_date(),
  )
  let variance_mesher = @fdm.FdmHestonLocalVolatilityVarianceMesher::new(
    self.v_grid,
    process,
    self.leverage_fct,
    maturity,
    t_avg_steps=(self.t_grid / 50).max(5),
    epsilon=0.0001,
    mixing_factor=self.mixing_factor,
  )
  let unconstrained : Double = @base.null()
  let (x_min, x_max) = match barrier_type {
    DownIn | DownOut => (@math.ln(barrier), unconstrained)
    UpIn | UpOut => (unconstrained, @math.ln(barrier))
  }
  let equity_process = @fdm.FdmBlackScholesMesher::processHelper(
    process.s0(),
    process.dividend_yield(),
    process.risk_free_rate(),
    variance_mesher.vola_estimate(),
  )
  let equity_mesher = @fdm.FdmBlackScholesMesher::new(
    self.x_grid,
    equity_process,
    maturity,
    payoff.strike(),
    x_min_constraint=x_min,
    x_max_constraint=x_max,
    eps=0.0001,
    scale_factor=1.5,
    c_point=(unconstrained, unconstrained),
    dividend_schedule=self.dividends[:],
  )
  let mesher = @grid.FdmMesherComposite::two(equity_mesher, variance_mesher)
  let calculator = @fdm.FdmLogInnerValue::new(payoff, mesher, 0)
  let dividend_handler = @fdm.FdmDividendHandler::new(
    self.dividends[:],
    mesher,
    @curvebase.TermStructure::reference_date(process.risk_free_rate().get()),
    @curvebase.TermStructure::day_counter(process.risk_free_rate().get()),
    0,
  )
  let stopping_time_sets : Array[Array[Double]] = if self.dividends.is_empty() {
    []
  } else {
    let times = dividend_handler.dividend_times()
    [times.map(time => time.min(maturity))]
  }
  let conditions = @fdm.FdmStepConditionComposite::new(
    stopping_time_sets,
    if self.dividends.is_empty() {
      []
    } else {
      [dividend_handler.as_step_condition()]
    },
  )
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "only european style option are supported",
  )
  let boundaries : @grid.FdmBoundaryConditionSet = match barrier_type {
    DownIn | DownOut =>
      [@grid.FdmDirichletBoundary::new(mesher, rebate, 0, @legacy.Lower)]
    UpIn | UpOut =>
      [@grid.FdmDirichletBoundary::new(mesher, rebate, 0, @legacy.Upper)]
  }
  let desc = @fdm.FdmSolverDesc::new(
    mesher,
    boundaries,
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let process_handle : @observe.Handle[@heston_hybrid.HestonProcess] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  process_handle.link_to(Some(process))
  let solver = @solvers.FdmHestonSolver::new(
    process_handle,
    desc,
    scheme_desc=self.scheme_desc,
    leverage_fct=self.leverage_fct,
    mixing_factor=self.mixing_factor,
  )
  let spot = @quotes.Quote::value(process.s0().get())
  let variance = process.v0()
  let results = self.engine.get_results()
  results.instrument_results.set_values(value=solver.valueAt(spot, variance))
  results.greeks.set_delta(Some(solver.deltaAt(spot, variance)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot, variance)))
  results.greeks.set_theta(Some(solver.thetaAt(spot, variance)))
  if barrier_type is DownIn || barrier_type is UpIn {
    let vanilla = @options.VanillaOption::new(payoff, exercise)
    let vanilla_engine = @vanilla_heston.FdHestonVanillaEngine::with_dividends(
      self.engine.model().get(),
      self.dividends,
      t_grid=self.t_grid,
      x_grid=self.x_grid,
      v_grid=self.v_grid,
      damping_steps=self.damping_steps,
      scheme_desc=self.scheme_desc,
    )
    vanilla.set_pricing_engine(vanilla_engine)
    let rebate_option = @options.BarrierOption::new(
      barrier_type, barrier, rebate, payoff, exercise,
    )
    let rebate_damping_steps = if self.damping_steps > 0 {
      (self.damping_steps / 2).min(1)
    } else {
      0
    }
    let rebate_engine = FdHestonRebateEngine::with_dividends(
      self.engine.model().get(),
      self.dividends,
      t_grid=self.t_grid,
      x_grid=(self.x_grid / 4).max(20),
      v_grid=(self.v_grid / 4).max(10),
      damping_steps=rebate_damping_steps,
      scheme_desc=self.scheme_desc,
    )
    rebate_option.set_pricing_engine(rebate_engine)
    let value = @valuation.Instrument::npv(vanilla) +
      @valuation.Instrument::npv(rebate_option) -
      solver.valueAt(spot, variance)
    results.instrument_results.set_values(value~)
    results.greeks.set_delta(
      Some(
        vanilla.option.delta() +
        rebate_option.option.delta() -
        solver.deltaAt(spot, variance),
      ),
    )
    results.greeks.set_gamma(
      Some(
        vanilla.option.gamma() +
        rebate_option.option.gamma() -
        solver.gammaAt(spot, variance),
      ),
    )
    results.greeks.set_theta(
      Some(
        vanilla.option.theta() +
        rebate_option.option.theta() -
        solver.thetaAt(spot, variance),
      ),
    )
  }
}

///|
pub impl @options.BarrierOptionEngine for FdHestonBarrierEngine with fn core(
  self,
) {
  self.engine.engine()
}

///|
pub impl @observe.Observable for FdHestonBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
