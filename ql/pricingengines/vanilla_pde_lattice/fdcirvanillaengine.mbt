// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdcirvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdcirvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2020 Lew Wei Hao

///|
/// Finite-difference engine for vanilla options with CIR short rates.
pub struct FdCIRVanillaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv cir_process : @process_core.CoxIngersollRossProcess
  priv bs_process : @equity.GeneralizedBlackScholesProcess
  priv quanto_helper : @models.FdmQuantoHelper?
  priv dividends : @instruments.DividendSchedule
  priv t_grid : Int32
  priv x_grid : Int32
  priv r_grid : Int32
  priv damping_steps : Int32
  priv rho : Double
  priv scheme_desc : @solvers.FdmSchemeDesc
}

///|
fn FdCIRVanillaEngine::create(
  cir_process : @process_core.CoxIngersollRossProcess,
  bs_process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  t_grid : Int32,
  x_grid : Int32,
  r_grid : Int32,
  damping_steps : Int32,
  rho : Double,
  scheme_desc : @solvers.FdmSchemeDesc,
  quanto_helper : @models.FdmQuantoHelper?,
) -> FdCIRVanillaEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  {
    engine,
    cir_process,
    bs_process,
    quanto_helper,
    dividends: dividends.copy(),
    t_grid,
    x_grid,
    r_grid,
    damping_steps,
    rho,
    scheme_desc,
  }
}

///|
/// Creates an engine without discrete dividends.
pub fn FdCIRVanillaEngine::new(
  cir_process : @process_core.CoxIngersollRossProcess,
  bs_process : @equity.GeneralizedBlackScholesProcess,
  t_grid : Int32,
  x_grid : Int32,
  r_grid : Int32,
  damping_steps : Int32,
  rho : Double,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::modified_hundsdorfer(),
  quanto_helper~ : @models.FdmQuantoHelper? = None,
) -> FdCIRVanillaEngine raise @base.QlError {
  FdCIRVanillaEngine::create(
    cir_process,
    bs_process,
    [],
    t_grid,
    x_grid,
    r_grid,
    damping_steps,
    rho,
    scheme_desc,
    quanto_helper,
  )
}

///|
/// Creates an engine with scheduled cash dividends.
pub fn FdCIRVanillaEngine::with_dividends(
  cir_process : @process_core.CoxIngersollRossProcess,
  bs_process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  t_grid : Int32,
  x_grid : Int32,
  r_grid : Int32,
  damping_steps : Int32,
  rho : Double,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::modified_hundsdorfer(),
  quanto_helper~ : @models.FdmQuantoHelper? = None,
) -> FdCIRVanillaEngine raise @base.QlError {
  FdCIRVanillaEngine::create(
    cir_process, bs_process, dividends, t_grid, x_grid, r_grid, damping_steps, rho,
    scheme_desc, quanto_helper,
  )
}

///|
/// Builds the mesher, terminal values and exercise conditions for the solver.
pub fn FdCIRVanillaEngine::getSolverDesc(
  self : FdCIRVanillaEngine,
  _equity_scale_factor : Double,
) -> @models.FdmSolverDesc raise {
  let arguments = self.engine.get_arguments()
  guard arguments.payoff is Some(payoff) &&
    @instruments.as_striked_type_payoff(payoff) is Some(striked_payoff) else {
    @base.ql_fail("non-striked payoff given")
  }
  guard arguments.exercise is Some(exercise) else {
    @base.ql_fail("no exercise given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(striked_payoff)
  let maturity = @processes.StochasticProcess1D::time(
    self.bs_process,
    @valuation.Exercise::last_date(exercise),
  )
  let rate_mesher : &@grid.Fdm1dMesher = @grid.FdmSimpleProcess1dMesher::new(
    self.r_grid,
    self.cir_process,
    maturity,
    t_avg_steps=self.t_grid,
  )
  let equity_mesher : &@grid.Fdm1dMesher = @models.FdmBlackScholesMesher::new(
    self.x_grid,
    self.bs_process,
    maturity,
    strike,
    eps=0.0001,
    scale_factor=1.5,
    c_point=(strike, 0.1),
    dividend_schedule=self.dividends[:],
    fdm_quanto_helper=self.quanto_helper,
    spot_adjustment=0.0,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    equity_mesher, rate_mesher,
  )
  let calculator = @models.FdmLogInnerValue::new(payoff, mesher, 0)
  let risk_free = self.bs_process.risk_free_rate().get()
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    self.dividends[:],
    exercise,
    mesher,
    calculator,
    @curvebase.TermStructure::reference_date(risk_free),
    @curvebase.TermStructure::day_counter(risk_free),
  )
  @models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
}

///|
/// Calculates the option value and Greeks with the two-factor CIR solver.
pub fn FdCIRVanillaEngine::calculate(self : FdCIRVanillaEngine) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.payoff is Some(payoff) &&
    @instruments.as_striked_type_payoff(payoff) is Some(striked_payoff) else {
    @base.ql_fail("non-striked payoff given")
  }
  let cir_handle = @observe.Handle::new(process => {
    @observe.Observable::node(process)
  })
  cir_handle.link_to(Some(self.cir_process))
  let bs_handle = @observe.Handle::new(process => {
    @observe.Observable::node(process)
  })
  bs_handle.link_to(Some(self.bs_process))
  let solver = @solvers.FdmCIRSolver::new(
    cir_handle,
    bs_handle,
    self.getSolverDesc(1.5),
    scheme_desc=self.scheme_desc,
    rho=self.rho,
    strike=@instruments.StrikedTypePayoff::strike(striked_payoff),
  )
  let spot = @processes.StochasticProcess1D::x0(self.bs_process)
  let short_rate = @process_core.CoxIngersollRossProcess::x0(self.cir_process)
  let results = self.engine.get_results()
  results.instrument_results.set_values(value=solver.valueAt(spot, short_rate))
  results.greeks.set_delta(Some(solver.deltaAt(spot, short_rate)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot, short_rate)))
  results.greeks.set_theta(Some(solver.thetaAt(spot, short_rate)))
}

///|
pub impl @instruments.OneAssetOptionEngine for FdCIRVanillaEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for FdCIRVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdCIRVanillaEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdCIRVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @observe.Observable for FdCIRVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
/// Fluent builder for a finite-difference CIR vanilla engine.
pub struct MakeFdCIRVanillaEngine {
  priv cir_process : @process_core.CoxIngersollRossProcess
  priv bs_process : @equity.GeneralizedBlackScholesProcess
  priv rho : Double
  priv mut dividends : @instruments.DividendSchedule
  priv mut t_grid : Int32
  priv mut x_grid : Int32
  priv mut r_grid : Int32
  priv mut damping_steps : Int32
  priv mut scheme_desc : @solvers.FdmSchemeDesc
  priv mut quanto_helper : @models.FdmQuantoHelper?
}

///|
pub fn MakeFdCIRVanillaEngine::new(
  cir_process : @process_core.CoxIngersollRossProcess,
  bs_process : @equity.GeneralizedBlackScholesProcess,
  rho : Double,
) -> MakeFdCIRVanillaEngine {
  {
    cir_process,
    bs_process,
    rho,
    dividends: [],
    t_grid: 10,
    x_grid: 100,
    r_grid: 100,
    damping_steps: 0,
    scheme_desc: @solvers.FdmSchemeDesc::modified_hundsdorfer(),
    quanto_helper: None,
  }
}

///|
pub fn MakeFdCIRVanillaEngine::withQuantoHelper(
  self : MakeFdCIRVanillaEngine,
  quanto_helper : @models.FdmQuantoHelper?,
) -> MakeFdCIRVanillaEngine {
  self.quanto_helper = quanto_helper
  self
}

///|
pub fn MakeFdCIRVanillaEngine::withTGrid(
  self : MakeFdCIRVanillaEngine,
  t_grid : Int32,
) -> MakeFdCIRVanillaEngine {
  self.t_grid = t_grid
  self
}

///|
pub fn MakeFdCIRVanillaEngine::withXGrid(
  self : MakeFdCIRVanillaEngine,
  x_grid : Int32,
) -> MakeFdCIRVanillaEngine {
  self.x_grid = x_grid
  self
}

///|
pub fn MakeFdCIRVanillaEngine::withRGrid(
  self : MakeFdCIRVanillaEngine,
  r_grid : Int32,
) -> MakeFdCIRVanillaEngine {
  self.r_grid = r_grid
  self
}

///|
pub fn MakeFdCIRVanillaEngine::withDampingSteps(
  self : MakeFdCIRVanillaEngine,
  damping_steps : Int32,
) -> MakeFdCIRVanillaEngine {
  self.damping_steps = damping_steps
  self
}

///|
pub fn MakeFdCIRVanillaEngine::withFdmSchemeDesc(
  self : MakeFdCIRVanillaEngine,
  scheme_desc : @solvers.FdmSchemeDesc,
) -> MakeFdCIRVanillaEngine {
  self.scheme_desc = scheme_desc
  self
}

///|
pub fn MakeFdCIRVanillaEngine::withCashDividends(
  self : MakeFdCIRVanillaEngine,
  dividend_dates : Array[@time.Date],
  dividend_amounts : Array[Double],
) -> MakeFdCIRVanillaEngine raise @base.QlError {
  self.dividends = @core.dividend_vector(dividend_dates, dividend_amounts)
  self
}

///|
pub fn MakeFdCIRVanillaEngine::build(
  self : MakeFdCIRVanillaEngine,
) -> FdCIRVanillaEngine raise @base.QlError {
  FdCIRVanillaEngine::with_dividends(
    self.cir_process,
    self.bs_process,
    self.dividends,
    self.t_grid,
    self.x_grid,
    self.r_grid,
    self.damping_steps,
    self.rho,
    scheme_desc=self.scheme_desc,
    quanto_helper=self.quanto_helper,
  )
}
