// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdhestonhullwhitevanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdhestonhullwhitevanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Finite-difference engine for vanilla options under Heston and Hull-White.
pub struct FdHestonHullWhiteVanillaEngine {
  priv engine : @framework.GenericModelEngine[
    @equity.HestonModel,
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv hull_white_process : @rates.HullWhiteProcess
  priv dividends : @instruments.DividendSchedule
  priv corr_equity_short_rate : Double
  priv t_grid : Int32
  priv x_grid : Int32
  priv v_grid : Int32
  priv r_grid : Int32
  priv damping_steps : Int32
  priv control_variate : Bool
  priv scheme_desc : @fdm_solvers.FdmSchemeDesc
  priv mut strikes : Array[Double]
  priv mut cache : Array[CachedHestonResult]
  priv mut cache_revision : UInt64
}

///|
/// Constructs the engine without discrete dividends.
pub fn FdHestonHullWhiteVanillaEngine::new(
  model : @equity.HestonModel,
  hull_white_process : @rates.HullWhiteProcess,
  corr_equity_short_rate : Double,
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 40,
  r_grid~ : Int32 = 20,
  damping_steps~ : Int32 = 0,
  control_variate~ : Bool = true,
  scheme_desc~ : @fdm_solvers.FdmSchemeDesc = @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdHestonHullWhiteVanillaEngine raise @base.QlError {
  FdHestonHullWhiteVanillaEngine::with_dividends(
    model,
    hull_white_process,
    [],
    corr_equity_short_rate,
    t_grid~,
    x_grid~,
    v_grid~,
    r_grid~,
    damping_steps~,
    control_variate~,
    scheme_desc~,
  )
}

///|
/// Constructs the engine with a discrete dividend schedule.
pub fn FdHestonHullWhiteVanillaEngine::with_dividends(
  model : @equity.HestonModel,
  hull_white_process : @rates.HullWhiteProcess,
  dividends : @instruments.DividendSchedule,
  corr_equity_short_rate : Double,
  t_grid~ : Int32 = 50,
  x_grid~ : Int32 = 100,
  v_grid~ : Int32 = 40,
  r_grid~ : Int32 = 20,
  damping_steps~ : Int32 = 0,
  control_variate~ : Bool = true,
  scheme_desc~ : @fdm_solvers.FdmSchemeDesc = @fdm_solvers.FdmSchemeDesc::hundsdorfer(),
) -> FdHestonHullWhiteVanillaEngine raise @base.QlError {
  let engine = @framework.GenericModelEngine::from_model(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
    model,
  )
  {
    engine,
    hull_white_process,
    dividends: dividends.copy(),
    corr_equity_short_rate,
    t_grid,
    x_grid,
    v_grid,
    r_grid,
    damping_steps,
    control_variate,
    scheme_desc,
    strikes: [],
    cache: [],
    cache_revision: 0UL,
  }
}

///|
/// Prices the option with the three-dimensional Heston-Hull-White solver.
pub fn FdHestonHullWhiteVanillaEngine::calculate(
  self : FdHestonHullWhiteVanillaEngine,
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
  // Model notifications invalidate the strike cache on lookup (K0046).
  let revision = @observe.Observable::node(self.engine).verify()
  if revision != self.cache_revision {
    self.cache = []
  }
  for cached in self.cache {
    if cached.exercise_type == exercise.type_() &&
      cached.exercise_dates[:] == exercise.dates() &&
      @instruments.as_plain_vanilla_payoff(payoff) is Some(vanilla) &&
      cached.strike == @instruments.StrikedTypePayoff::strike(vanilla) &&
      cached.option_type == @instruments.TypePayoff::option_type(vanilla) {
      let results = self.engine.get_results()
      self.engine.reset()
      results.instrument_results.set_values(value=cached.value)
      results.greeks.set_delta(cached.delta)
      results.greeks.set_gamma(cached.gamma)
      results.greeks.set_theta(cached.theta)
      return
    }
  }
  let model = self.engine.model().get()
  let process = model.process()
  let maturity = @processes.StochasticProcess::time(
    process,
    exercise.last_date(),
  )
  let variance_mesher = @fdm_models.FdmHestonVarianceMesher::new(
    self.v_grid,
    process,
    maturity,
    t_avg_steps=(self.t_grid / 50).max(5),
  )
  guard @instruments.as_striked_type_payoff(payoff) is Some(striked_payoff) else {
    @base.ql_require(false, "wrong payoff type given")
    @base.ql_fail("wrong payoff type given")
  }
  if !self.strikes.is_empty() {
    @base.ql_require(
      self.dividends.is_empty(),
      "multiple strikes engine does not work with discrete dividends",
    )
  }
  let equity_process = @fdm_models.FdmBlackScholesMesher::processHelper(
    process.s0(),
    process.dividend_yield(),
    process.risk_free_rate(),
    variance_mesher.vola_estimate(),
  )
  let equity_mesher : &@grid.Fdm1dMesher = if self.strikes.is_empty() {
    let m = @fdm_models.FdmBlackScholesMesher::new(
      self.x_grid,
      equity_process,
      maturity,
      striked_payoff.strike(),
      eps=0.0001,
      scale_factor=1.5,
      c_point=(striked_payoff.strike(), 0.1),
      dividend_schedule=self.dividends[:],
    )
    let m : &@grid.Fdm1dMesher = m
    m
  } else {
    let m = @fdm_models.FdmBlackScholesMultiStrikeMesher::new(
      self.x_grid,
      equity_process,
      maturity,
      self.strikes,
      eps=0.0001,
      scale_factor=1.5,
      c_point=(striked_payoff.strike(), 0.075),
    )
    let m : &@grid.Fdm1dMesher = m
    m
  }
  let ou_process = @core.OrnsteinUhlenbeckProcess::new(
    self.hull_white_process.a(),
    self.hull_white_process.sigma(),
  )
  let rate_mesher = @grid.FdmSimpleProcess1dMesher::new(
    self.r_grid,
    ou_process,
    maturity,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::three(
    equity_mesher, variance_mesher, rate_mesher,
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
  let desc = @fdm_models.FdmSolverDesc::new(
    mesher,
    [],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let heston_handle : @observe.Handle[@heston.HestonProcess] = @observe.Handle::new(p => {
      @observe.Observable::node(p)
    },
  )
  heston_handle.link_to(Some(process))
  let hw_handle : @observe.Handle[@rates.HullWhiteProcess] = @observe.Handle::new(p => {
      @observe.Observable::node(p)
    },
  )
  hw_handle.link_to(Some(self.hull_white_process))
  let solver = @fdm_solvers.FdmHestonHullWhiteSolver::new(
    heston_handle,
    hw_handle,
    self.corr_equity_short_rate,
    desc,
    scheme_desc=self.scheme_desc,
  )
  let spot = @quotes.Quote::value(process.s0().get())
  let variance = process.v0()
  let results = self.engine.get_results()
  let value = solver.valueAt(spot, variance, 0.0)
  let delta = solver.deltaAt(spot, variance, 0.0, spot * 0.01)
  let gamma = solver.gammaAt(spot, variance, 0.0, spot * 0.01)
  let theta = solver.thetaAt(spot, variance, 0.0)
  let mut adjusted_value = value
  let cache : Array[CachedHestonResult] = Array(capacity=self.strikes.length())
  if !self.strikes.is_empty() {
    let exercise_type = exercise.type_()
    let exercise_dates = exercise.dates().to_owned()
    let option_type = @instruments.TypePayoff::option_type(striked_payoff)
    let base_strike = striked_payoff.strike()
    for strike in self.strikes {
      let ratio = base_strike / strike
      let scaled_spot = spot * ratio
      let strike_value = solver.valueAt(scaled_spot, variance, 0.0) / ratio
      let strike_delta = solver.deltaAt(
        scaled_spot,
        variance,
        0.0,
        scaled_spot * 0.01,
      )
      let strike_gamma = solver.gammaAt(
          scaled_spot,
          variance,
          0.0,
          scaled_spot * 0.01,
        ) *
        ratio
      let strike_theta = solver.thetaAt(scaled_spot, variance, 0.0)
      cache.push({
        exercise_type,
        exercise_dates,
        option_type,
        strike,
        value: strike_value,
        delta: Some(strike_delta),
        gamma: Some(strike_gamma),
        theta: if @base.is_null(strike_theta) {
          None
        } else {
          Some(strike_theta / ratio)
        },
      })
    }
  }
  if self.control_variate {
    let analytic = AnalyticHestonEngine::new(model, integration_order=164)
    let european = @valuation.EuropeanExercise::new(exercise.last_date())
    let control_option = @instruments.OneAssetOption::new(payoff, european)
    control_option.set_pricing_engine(analytic)
    let analytic_value = @valuation.Instrument::npv(control_option)
    let fd_engine = FdHestonVanillaEngine::new(
      model,
      t_grid=self.t_grid,
      x_grid=self.x_grid,
      v_grid=self.v_grid,
      damping_steps=self.damping_steps,
      scheme_desc=self.scheme_desc,
    )
    fd_engine.enableMultipleStrikesCaching(self.strikes)
    control_option.set_pricing_engine(fd_engine)
    let fd_value = @valuation.Instrument::npv(control_option)
    adjusted_value += analytic_value - fd_value
    for index, cached in cache {
      let vanilla = @instruments.PlainVanillaPayoff::new(
        cached.option_type,
        cached.strike,
      )
      let strike_option = @instruments.OneAssetOption::new(vanilla, european)
      strike_option.set_pricing_engine(analytic)
      let analytic_strike_value = @valuation.Instrument::npv(strike_option)
      strike_option.set_pricing_engine(fd_engine)
      let fd_strike_value = @valuation.Instrument::npv(strike_option)
      cache[index] = {
        ..cached,
        value: cached.value + (analytic_strike_value - fd_strike_value),
      }
    }
  }
  results.instrument_results.set_values(value=adjusted_value)
  results.greeks.set_delta(Some(delta))
  results.greeks.set_gamma(Some(gamma))
  results.greeks.set_theta(
    if @base.is_null(theta) {
      None
    } else {
      Some(theta)
    },
  )
  self.cache = cache
  self.cache_revision = revision
}

///|
/// Enables the multi-strike cache and clears cached prices.
pub fn FdHestonHullWhiteVanillaEngine::enableMultipleStrikesCaching(
  self : FdHestonHullWhiteVanillaEngine,
  strikes : Array[Double],
) -> Unit {
  self.strikes = strikes.copy()
  self.update()
}

///|
/// Clears cached prices and notifies observers of the update.
pub fn FdHestonHullWhiteVanillaEngine::update(
  self : FdHestonHullWhiteVanillaEngine,
) -> Unit {
  self.cache = []
  self.engine.update()
}

///|
pub impl @instruments.OneAssetOptionEngine for FdHestonHullWhiteVanillaEngine with fn core(
  self,
) {
  self.engine.engine()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonHullWhiteVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonHullWhiteVanillaEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdHestonHullWhiteVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}

///|
pub impl @observe.Observable for FdHestonHullWhiteVanillaEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}
