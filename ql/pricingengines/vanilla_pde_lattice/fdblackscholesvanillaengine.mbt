// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdblackscholesvanillaengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/fdblackscholesvanillaengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
/// Treatment of scheduled cash dividends in finite-difference option pricing.
pub(all) enum CashDividendModel {
  Spot
  Escrowed
}

///|
/// Finite-difference engine for vanilla Black-Scholes options.
pub struct FdBlackScholesVanillaEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv dividends : @instruments.DividendSchedule
  priv quanto_helper : @models.FdmQuantoHelper?
  priv t_grid : Int32
  priv x_grid : Int32
  priv damping_steps : Int32
  priv scheme_desc : @solvers.FdmSchemeDesc
  priv local_vol : Bool
  priv illegal_local_vol_overwrite : Double
  priv cash_dividend_model : CashDividendModel
}

///|
fn FdBlackScholesVanillaEngine::create(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  quanto_helper : @models.FdmQuantoHelper?,
  t_grid : Int32,
  x_grid : Int32,
  damping_steps : Int32,
  scheme_desc : @solvers.FdmSchemeDesc,
  local_vol : Bool,
  illegal_local_vol_overwrite : Double,
  cash_dividend_model : CashDividendModel,
) -> FdBlackScholesVanillaEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @valuation.OptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let engine_node = @observe.Observable::node(engine)
  engine_node.register_with(@observe.Observable::node(process))
  match quanto_helper {
    Some(helper) => engine_node.register_with(@observe.Observable::node(helper))
    None => ()
  }
  {
    engine,
    process,
    dividends: dividends.copy(),
    quanto_helper,
    t_grid,
    x_grid,
    damping_steps,
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
    cash_dividend_model,
  }
}

///|
/// Creates an engine without discrete dividends or a quanto adjustment.
pub fn FdBlackScholesVanillaEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
  cash_dividend_model~ : CashDividendModel = Spot,
) -> FdBlackScholesVanillaEngine raise @base.QlError {
  FdBlackScholesVanillaEngine::create(
    process,
    [],
    None,
    t_grid,
    x_grid,
    damping_steps,
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
    cash_dividend_model,
  )
}

///|
/// Creates an engine with a scheduled cash-dividend stream.
pub fn FdBlackScholesVanillaEngine::with_dividends(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
  cash_dividend_model~ : CashDividendModel = Spot,
) -> FdBlackScholesVanillaEngine raise @base.QlError {
  FdBlackScholesVanillaEngine::create(
    process,
    dividends,
    None,
    t_grid,
    x_grid,
    damping_steps,
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
    cash_dividend_model,
  )
}

///|
/// Creates an engine with a quanto adjustment and no discrete dividends.
pub fn FdBlackScholesVanillaEngine::with_quanto_helper(
  process : @equity.GeneralizedBlackScholesProcess,
  quanto_helper : @models.FdmQuantoHelper?,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
  cash_dividend_model~ : CashDividendModel = Spot,
) -> FdBlackScholesVanillaEngine raise @base.QlError {
  FdBlackScholesVanillaEngine::create(
    process,
    [],
    quanto_helper,
    t_grid,
    x_grid,
    damping_steps,
    scheme_desc,
    local_vol,
    illegal_local_vol_overwrite,
    cash_dividend_model,
  )
}

///|
/// Creates an engine with discrete dividends and an optional quanto adjustment.
pub fn FdBlackScholesVanillaEngine::with_dividends_and_quanto(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  quanto_helper : @models.FdmQuantoHelper?,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
  cash_dividend_model~ : CashDividendModel = Spot,
) -> FdBlackScholesVanillaEngine raise @base.QlError {
  FdBlackScholesVanillaEngine::create(
    process, dividends, quanto_helper, t_grid, x_grid, damping_steps, scheme_desc,
    local_vol, illegal_local_vol_overwrite, cash_dividend_model,
  )
}

///|
/// Calculates the option value and Black-Scholes Greeks by finite differences.
pub fn FdBlackScholesVanillaEngine::calculate(
  self : FdBlackScholesVanillaEngine,
) -> Unit raise {
  let arguments = self.engine.get_arguments()
  let results = self.engine.get_results()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("no exercise given")
  }
  let exercise_date = @valuation.Exercise::last_date(exercise)
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    exercise_date,
  )
  let risk_free_handle = self.process.risk_free_rate()
  let risk_free = risk_free_handle.get()
  let settlement_date = @curvebase.TermStructure::reference_date(risk_free)

  let dividend_schedule : @instruments.DividendSchedule = []
  let mut spot_adjustment = 0.0
  let mut escrowed_adjustment : @models.EscrowedDividendAdjustment? = None
  match self.cash_dividend_model {
    Spot => dividend_schedule.append(self.dividends)
    Escrowed => {
      if @valuation.Exercise::type_(exercise) !=
        @valuation.ExerciseType::European {
        for dividend in self.dividends {
          dividend_schedule.push(
            @core.FixedDividend::new(0.0, @core.Dividend::date(dividend)),
          )
        }
      }
      @base.ql_require(
        self.quanto_helper is None,
        "Escrowed dividend model is not supported for Quanto-Options",
      )
      let adjustment = @models.EscrowedDividendAdjustment::new(
        self.dividends[:],
        risk_free_handle,
        self.process.dividend_yield(),
        fn(date) raise {
          @processes.StochasticProcess1D::time(self.process, date)
        },
        maturity,
      )
      spot_adjustment = adjustment.dividend_adjustment(
        @processes.StochasticProcess1D::time(self.process, settlement_date),
      )
      @base.ql_require(
        @processes.StochasticProcess1D::x0(self.process) + spot_adjustment > 0.0,
        "spot minus dividends becomes negative",
      )
      escrowed_adjustment = Some(adjustment)
    }
  }
  dividend_schedule.sort_by((left, right) => {
    let left_date = @core.Dividend::date(left)
    let right_date = @core.Dividend::date(right)
    if left_date < right_date {
      -1
    } else if left_date > right_date {
      1
    } else {
      0
    }
  })

  guard arguments.payoff is Some(raw_payoff) &&
    @instruments.as_striked_type_payoff(raw_payoff) is Some(payoff) else {
    @base.ql_fail("non-striked payoff given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let equity_mesher = @models.FdmBlackScholesMesher::new(
    self.x_grid,
    self.process,
    maturity,
    strike,
    eps=0.0001,
    scale_factor=1.5,
    c_point=(strike, 0.1),
    dividend_schedule=dividend_schedule[:],
    fdm_quanto_helper=self.quanto_helper,
    spot_adjustment~,
  )
  let mesher : &@grid.FdmMesher = @grid.FdmMesherComposite::one(equity_mesher)
  let calculator = @models.FdmLogInnerValue::new(payoff, mesher, 0)
  let escrowed_calculator : &@models.FdmInnerValueCalculator = match
    escrowed_adjustment {
    Some(adjustment) => {
      let value : &@models.FdmInnerValueCalculator = @models.FdmEscrowedLogInnerValueCalculator::new(
        adjustment, payoff, mesher, 0,
      )
      value
    }
    None => {
      let value : &@models.FdmInnerValueCalculator = calculator
      value
    }
  }
  let conditions = @models.FdmStepConditionComposite::vanillaComposite(
    dividend_schedule[:],
    exercise,
    mesher,
    escrowed_calculator,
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
  let quanto_handle : @observe.Handle[@models.FdmQuantoHelper]? = match
    self.quanto_helper {
    Some(helper) => {
      let handle = @observe.Handle::new(fn(helper : @models.FdmQuantoHelper) {
        @observe.Observable::node(helper)
      })
      handle.link_to(Some(helper))
      Some(handle)
    }
    None => None
  }
  let solver = @solvers.FdmBlackScholesSolver::new(
    process_handle,
    strike,
    solver_desc,
    scheme_desc=self.scheme_desc,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
    quanto_helper=quanto_handle,
  )
  let spot = @processes.StochasticProcess1D::x0(self.process) + spot_adjustment
  let instrument_results = results.instrument_results
  instrument_results.set_values(value=solver.valueAt(spot))
  results.greeks.set_delta(Some(solver.deltaAt(spot)))
  results.greeks.set_gamma(Some(solver.gammaAt(spot)))
  let theta = solver.thetaAt(spot)
  results.greeks.set_theta(
    if @base.is_null(theta) {
      None
    } else {
      Some(theta)
    },
  )
}

///|
/// Configures a finite-difference Black-Scholes vanilla engine.
pub struct MakeFdBlackScholesVanillaEngine {
  priv process : @equity.GeneralizedBlackScholesProcess
  priv mut dividends : @instruments.DividendSchedule
  priv mut quanto_helper : @models.FdmQuantoHelper?
  priv mut t_grid : Int32
  priv mut x_grid : Int32
  priv mut damping_steps : Int32
  priv mut scheme_desc : @solvers.FdmSchemeDesc
  priv mut local_vol : Bool
  priv mut illegal_local_vol_overwrite : Double
  priv mut cash_dividend_model : CashDividendModel
}

///|
/// Creates a builder with the QuantLib grid and Douglas scheme defaults.
pub fn MakeFdBlackScholesVanillaEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> MakeFdBlackScholesVanillaEngine {
  {
    process,
    dividends: [],
    quanto_helper: None,
    t_grid: 100,
    x_grid: 100,
    damping_steps: 0,
    scheme_desc: @solvers.FdmSchemeDesc::douglas(),
    local_vol: false,
    illegal_local_vol_overwrite: -@base.null(),
    cash_dividend_model: Spot,
  }
}

///|
/// Sets the quanto adjustment helper.
pub fn MakeFdBlackScholesVanillaEngine::withQuantoHelper(
  self : MakeFdBlackScholesVanillaEngine,
  value : @models.FdmQuantoHelper?,
) -> MakeFdBlackScholesVanillaEngine {
  self.quanto_helper = value
  self
}

///|
/// Sets the time grid size.
pub fn MakeFdBlackScholesVanillaEngine::withTGrid(
  self : MakeFdBlackScholesVanillaEngine,
  value : Int32,
) -> MakeFdBlackScholesVanillaEngine {
  self.t_grid = value
  self
}

///|
/// Sets the equity grid size.
pub fn MakeFdBlackScholesVanillaEngine::withXGrid(
  self : MakeFdBlackScholesVanillaEngine,
  value : Int32,
) -> MakeFdBlackScholesVanillaEngine {
  self.x_grid = value
  self
}

///|
/// Sets the initial damping step count.
pub fn MakeFdBlackScholesVanillaEngine::withDampingSteps(
  self : MakeFdBlackScholesVanillaEngine,
  value : Int32,
) -> MakeFdBlackScholesVanillaEngine {
  self.damping_steps = value
  self
}

///|
/// Sets the finite-difference scheme.
pub fn MakeFdBlackScholesVanillaEngine::withFdmSchemeDesc(
  self : MakeFdBlackScholesVanillaEngine,
  value : @solvers.FdmSchemeDesc,
) -> MakeFdBlackScholesVanillaEngine {
  self.scheme_desc = value
  self
}

///|
/// Enables or disables local volatility.
pub fn MakeFdBlackScholesVanillaEngine::withLocalVol(
  self : MakeFdBlackScholesVanillaEngine,
  value : Bool,
) -> MakeFdBlackScholesVanillaEngine {
  self.local_vol = value
  self
}

///|
/// Sets the fallback volatility for illegal local-volatility values.
pub fn MakeFdBlackScholesVanillaEngine::withIllegalLocalVolOverwrite(
  self : MakeFdBlackScholesVanillaEngine,
  value : Double,
) -> MakeFdBlackScholesVanillaEngine {
  self.illegal_local_vol_overwrite = value
  self
}

///|
/// Sets scheduled fixed dividends from date and amount arrays.
pub fn MakeFdBlackScholesVanillaEngine::withCashDividends(
  self : MakeFdBlackScholesVanillaEngine,
  dates : Array[@time.Date],
  amounts : Array[Double],
) -> MakeFdBlackScholesVanillaEngine raise @base.QlError {
  self.dividends = @core.dividend_vector(dates[:], amounts[:])
  self
}

///|
/// Sets the treatment of scheduled cash dividends.
pub fn MakeFdBlackScholesVanillaEngine::withCashDividendModel(
  self : MakeFdBlackScholesVanillaEngine,
  value : CashDividendModel,
) -> MakeFdBlackScholesVanillaEngine {
  self.cash_dividend_model = value
  self
}

///|
/// Builds the configured pricing engine.
pub fn MakeFdBlackScholesVanillaEngine::build(
  self : MakeFdBlackScholesVanillaEngine,
) -> FdBlackScholesVanillaEngine raise @base.QlError {
  FdBlackScholesVanillaEngine::with_dividends_and_quanto(
    self.process,
    self.dividends,
    self.quanto_helper,
    t_grid=self.t_grid,
    x_grid=self.x_grid,
    damping_steps=self.damping_steps,
    scheme_desc=self.scheme_desc,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
    cash_dividend_model=self.cash_dividend_model,
  )
}

///|
pub impl @observe.Observable for FdBlackScholesVanillaEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesVanillaEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesVanillaEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for FdBlackScholesVanillaEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesVanillaEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
