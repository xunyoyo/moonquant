// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestondoublebarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdhestondoublebarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2016 Klaus Spanderen

///|
/// Finite-difference Heston engine for double-barrier knock-out options.
pub struct FdHestonDoubleBarrierEngine {
  priv engine : @framework.GenericModelEngine[
    @equity_models.HestonModel,
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv t_grid : Int32
  priv x_grid : Int32
  priv v_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv leverage_fct : &@equityfx.LocalVolTermStructure?
  priv mixing_factor : Double
}

///|
/// Creates a double-barrier Heston engine.
pub fn FdHestonDoubleBarrierEngine::new(
  model : @equity_models.HestonModel,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> Self raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    engine,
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
/// Calculates a double-barrier knock-out option value and its main Greeks.
pub fn FdHestonDoubleBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  @base.ql_require(
    arguments.barrier_type == Some(@instruments.KnockOut),
    "only Knock-Out double barrier options are supported",
  )
  guard arguments.payoff is Some(payoff) else {
    @base.ql_fail("no payoff given")
  }
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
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
  let barrier_lo = arguments.barrier_lo.unwrap_or(@base.null())
  let barrier_hi = arguments.barrier_hi.unwrap_or(@base.null())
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
    x_min_constraint=@math.ln(barrier_lo),
    x_max_constraint=@math.ln(barrier_hi),
  )
  let mesher = @grid.FdmMesherComposite::two(equity_mesher, variance_mesher)
  let calculator = @fdm.FdmLogInnerValue::new(payoff, mesher, 0)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "only european style option are supported",
  )
  let conditions = @fdm.FdmStepConditionComposite::new([], [])
  let rebate = arguments.rebate.unwrap_or(@base.null())
  let boundaries : @grid.FdmBoundaryConditionSet = [
    @grid.FdmDirichletBoundary::new(mesher, rebate, 0, @legacy.Lower),
    @grid.FdmDirichletBoundary::new(mesher, rebate, 0, @legacy.Upper),
  ]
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
}

///|
pub impl @options.DoubleBarrierOptionEngine for FdHestonDoubleBarrierEngine with fn core(
  self,
) {
  self.engine.engine()
}

///|
pub impl @observe.Observable for FdHestonDoubleBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonDoubleBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonDoubleBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
