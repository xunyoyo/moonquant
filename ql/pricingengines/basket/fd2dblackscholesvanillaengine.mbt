// Ported from QuantLib v1.44 ql/pricingengines/basket/fd2dblackscholesvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/basket/fd2dblackscholesvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Klaus Spanderen

///|
/// Finite-difference engine for a two-asset Black-Scholes basket option.
pub struct Fd2dBlackScholesVanillaEngine {
  core : @valuation.GenericEngine[
    @options.BasketOptionArguments,
    @instruments.MultiAssetOptionResults,
  ]
  p1 : @equity.GeneralizedBlackScholesProcess
  p2 : @equity.GeneralizedBlackScholesProcess
  correlation : Double
  x_grid : Int32
  y_grid : Int32
  t_grid : Int32
  damping_steps : Int32
  scheme_desc : @solvers.FdmSchemeDesc
  local_vol : Bool
  illegal_local_vol_overwrite : Double
}

///|
pub fn Fd2dBlackScholesVanillaEngine::new(
  p1 : @equity.GeneralizedBlackScholesProcess,
  p2 : @equity.GeneralizedBlackScholesProcess,
  correlation : Double,
  x_grid~ : Int32 = 100,
  y_grid~ : Int32 = 100,
  t_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::hundsdorfer(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Fd2dBlackScholesVanillaEngine raise @base.QlError {
  let core = @valuation.GenericEngine::new(
    @options.BasketOptionArguments::new(),
    @instruments.MultiAssetOptionResults::new(),
  )
  @observe.Observable::node(core).register_with(@observe.Observable::node(p1))
  @observe.Observable::node(core).register_with(@observe.Observable::node(p2))
  {
    core,
    p1,
    p2,
    correlation,
    x_grid,
    y_grid,
    t_grid,
    damping_steps,
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
  }
}

///|
pub impl @observe.Observable for Fd2dBlackScholesVanillaEngine with fn node(
  self,
) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for Fd2dBlackScholesVanillaEngine with fn reset(
  self,
) {
  @valuation.PricingEngineResults::reset(
    @valuation.GenericEngine::get_results(self.core),
  )
}

///|
pub impl @valuation.AbstractPricingEngine for Fd2dBlackScholesVanillaEngine with fn calculate(
  self,
) raise {
  let args = self.core.get_arguments()
  let exercise = basket_exercise(args)
  let payoff = match args.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("no payoff given")
  }
  let maturity = @processes.StochasticProcess1D::time(
    self.p1,
    @valuation.Exercise::last_date(exercise),
  )
  let x0 = @processes.StochasticProcess1D::x0(self.p1)
  let y0 = @processes.StochasticProcess1D::x0(self.p2)
  let em1 = @models.FdmBlackScholesMesher::new(
    self.x_grid,
    self.p1,
    maturity,
    x0,
    c_point=(x0, 0.1),
  )
  let em2 = @models.FdmBlackScholesMesher::new(
    self.y_grid,
    self.p2,
    maturity,
    y0,
    c_point=(y0, 0.1),
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(em1, em2)
  let calculator = @models.FdmLogBasketInnerValue::new(payoff, mesher)
  let rate = self.p1.risk_free_rate().get()
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    [],
    exercise,
    mesher,
    calculator,
    @curvebase.TermStructure::reference_date(rate),
    @curvebase.TermStructure::day_counter(rate),
  )
  let descriptor = @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let p1 : @observe.Handle[@equity.GeneralizedBlackScholesProcess] = @observe.Handle::new(process => {
      @observe.Observable::node(process)
    },
  )
  p1.link_to(Some(self.p1))
  let p2 : @observe.Handle[@equity.GeneralizedBlackScholesProcess] = @observe.Handle::new(process => {
      @observe.Observable::node(process)
    },
  )
  p2.link_to(Some(self.p2))
  let solver = @solvers.Fdm2dBlackScholesSolver::new(
    p1,
    p2,
    self.correlation,
    descriptor,
    scheme_desc=self.scheme_desc,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
  )
  let value = solver.valueAt(x0, y0)
  let results = @valuation.GenericEngine::get_results(self.core)
  @valuation.InstrumentEngineResults::instrument_results(results).set_values(
    value~,
  )
  results.greeks.set_delta(
    Some(solver.deltaXat(x0, y0) + solver.deltaYat(x0, y0)),
  )
  results.greeks.set_gamma(
    Some(
      solver.gammaXat(x0, y0) +
      solver.gammaYat(x0, y0) +
      2.0 * solver.gammaXYat(x0, y0),
    ),
  )
  results.greeks.set_theta(Some(solver.thetaAt(x0, y0)))
}

///|
pub impl @options.BasketOptionEngine for Fd2dBlackScholesVanillaEngine with fn core(
  self,
) {
  self.core
}
