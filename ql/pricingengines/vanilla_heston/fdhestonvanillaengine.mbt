// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdhestonvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdhestonvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2009, 2014 Klaus Spanderen
// Copyright (C) 2008, 2009, 2015 Klaus Spanderen
// Copyright (C) 2015 Johannes Göttker-Schnetmann

///|
/// Finite-difference engine for vanilla options under the Heston model.
pub struct FdHestonVanillaEngine {
  priv engine : @framework.GenericModelEngine[
    @equity.HestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv dividends : @instruments.DividendSchedule
  priv t_grid : Int32
  priv x_grid : Int32
  priv v_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @fdm_solvers.FdmSchemeDesc
  priv leverage_fct : &@equityfx.LocalVolTermStructure?
  priv quanto_helper : @fdm_models.FdmQuantoHelper?
  priv mixing_factor : Double
  priv mut strikes : Array[Double]
  priv mut cache : Array[CachedHestonResult]
  priv mut cache_revision : UInt64
}

///|
/// Cached pricing results indexed by the exercise and vanilla strike.
priv struct CachedHestonResult {
  exercise_type : @valuation.ExerciseType
  exercise_dates : Array[@time.Date]
  option_type : @valuation.OptionType
  strike : Double
  value : Double
  delta : Double?
  gamma : Double?
  theta : Double?
}

///|
/// Creates an engine without discrete dividends or quanto adjustment.
pub fn FdHestonVanillaEngine::new(
  model : @equity.HestonModel,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @fdm_solvers.FdmSchemeDesc = @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdHestonVanillaEngine raise @base.QlError {
  FdHestonVanillaEngine::with_dividends_and_quanto(
    model,
    [],
    None,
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
pub fn FdHestonVanillaEngine::with_dividends(
  model : @equity.HestonModel,
  dividends : @instruments.DividendSchedule,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @fdm_solvers.FdmSchemeDesc = @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdHestonVanillaEngine raise @base.QlError {
  FdHestonVanillaEngine::with_dividends_and_quanto(
    model,
    dividends,
    None,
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
/// Creates an engine with a quanto helper.
pub fn FdHestonVanillaEngine::with_quanto_helper(
  model : @equity.HestonModel,
  quanto_helper : @fdm_models.FdmQuantoHelper?,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @fdm_solvers.FdmSchemeDesc = @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdHestonVanillaEngine raise @base.QlError {
  FdHestonVanillaEngine::with_dividends_and_quanto(
    model,
    [],
    quanto_helper,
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
/// Creates an engine with dividends and optional quanto adjustment.
pub fn FdHestonVanillaEngine::with_dividends_and_quanto(
  model : @equity.HestonModel,
  dividends : @instruments.DividendSchedule,
  quanto_helper : @fdm_models.FdmQuantoHelper?,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 50,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @fdm_solvers.FdmSchemeDesc = @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
  leverage_fct~ : &@equityfx.LocalVolTermStructure? = None,
  mixing_factor~ : Double = 1.0,
) -> FdHestonVanillaEngine raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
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
    quanto_helper,
    mixing_factor,
    strikes: [],
    cache: [],
    cache_revision: 0UL,
  }
}

///|
/// Builds the grid and conditions used by Heston-like engines.
pub fn FdHestonVanillaEngine::getSolverDesc(
  self : FdHestonVanillaEngine,
  _equity_scale_factor : Double,
) -> @fdm_models.FdmSolverDesc raise {
  let process = self.engine.model().get().process()
  let arguments = self.engine.get_arguments()
  guard arguments.exercise is Some(exercise) else {
    @base.ql_require(false, "no exercise given")
    @base.ql_fail("no exercise given")
  }
  let maturity = @processes.StochasticProcess::time(
    process,
    exercise.last_date(),
  )
  let variance_mesher = @fdm_models.FdmHestonLocalVolatilityVarianceMesher::new(
    self.v_grid,
    process,
    self.leverage_fct,
    maturity,
    t_avg_steps=(self.t_grid / 50).max(5),
    epsilon=0.0001,
    mixing_factor=self.mixing_factor,
  )
  guard arguments.payoff is Some(payoff) &&
    @instruments.as_striked_type_payoff(payoff) is Some(striked_payoff) else {
    @base.ql_require(false, "non-striked payoff given")
    @base.ql_fail("non-striked payoff given")
  }
  let strike = striked_payoff.strike()
  if !self.strikes.is_empty() {
    @base.ql_require(
      self.dividends.is_empty(),
      "multiple strikes engine does not work with discrete dividends",
    )
  }
  let process_1d = @fdm_models.FdmBlackScholesMesher::processHelper(
    process.s0(),
    process.dividend_yield(),
    process.risk_free_rate(),
    variance_mesher.vola_estimate(),
  )
  let equity_mesher : &@grid.Fdm1dMesher = if self.strikes.is_empty() {
    let mesher = @fdm_models.FdmBlackScholesMesher::new(
      self.x_grid,
      process_1d,
      maturity,
      strike,
      eps=0.0001,
      scale_factor=2.0,
      c_point=(strike, 0.1),
      dividend_schedule=self.dividends[:],
      fdm_quanto_helper=self.quanto_helper,
    )
    let mesher : &@grid.Fdm1dMesher = mesher
    mesher
  } else {
    let mesher = @fdm_models.FdmBlackScholesMultiStrikeMesher::new(
      self.x_grid,
      process_1d,
      maturity,
      self.strikes,
      eps=0.0001,
      scale_factor=1.5,
      c_point=(strike, 0.075),
    )
    let mesher : &@grid.Fdm1dMesher = mesher
    mesher
  }
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::two(
    equity_mesher, variance_mesher,
  )
  let calculator = @fdm_models.FdmLogInnerValue::new(payoff, mesher, 0)
  let risk_free = process.risk_free_rate().get()
  let conditions = @fdm_models.FdmStepConditionComposite::vanillaComposite(
    self.dividends[:],
    exercise,
    mesher,
    calculator,
    @curvebase.TermStructure::reference_date(risk_free),
    @curvebase.TermStructure::day_counter(risk_free),
  )
  @fdm_models.FdmSolverDesc::new(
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
/// Calculates the option value and Greeks with the Heston finite-difference solver.
pub fn FdHestonVanillaEngine::calculate(
  self : FdHestonVanillaEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.payoff is Some(payoff) else {
    @base.ql_require(false, "no payoff given")
    @base.ql_fail("no payoff given")
  }
  guard arguments.exercise is Some(exercise) else {
    @base.ql_require(false, "no exercise given")
    @base.ql_fail("no exercise given")
  }
  let revision = @observe.Observable::node(self.engine).verify()
  if self.cache_revision != revision {
    self.cache = []
  }
  for cached in self.cache {
    if cached.exercise_type == exercise.type_() &&
      cached.exercise_dates[:] == exercise.dates() &&
      @instruments.as_plain_vanilla_payoff(payoff) is Some(vanilla) &&
      cached.strike == @instruments.StrikedTypePayoff::strike(vanilla) &&
      cached.option_type == @instruments.TypePayoff::option_type(vanilla) {
      @base.ql_require(
        self.dividends.is_empty(),
        "multiple strikes engine does not work with discrete dividends",
      )
      let results = self.engine.get_results()
      self.engine.reset()
      results.instrument_results.set_values(value=cached.value)
      results.greeks.set_delta(cached.delta)
      results.greeks.set_gamma(cached.gamma)
      results.greeks.set_theta(cached.theta)
      return
    }
  }
  let process = self.engine.model().get().process()
  let process_handle : @observe.Handle[@heston.HestonProcess] = @observe.Handle::new(fn(
      process,
    ) {
      @observe.Observable::node(process)
    },
  )
  process_handle.link_to(Some(process))
  let quanto_handle : @observe.Handle[@fdm_models.FdmQuantoHelper]? = match
    self.quanto_helper {
    Some(helper) => {
      let handle = @observe.Handle::new(fn(helper) {
        @observe.Observable::node(helper)
      })
      handle.link_to(Some(helper))
      Some(handle)
    }
    None => None
  }
  let solver = @fdm_solvers.FdmHestonSolver::new(
    process_handle,
    self.getSolverDesc(1.5),
    scheme_desc=self.scheme_desc,
    quanto_helper=quanto_handle,
    leverage_fct=self.leverage_fct,
    mixing_factor=self.mixing_factor,
  )
  let variance = process.v0()
  let spot = @quotes.Quote::value(process.s0().get())
  let results = self.engine.get_results()
  results.instrument_results.set_values(value=solver.valueAt(spot, variance))
  results.greeks.set_delta(Some(solver.deltaAt(spot, variance)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot, variance)))
  let theta = solver.thetaAt(spot, variance)
  results.greeks.set_theta(
    if @base.is_null(theta) {
      None
    } else {
      Some(theta)
    },
  )
  if !self.strikes.is_empty() {
    guard @instruments.as_striked_type_payoff(payoff) is Some(striked_payoff) else {
      @base.ql_require(false, "non-striked payoff given")
      @base.ql_fail("non-striked payoff given")
    }
    let exercise_type = exercise.type_()
    let exercise_dates = exercise.dates().to_array()
    let option_type = @instruments.TypePayoff::option_type(striked_payoff)
    let base_strike = striked_payoff.strike()
    let cache = Array::new(capacity=self.strikes.length())
    for strike in self.strikes {
      let ratio = base_strike / strike
      let scaled_spot = spot * ratio
      let value = solver.valueAt(scaled_spot, variance) / ratio
      let delta = solver.deltaAt(scaled_spot, variance)
      let gamma = solver.gammaAt(scaled_spot, variance) * ratio
      let theta = solver.thetaAt(scaled_spot, variance) / ratio
      cache.push({
        exercise_type,
        exercise_dates,
        option_type,
        strike,
        value,
        delta: Some(delta),
        gamma: Some(gamma),
        theta: if @base.is_null(theta) {
          None
        } else {
          Some(theta)
        },
      })
    }
    self.cache = cache
    self.cache_revision = revision
  }
}

///|
/// Enables multiple-strike grid caching and clears prior cached values.
pub fn FdHestonVanillaEngine::enableMultipleStrikesCaching(
  self : FdHestonVanillaEngine,
  strikes : Array[Double],
) -> Unit {
  self.strikes = strikes.copy()
  self.cache = []
}

///|
/// Invalidates cached solver state and notifies engine observers.
pub fn FdHestonVanillaEngine::update(self : FdHestonVanillaEngine) -> Unit {
  self.cache = []
  self.engine.update()
}

///|
/// Returns the typed pricing engine core.
pub fn FdHestonVanillaEngine::core(
  self : FdHestonVanillaEngine,
) -> @valuation.GenericEngine[
  @valuation.OptionArguments,
  @instruments.OneAssetOptionResults,
] {
  self.engine.engine()
}

///|
/// Configures an FdHestonVanillaEngine.
pub struct MakeFdHestonVanillaEngine {
  priv model : @equity.HestonModel
  priv mut dividends : @instruments.DividendSchedule
  priv mut quanto_helper : @fdm_models.FdmQuantoHelper?
  priv mut t_grid : Int32
  priv mut x_grid : Int32
  priv mut v_grid : Int32
  priv mut damping_steps : Int32
  priv mut scheme_desc : @fdm_solvers.FdmSchemeDesc
  priv mut leverage_fct : &@equityfx.LocalVolTermStructure?
}

///|
/// Creates a builder with the default grids and scheme.
pub fn MakeFdHestonVanillaEngine::new(
  model : @equity.HestonModel,
) -> MakeFdHestonVanillaEngine {
  {
    model,
    dividends: [],
    quanto_helper: None,
    t_grid: 100,
    x_grid: 100,
    v_grid: 50,
    damping_steps: 0,
    scheme_desc: @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
    leverage_fct: None,
  }
}

///|
/// Sets the quanto helper.
pub fn MakeFdHestonVanillaEngine::withQuantoHelper(
  self : MakeFdHestonVanillaEngine,
  helper : @fdm_models.FdmQuantoHelper?,
) -> MakeFdHestonVanillaEngine {
  self.quanto_helper = helper
  self
}

///|
/// Sets the time grid size.
pub fn MakeFdHestonVanillaEngine::withTGrid(
  self : MakeFdHestonVanillaEngine,
  value : Int32,
) -> MakeFdHestonVanillaEngine {
  self.t_grid = value
  self
}

///|
/// Sets the equity grid size.
pub fn MakeFdHestonVanillaEngine::withXGrid(
  self : MakeFdHestonVanillaEngine,
  value : Int32,
) -> MakeFdHestonVanillaEngine {
  self.x_grid = value
  self
}

///|
/// Sets the variance grid size.
pub fn MakeFdHestonVanillaEngine::withVGrid(
  self : MakeFdHestonVanillaEngine,
  value : Int32,
) -> MakeFdHestonVanillaEngine {
  self.v_grid = value
  self
}

///|
/// Sets initial damping steps.
pub fn MakeFdHestonVanillaEngine::withDampingSteps(
  self : MakeFdHestonVanillaEngine,
  value : Int32,
) -> MakeFdHestonVanillaEngine {
  self.damping_steps = value
  self
}

///|
/// Sets the finite-difference scheme.
pub fn MakeFdHestonVanillaEngine::withFdmSchemeDesc(
  self : MakeFdHestonVanillaEngine,
  value : @fdm_solvers.FdmSchemeDesc,
) -> MakeFdHestonVanillaEngine {
  self.scheme_desc = value
  self
}

///|
/// Sets the local-volatility leverage function.
pub fn MakeFdHestonVanillaEngine::withLeverageFunction(
  self : MakeFdHestonVanillaEngine,
  value : &@equityfx.LocalVolTermStructure?,
) -> MakeFdHestonVanillaEngine {
  self.leverage_fct = value
  self
}

///|
/// Sets fixed cash dividends from date and amount arrays.
pub fn MakeFdHestonVanillaEngine::withCashDividends(
  self : MakeFdHestonVanillaEngine,
  dates : Array[@time.Date],
  amounts : Array[Double],
) -> MakeFdHestonVanillaEngine raise @base.QlError {
  self.dividends = @cashflows.dividend_vector(dates[:], amounts[:])
  self
}

///|
/// Builds the configured pricing engine.
pub fn MakeFdHestonVanillaEngine::build(
  self : MakeFdHestonVanillaEngine,
) -> FdHestonVanillaEngine raise @base.QlError {
  FdHestonVanillaEngine::with_dividends_and_quanto(
    self.model,
    self.dividends,
    self.quanto_helper,
    t_grid=self.t_grid,
    x_grid=self.x_grid,
    v_grid=self.v_grid,
    damping_steps=self.damping_steps,
    scheme_desc=self.scheme_desc,
    leverage_fct=self.leverage_fct,
  )
}

///|
/// Implements one-asset option engine binding.
pub impl @instruments.OneAssetOptionEngine for FdHestonVanillaEngine with fn core(
  self,
) {
  self.core()
}

///|
/// Dispatches abstract engine calculation to this engine.
pub impl @valuation.AbstractPricingEngine for FdHestonVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
/// Resets inherited engine results.
pub impl @valuation.AbstractPricingEngine for FdHestonVanillaEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
/// Publishes the concrete option-engine family.
pub impl @valuation.AbstractPricingEngine for FdHestonVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
/// Exposes the generic engine observable node.
pub impl @observe.Observable for FdHestonVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}
