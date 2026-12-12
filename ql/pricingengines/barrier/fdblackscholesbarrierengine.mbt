// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdblackscholesbarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/fdblackscholesbarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008 Klaus Spanderen

///|
/// Finite-difference Black-Scholes engine for single-barrier options.
pub struct FdBlackScholesBarrierEngine {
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
/// Creates an engine without discrete dividends.
pub fn FdBlackScholesBarrierEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  t_grid~ : Int32 = 100,
  x_grid~ : Int32 = 100,
  damping_steps~ : Int32 = 0,
  scheme_desc~ : @solvers.FdmSchemeDesc = @solvers.FdmSchemeDesc::douglas(),
  local_vol~ : Bool = false,
  illegal_local_vol_overwrite~ : Double = -@base.null(),
) -> Self raise @base.QlError {
  FdBlackScholesBarrierEngine::with_dividends(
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
/// Creates an engine with a discrete-dividend schedule.
pub fn FdBlackScholesBarrierEngine::with_dividends(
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
/// Calculates the barrier-option value and Black-Scholes Greeks.
pub fn FdBlackScholesBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.payoff is Some(payoff) else {
    return @base.ql_require(false, "non-striked type payoff given")
  }
  @base.ql_require(payoff.strike() > 0.0, "strike must be positive")
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  @base.ql_require(
    exercise.type_() == @valuation.European,
    "only european style option are supported",
  )
  let spot = @processes.StochasticProcess1D::x0(self.process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  @base.ql_require(!@options.barrier_triggered(self, spot), "barrier touched")
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    exercise.last_date(),
  )
  let unconstrained : Double = @base.null()
  guard arguments.barrier_type is Some(barrier_type) else {
    @base.ql_fail("unknown type")
  }
  let barrier = arguments.barrier.unwrap_or(@base.null())
  let (x_min, x_max, side) = match barrier_type {
    @instruments.DownIn | @instruments.DownOut =>
      (@math.ln(barrier), unconstrained, @legacy.Lower)
    @instruments.UpIn | @instruments.UpOut =>
      (unconstrained, @math.ln(barrier), @legacy.Upper)
  }
  let equity_mesher = @fdm.FdmBlackScholesMesher::new(
    self.x_grid,
    self.process,
    maturity,
    payoff.strike(),
    x_min_constraint=x_min,
    x_max_constraint=x_max,
    eps=0.0001,
    scale_factor=1.5,
    c_point=(unconstrained, unconstrained),
    dividend_schedule=self.dividends[:],
  )
  let mesher = @grid.FdmMesherComposite::one(equity_mesher)
  let calculator = @fdm.FdmLogInnerValue::new(payoff, mesher, 0)
  let risk_free = self.process.risk_free_rate().get()
  let dividend_handler = @fdm.FdmDividendHandler::new(
    self.dividends[:],
    mesher,
    @curvebase.TermStructure::reference_date(risk_free),
    @curvebase.TermStructure::day_counter(risk_free),
    0,
  )
  let stopping_time_sets : Array[Array[Double]] = if self.dividends.is_empty() {
    []
  } else {
    [dividend_handler.dividend_times().map(time => time.min(maturity))]
  }
  let conditions = @fdm.FdmStepConditionComposite::new(
    stopping_time_sets,
    if self.dividends.is_empty() {
      []
    } else {
      [dividend_handler.as_step_condition()]
    },
  )
  let rebate = arguments.rebate.unwrap_or(@base.null())
  let boundary = @grid.FdmDirichletBoundary::new(mesher, rebate, 0, side)
  let desc = @fdm.FdmSolverDesc::new(
    mesher,
    [boundary],
    conditions,
    calculator,
    maturity,
    self.t_grid,
    self.damping_steps,
  )
  let process_handle : @observe.Handle[@equity.GeneralizedBlackScholesProcess] = @observe.Handle::new(value => {
      @observe.Observable::node(value)
    },
  )
  process_handle.link_to(Some(self.process))
  let solver = @solvers.FdmBlackScholesSolver::new(
    process_handle,
    payoff.strike(),
    desc,
    scheme_desc=self.scheme_desc,
    local_vol=self.local_vol,
    illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
  )
  let results = self.engine.get_results()
  let value = solver.valueAt(spot)
  results.instrument_results.set_values(value~)
  let delta = solver.deltaAt(spot)
  results.greeks.set_delta(Some(delta))
  let gamma = solver.gammaAt(spot)
  results.greeks.set_gamma(Some(gamma))
  let theta = solver.thetaAt(spot)
  results.greeks.set_theta(Some(theta))
  match barrier_type {
    @instruments.DownIn | @instruments.UpIn => {
      let vanilla_option = @options.VanillaOption::new(payoff, exercise)
      vanilla_option.set_pricing_engine(
        @vanilla_pde_lattice.FdBlackScholesVanillaEngine::with_dividends(
          self.process,
          self.dividends,
          t_grid=self.t_grid,
          x_grid=self.x_grid,
          damping_steps=0,
          scheme_desc=self.scheme_desc,
          local_vol=self.local_vol,
          illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
        ),
      )
      let rebate_option = @options.BarrierOption::new(
        barrier_type, barrier, rebate, payoff, exercise,
      )
      let rebate_damping_steps = if self.damping_steps > 0 {
        (self.damping_steps / 2).min(1)
      } else {
        0
      }
      rebate_option.set_pricing_engine(
        FdBlackScholesRebateEngine::with_dividends(
          self.process,
          self.dividends,
          t_grid=self.t_grid,
          x_grid=(self.x_grid / 5).max(50),
          damping_steps=rebate_damping_steps,
          scheme_desc=self.scheme_desc,
          local_vol=self.local_vol,
          illegal_local_vol_overwrite=self.illegal_local_vol_overwrite,
        ),
      )
      results.instrument_results.set_values(
        value=@valuation.Instrument::npv(vanilla_option) +
          @valuation.Instrument::npv(rebate_option) -
          value,
      )
      results.greeks.set_delta(
        Some(
          vanilla_option.option.delta() + rebate_option.option.delta() - delta,
        ),
      )
      results.greeks.set_gamma(
        Some(
          vanilla_option.option.gamma() + rebate_option.option.gamma() - gamma,
        ),
      )
      results.greeks.set_theta(
        Some(
          vanilla_option.option.theta() + rebate_option.option.theta() - theta,
        ),
      )
    }
    @instruments.DownOut | @instruments.UpOut => ()
  }
}

///|
pub impl @options.BarrierOptionEngine for FdBlackScholesBarrierEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @observe.Observable for FdBlackScholesBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for FdBlackScholesBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}
