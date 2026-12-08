// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdblackscholesrebateengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdblackscholesrebateengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
pub struct FdBlackScholesRebateEngine {
  priv engine : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv dividends : Array[&@cashflows.Dividend]
  priv t_grid : Int32
  priv x_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv local_vol : Bool
  priv illegal_local_vol_overwrite : Double
}

///|
pub fn FdBlackScholesRebateEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Self raise @base.QlError {
  FdBlackScholesRebateEngine::with_dividends(
    process,
    [],
    t_grid~,
    x_grid~,
    damping_steps~,
    scheme_desc~,
    local_vol~,
    illegal_local_vol_overwrite~,
  )
}

///|
pub fn FdBlackScholesRebateEngine::with_dividends(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : Array[&@cashflows.Dividend],
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.BarrierOptionArguments::new(),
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
    local_vol,
    illegal_local_vol_overwrite,
  }
}

///|
fn rebate_barrier_side(
  arguments : @options.BarrierOptionArguments,
) -> @legacy.Side raise @base.QlError {
  match arguments.barrier_type {
    Some(DownIn | DownOut) => @legacy.Lower
    Some(UpIn | UpOut) => @legacy.Upper
    None => @base.ql_fail("unknown type")
  }
}

///|
fn rebate_equity_mesher(
  arguments : @options.BarrierOptionArguments,
  process : @equity.GeneralizedBlackScholesProcess,
  maturity : Double,
  strike : Double,
  x_grid : Int32,
  dividends : ArrayView[&@cashflows.Dividend],
  side : @legacy.Side,
) -> @fdm.FdmBlackScholesMesher raise {
  let barrier = @math.ln(arguments.barrier.unwrap_or(@base.null()))
  let unconstrained : Double = @base.null()
  let (x_min, x_max) = match side {
    Lower => (barrier, unconstrained)
    Upper => (unconstrained, barrier)
    None => (unconstrained, unconstrained)
  }
  @fdm.FdmBlackScholesMesher::new(
    x_grid,
    process,
    maturity,
    strike,
    x_min_constraint=x_min,
    x_max_constraint=x_max,
    eps=0.0001,
    scale_factor=1.5,
    dividend_schedule=dividends,
  )
}

///|
fn rebate_solver_desc(
  mesher : &@grid.FdmMesher,
  exercise : &@valuation.Exercise,
  risk_free : &@yield.YieldTermStructure,
  dividends : ArrayView[&@cashflows.Dividend],
  rebate : Double,
  side : @legacy.Side,
  maturity : Double,
  t_grid : Int32,
  damping_steps : Int32,
) -> @fdm.FdmSolverDesc raise @base.QlError {
  let payoff = @instruments.CashOrNothingPayoff::new(
    @valuation.Call,
    0.0,
    rebate,
  )
  let calculator = @fdm.FdmLogInnerValue::new(payoff, mesher, 0)
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "only european style option are supported",
  )
  let conditions = @fdm.FdmStepConditionComposite::vanillaComposite(
    dividends,
    exercise,
    mesher,
    calculator,
    @curvebase.TermStructure::reference_date(risk_free),
    @curvebase.TermStructure::day_counter(risk_free),
  )
  let boundary = @grid.FdmDirichletBoundary::new(mesher, rebate, 0, side)
  @fdm.FdmSolverDesc::new(
    mesher,
    [boundary],
    conditions,
    calculator,
    maturity,
    t_grid,
    damping_steps,
  )
}

///|
pub fn FdBlackScholesRebateEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("missing payoff")
  }
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    exercise.last_date(),
  )
  let side = rebate_barrier_side(arguments)
  let strike = payoff.strike()
  let equity_mesher = rebate_equity_mesher(
    arguments,
    self.process,
    maturity,
    strike,
    self.x_grid,
    self.dividends[:],
    side,
  )
  let mesher = @grid.FdmMesherComposite::one(equity_mesher)
  let desc = rebate_solver_desc(
    mesher,
    exercise,
    self.process.risk_free_rate().get(),
    self.dividends[:],
    arguments.rebate.unwrap_or(@base.null()),
    side,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let process = @observe.Handle::new(value => @observe.Observable::node(value))
  process.link_to(Some(self.process))
  let solver = @solvers.FdmBlackScholesSolver::new(
    process,
    strike,
    desc,
    scheme_desc=self.scheme_desc,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
  )
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let results = self.engine.get_results()
  results.instrument_results.set_values(value=solver.valueAt(spot))
  results.greeks.set_delta(Some(solver.deltaAt(spot)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot)))
  results.greeks.set_theta(Some(solver.thetaAt(spot)))
}

///|
pub impl @observe.Observable for FdBlackScholesRebateEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesRebateEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesRebateEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.BarrierOptionEngine for FdBlackScholesRebateEngine with fn core(
  self,
) {
  self.engine
}
