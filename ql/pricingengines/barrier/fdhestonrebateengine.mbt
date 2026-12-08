// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestonrebateengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestonrebateengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
pub struct FdHestonRebateEngine {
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
pub fn FdHestonRebateEngine::new(
  model : @equity_models.HestonModel,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> Self raise @base.QlError {
  FdHestonRebateEngine::with_dividends(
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
pub fn FdHestonRebateEngine::with_dividends(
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
pub fn FdHestonRebateEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let process = self.engine.model().get().process()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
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
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("missing payoff")
  }
  let side = rebate_barrier_side(arguments)
  let equity_process = @fdm.FdmBlackScholesMesher::processHelper(
    process.s0(),
    process.dividend_yield(),
    process.risk_free_rate(),
    variance_mesher.vola_estimate(),
  )
  let equity_mesher = rebate_equity_mesher(
    arguments,
    equity_process,
    maturity,
    payoff.strike(),
    self.x_grid,
    self.dividends[:],
    side,
  )
  let mesher = @grid.FdmMesherComposite::two(equity_mesher, variance_mesher)
  let desc = rebate_solver_desc(
    mesher,
    exercise,
    process.risk_free_rate().get(),
    self.dividends[:],
    arguments.rebate.unwrap_or(@base.null()),
    side,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let handle : @observe.Handle[@heston_hybrid.HestonProcess] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  handle.link_to(Some(process))
  let solver = @solvers.FdmHestonSolver::new(
    handle,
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
}

///|
pub impl @observe.Observable for FdHestonRebateEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonRebateEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonRebateEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.BarrierOptionEngine for FdHestonRebateEngine with fn core(
  self,
) {
  self.engine.engine()
}
